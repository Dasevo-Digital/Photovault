// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppTexteEn extends AppTexte {
  AppTexteEn([String locale = 'en']) : super(locale);

  @override
  String get umzugBudgetFehler =>
      'The export contains more than 200,000 files or more than 128 MiB of JSON/XMP sidecars in total. Please split it into smaller folders or exports.';

  @override
  String get umzugQuelleLesen => 'Extracting and checking the export …';

  @override
  String get umzugKonflikt =>
      'The descriptions conflict. Takeout is proposed; deselecting metadata keeps the file\'s embedded metadata.';

  @override
  String get allgAbbrechen => 'Cancel';

  @override
  String get allgSpeichern => 'Save';

  @override
  String get allgSchliessen => 'Close';

  @override
  String get allgErstellen => 'Create';

  @override
  String get allgStarten => 'Start';

  @override
  String get allgName => 'Name';

  @override
  String get allgMehr => 'More';

  @override
  String get allgAlleAnzeigen => 'Show all';

  @override
  String get navFotos => 'Photos';

  @override
  String get navArchiv => 'Archive';

  @override
  String get auswArchiv => 'Archive or unarchive';

  @override
  String auswRueckArchiviert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0 archived';
  }

  @override
  String auswRueckAusArchiv(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0 unarchived';
  }

  @override
  String get navFavoriten => 'Favorites';

  @override
  String get navOrte => 'Places';

  @override
  String get navStatistik => 'Statistics';

  @override
  String get navRueckblick => 'Memories';

  @override
  String get navDuplikate => 'Duplicates';

  @override
  String get navPapierkorb => 'Trash';

  @override
  String get navBibliothek => 'Library';

  @override
  String get navGruppeEntdecken => 'Explore';

  @override
  String get navGruppeVerwalten => 'Manage';

  @override
  String get navImportieren => 'Import';

  @override
  String get navLeisteFixieren => 'Pin the sidebar';

  @override
  String get navLeisteLoesen => 'Unpin the sidebar';

  @override
  String get navKalender => 'Calendar';

  @override
  String get navReisen => 'Trips';

  @override
  String kuerzelUebrigeBereiche(String taste) {
    return 'The digits follow the sidebar from the top: ${taste}1 Photos to ${taste}9 Family tree, ${taste}0 Settings. Everything else via ${taste}K.';
  }

  @override
  String get navKarte => 'Map';

  @override
  String get navSuche => 'Search';

  @override
  String get navPersonen => 'People';

  @override
  String get navAlben => 'Albums';

  @override
  String get navWerkzeuge => 'Tools';

  @override
  String get navEinstellungen => 'Settings';

  @override
  String get importierenTooltip => 'Import photos and videos';

  @override
  String geoeffneteBibliothek(String name) {
    return 'Open library: $name';
  }

  @override
  String get restaurierungWirdVorbereitet => 'Preparing restoration …';

  @override
  String restaurierungWartend(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos queued for restoration',
      one: '1 photo queued for restoration',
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
    return 'Computing $stufe (step $nummer of $gesamt$fortschritt)';
  }

  @override
  String get kuerzelTitel => 'Keyboard shortcuts';

  @override
  String get kuerzelRaster => 'Grid (timeline, calendar, album, search)';

  @override
  String get kuerzelUmschaltKlick => 'Shift-click';

  @override
  String get kuerzelStrg => 'Ctrl';

  @override
  String kuerzelStrgKlick(String taste) {
    return '$taste-click';
  }

  @override
  String get kuerzelUmschaltPfeil => 'Shift + arrow';

  @override
  String get kuerzelBereichWaehlen => 'Add everything up to here';

  @override
  String get kuerzelEinzelnWaehlen => 'Toggle a single tile';

  @override
  String get kuerzelRahmenBewegen => 'Move the frame through the grid';

  @override
  String get kuerzelAuswahlZiehen => 'Extend the selection along';

  @override
  String get kuerzelFarbmarkeSetzen => 'Set colour label';

  @override
  String get kuerzelAuswahlLeeren => 'Clear the selection';

  @override
  String get kuerzelFotoOeffnen => 'Open the photo';

  @override
  String get kuerzelWirktAuf =>
      'The keys act on the selection. If there is none, they act on the tile the frame is on.';

  @override
  String get einstBeschrKuerzel => 'Every keyboard shortcut at a glance';

  @override
  String get kuerzelNavigation => 'Navigation';

  @override
  String get kuerzelVollbild => 'Full screen';

  @override
  String get kuerzelSichtung => 'Culling mode';

  @override
  String get kuerzelBereicheWechseln => 'Switch between the main sections';

  @override
  String get kuerzelUebersichtOeffnen => 'Open this list';

  @override
  String get kuerzelVorherigesNaechstes => 'Previous / next photo';

  @override
  String get kuerzelLeertaste => 'Space';

  @override
  String get kuerzelNaechstesFoto => 'Next photo';

  @override
  String get kuerzelUmschaltZiffer => 'Shift + 0 – 9';

  @override
  String get kuerzelBewertenUndWeiter => 'Rate and go to the next photo';

  @override
  String get kuerzelBewertungSetzen => 'Set star rating';

  @override
  String get kuerzelFavoritUmschalten => 'Toggle favourite';

  @override
  String get kuerzelPapierkorbMitBestaetigung => 'Move to trash (asks first)';

  @override
  String get kuerzelSofortAblehnen => 'Reject and move on (no confirmation)';

  @override
  String get kuerzelWeiterNachBewertung =>
      'With “Next after rating” on in the bar: rate and go on, even without Shift';

  @override
  String kuerzelZoomWischen(String taste) {
    return '$taste + swipe';
  }

  @override
  String get kuerzelZoomImBild =>
      'Zoom into and out of the photo (works with a Magic Mouse too)';

  @override
  String get kuerzelDrittelRaster => 'Show or hide the rule-of-thirds grid';

  @override
  String get kuerzelFokusPeaking => 'Turn focus peaking on or off';

  @override
  String get timelineLeer => 'No photos in this library yet.';

  @override
  String get timelineJahre => 'Years';

  @override
  String get timelineDetails => 'Details';

  @override
  String loeschenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Delete $anzahl photos?',
      one: 'Delete photo?',
    );
    return '$_temp0';
  }

  @override
  String loeschenHinweis(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'They will be moved to the trash.',
      one: 'It will be moved to the trash.',
    );
    return '$_temp0';
  }

  @override
  String get albumNeu => 'New album';

  @override
  String get albumName => 'Album name';

  @override
  String get albenLeer => 'No albums yet.';

  @override
  String get albenIntelligente => 'Smart albums';

  @override
  String get albenGewoehnliche => 'Albums';

  @override
  String get albenOrdnerNeu => 'New folder';

  @override
  String get albenOrdnerName => 'Folder name';

  @override
  String get albenOrdnerUmbenennen => 'Rename folder';

  @override
  String get albenOrdnerAufloesen => 'Remove folder';

  @override
  String albenOrdnerAufloesenFrage(String name) {
    return 'Remove “$name”? The albums in it are kept and move to the top.';
  }

  @override
  String albenOrdnerAufgeloest(String name) {
    return 'Folder “$name” removed';
  }

  @override
  String get albenOrdnerNachOben => 'Move up';

  @override
  String get albenOrdnerNachUnten => 'Move down';

  @override
  String get albenOrdnerLeer => 'Empty – drag albums here.';

  @override
  String get albumInOrdner => 'Move to folder';

  @override
  String get albumOhneOrdner => 'No folder';

  @override
  String albumVerschoben(String album) {
    return 'Moved “$album”';
  }

  @override
  String get albumLoeschen => 'Delete album';

  @override
  String albumLoeschenFrage(String name) {
    return 'Delete “$name”? The photos stay in the library; only the album disappears.';
  }

  @override
  String albumLoeschenFrageGeteilt(String name) {
    return 'Delete “$name”? The photos stay in the library; only the album disappears – also for the accounts it is shared with.';
  }

  @override
  String get albumIntelligentLoeschen => 'Delete smart album';

  @override
  String albumIntelligentLoeschenFrage(String name) {
    return 'Remove “$name”? The photos stay; only the saved search disappears.';
  }

  @override
  String get albenIntelligentWoher =>
      'A smart album is a saved search: it does not collect photos, it shows whatever currently matches. You create one in Search, via the bookmark next to the search field.';

  @override
  String get erkundenPersonen => 'People';

  @override
  String get erkundenOrte => 'Places';

  @override
  String get erkundenLetzteAlben => 'Recently added albums';

  @override
  String get erkundenLetzteFotos => 'Recently added photos';

  @override
  String get erkundenZuletztAngesehen => 'Recently viewed';

  @override
  String get erkundenZuletztBearbeitet => 'Recently edited';

  @override
  String get erkundenZuletztGeteilt => 'Recently shared';

  @override
  String get zuletztTitel => 'Recent';

  @override
  String get zuletztAngesehen => 'Viewed';

  @override
  String get zuletztBearbeitet => 'Edited';

  @override
  String get zuletztGeteilt => 'Shared';

  @override
  String get zuletztLeerAngesehen =>
      'Nothing viewed yet. A photo counts once it has been in full screen for two seconds.';

  @override
  String get zuletztLeerBearbeitet => 'Nothing edited yet.';

  @override
  String get zuletztLeerGeteilt => 'Nothing shared or exported yet.';

  @override
  String get zuletztAus => 'History is turned off.';

  @override
  String get zuletztVerlaufFuehren => 'Keep history';

  @override
  String get zuletztVerlaufHinweis =>
      'Only this computer remembers what you view, share and export. Locked photos never appear here. “Recently edited” comes from the library and stays even when history is off.';

  @override
  String get zuletztVerlaufLeeren => 'Clear history';

  @override
  String get zuletztVerlaufLeerenFrage => 'Clear history?';

  @override
  String get zuletztVerlaufLeerenText =>
      '“Recently viewed” and “Recently shared” are cleared on this computer. The photos, links and album shares stay.';

  @override
  String get erkundenErinnerungen => 'Memories';

  @override
  String get ohneOrtLeer => 'No photos with a known location yet.';

  @override
  String get karteTitel => 'Map';

  @override
  String get karteAnsicht => 'Map view';

  @override
  String get karteTexturNachweis =>
      'Earth/star textures: Solar System Scope (CC BY 4.0)';

  @override
  String karteLuftbildNachweis(String nennung) {
    return 'Aerial imagery: $nennung';
  }

  @override
  String get karteGlobusLuftbildHinweis =>
      'The globe shows aerial imagery here. Streets and place names are in the map – tap a pin to switch to it at that spot.';

  @override
  String get kalenderLeer => 'Not enough photos for a year overview yet.';

  @override
  String get kalenderJahrLeer => 'No photos in this year.';

  @override
  String kalenderAnzahlFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos/videos',
      one: '$anzahl photo/video',
    );
    return '$_temp0';
  }

  @override
  String get sucheSpeichernTitel => 'Save search';

  @override
  String get sucheModellFehlt =>
      'Context search needs the image search model. You can download it in Settings under “AI models”.';

  @override
  String get sucheModellLaedt => 'Loading the image search model …';

  @override
  String get sucheOhneEmbeddings =>
      'No photo has been analysed for AI image search yet. The run is under Tools → Jobs (“CLIP embeddings”).';

  @override
  String get sucheOhneTexterkennung =>
      'No text has been recognised on any photo yet. The run is under Tools → Jobs (“Recognise text (OCR)”).';

  @override
  String sucheModellUnbrauchbar(String datei) {
    return 'The model $datei is on disk but cannot be opened. Download it again under Settings - AI models; search and AI tags need it.';
  }

  @override
  String sucheFehlgeschlagen(String fehler) {
    return 'Search failed: $fehler';
  }

  @override
  String get suchePlatzhalterKontext =>
      'e.g. “sunset over the sea”, “dog in the snow” …';

  @override
  String get suchePlatzhalterDateiname => 'File name …';

  @override
  String get suchePlatzhalterBeschreibung => 'Description …';

  @override
  String get suchePlatzhalterText => 'Text in the photo …';

  @override
  String get suchePlatzhalterBildunterschrift => 'e.g. “dog”, “sunset” …';

  @override
  String get werkzStaubText =>
      'Examines a sample of one camera\'s shots for a dark speck that keeps sitting in the same place.';

  @override
  String get staubTitel => 'Find sensor dust';

  @override
  String get staubErklaerung =>
      'Sensor dust sits in the same spot on every shot from the same camera. That is exactly how it is recognised: the app examines a sample spread across the whole period and reports only what keeps appearing in the same place. A single dark speck can be anything.';

  @override
  String get staubKeineKameras => 'No camera is recorded in this library.';

  @override
  String get staubSuchen => 'Search';

  @override
  String staubFortschritt(int erledigt, int gesamt) {
    return '$erledigt of $gesamt shots examined';
  }

  @override
  String staubNichtsGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'No sensor dust was found on $anzahl examined shots.',
      one: 'No sensor dust was found on the examined shot.',
    );
    return '$_temp0';
  }

  @override
  String staubGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl spots that keep appearing',
      one: '1 spot that keeps appearing',
    );
    return '$_temp0';
  }

  @override
  String staubAufWievielen(int treffer, int gesamt) {
    return 'on $treffer of $gesamt examined shots';
  }

  @override
  String staubUebersprungen(int anzahl, int gesamt) {
    return '$anzahl of $gesamt photos could not be read and were skipped.';
  }

  @override
  String get staubImEditorOeffnen =>
      'Open an affected shot in the image editor';

  @override
  String get allgKamera => 'Camera';

  @override
  String get sucheSatzVerwerfen => 'Undo interpretation and search literally';

  @override
  String get sucheOptionen => 'Search options';

  @override
  String get sucheAusloesen => 'Search';

  @override
  String get sucheAnleitung =>
      'Type something to search for, or pick search options.';

  @override
  String get sucheKeineTreffer => 'Nothing found.';

  @override
  String get viewerInfo => 'Info';

  @override
  String get viewerTeilen => 'Share';

  @override
  String get viewerExportieren => 'Export';

  @override
  String get viewerEntwickeln => 'Develop';

  @override
  String get viewerBearbeiten => 'Edit';

  @override
  String get viewerZuschneiden => 'Edit video';

  @override
  String get viewerDiaschauStarten => 'Start slideshow';

  @override
  String get viewerDiaschauStoppen => 'Stop slideshow';

  @override
  String get viewerFavoritSetzen => 'Mark as favourite (F)';

  @override
  String get viewerFavoritEntfernen => 'Remove from favourites (F)';

  @override
  String get viewerInGesperrtenOrdner =>
      'Move to the locked folder (encrypted)';

  @override
  String get viewerInPapierkorb => 'Move to trash (⌫)';

  @override
  String get viewerVorherigesFoto => 'Previous photo';

  @override
  String get viewerNaechstesFoto => 'Next photo';

  @override
  String get viewerInTimelineZeigen => 'Show this photo in the timeline';

  @override
  String get viewerAehnlicheZeigen => 'Show similar photos';

  @override
  String get viewerMetadatenBearbeiten => 'Edit metadata';

  @override
  String get viewerGesichterBearbeiten => 'Edit faces';

  @override
  String get viewerGesichterZeigen => 'Show faces';

  @override
  String get viewerGesichterVerbergen => 'Hide faces';

  @override
  String get viewerKeineGesichter => 'No face detected in this photo.';

  @override
  String get viewerOriginalNichtDa =>
      'The original is not on this device, and the server cannot be reached. Showing the preview.';

  @override
  String get viewerOriginalFehler => 'The original cannot be opened.';

  @override
  String get viewerGesichtBenennen => 'Name this face';

  @override
  String get viewerEntwicklungAnwenden => 'Paste develop settings';

  @override
  String get viewerEntwicklungAnwendenLang =>
      'Paste the copied develop settings onto this photo';

  @override
  String get viewerFokusPeaking => 'Focus peaking: highlight sharp edges (P)';

  @override
  String get viewerGesichtUnscharf => 'Even the sharpest face is soft';

  @override
  String get viewerTextZeigen => 'Highlight recognised text';

  @override
  String get viewerTextVerbergen => 'Hide text highlighting';

  @override
  String get viewerKeinText => 'No text was recognised in this photo.';

  @override
  String get viewerTextNochNicht =>
      'No text areas stored for this photo yet – a text recognition run will add them.';

  @override
  String viewerZeileKopiert(String text) {
    return '“$text” copied';
  }

  @override
  String get viewerFlachesSchwenken => 'Pan flat instead of on a sphere';

  @override
  String get viewerFlacheVorschau => 'Flat preview instead of 360° view';

  @override
  String get viewerExportZielordner => 'Choose a folder to export to';

  @override
  String viewerExportiert(String dateien) {
    return 'Exported: $dateien';
  }

  @override
  String viewerExportFehlgeschlagen(String fehler) {
    return 'Export failed: $fehler';
  }

  @override
  String viewerTeilenFehlgeschlagen(String fehler) {
    return 'Sharing failed: $fehler';
  }

  @override
  String get personenTab => 'People';

  @override
  String get personenUnbenannteTab => 'Unnamed faces';

  @override
  String get personenLeer =>
      'No people yet. Switch to the “Unnamed faces” tab, pick a few faces and assign them to a new person.';

  @override
  String get tiereTab => 'Pets';

  @override
  String get tiereLeer =>
      'No pets found yet. The search looks for dogs, cats and horses.';

  @override
  String get tiereOhneModell =>
      'Without the “Pet recognition” model Photo Vault finds no pets. You can download it under Settings › AI models.';

  @override
  String get tiereAmServer =>
      'The server searches for pets; what it finds arrives with the sync.';

  @override
  String tiereOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos have',
      one: '1 photo has',
    );
    return '$_temp0 not been searched for pets yet.';
  }

  @override
  String get tiereJetztSuchen => 'Search now';

  @override
  String get tiereSucheTitel => 'Search for pets';

  @override
  String get tiereNichtsZuSuchen =>
      'All photos have already been searched for pets.';

  @override
  String get tiereBenannt => 'Named pets';

  @override
  String tiereFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String tiereIstEs(String name) {
    return 'Is this $name?';
  }

  @override
  String tiereDasIst(String name) {
    return 'This is $name';
  }

  @override
  String get tiereAlleBestaetigen => 'Confirm all';

  @override
  String get tiereGruppen => 'Similar, not yet named';

  @override
  String get tiereEinzelne => 'More without a name';

  @override
  String tiereWeitere(int anzahl) {
    return '… and $anzahl more';
  }

  @override
  String get tiereBenennen => 'Name …';

  @override
  String get tiereBeiseitelegen => 'Set aside';

  @override
  String tiereBeiseitegelegt(int anzahl) {
    return 'Set aside ($anzahl)';
  }

  @override
  String get tiereZurueckholen => 'Bring back';

  @override
  String get tiereFotoOeffnen => 'Open photo';

  @override
  String get tiereWerIstDas => 'Who is this?';

  @override
  String get tiereNeuerName => 'Or a new pet: name';

  @override
  String get tiereUmbenennen => 'Rename …';

  @override
  String get tiereZusammenfuehrenMit => 'Is the same pet as …';

  @override
  String get tiereLoeschen => 'Delete pet';

  @override
  String tiereLoeschenText(String name) {
    return 'Delete “$name”? The photos stay; the pet on them is unnamed again.';
  }

  @override
  String get personenLangeDruecken => 'press and hold: merge';

  @override
  String get personenKeineUnbenannten =>
      'No unnamed faces (left). New ones appear here automatically as you import more photos or run another face scan. You can also mark individual ones yourself: open a photo, right-click → “Edit faces” → “Add a missing face – drag a frame”.';

  @override
  String get personenOhneGesichtsmodell =>
      'Without a face-detection model Photo Vault cannot find any faces.';

  @override
  String personenNochNichtDurchsucht(int offen) {
    String _temp0 = intl.Intl.pluralLogic(
      offen,
      locale: localeName,
      other: '$offen photos have not been scanned for faces yet.',
      one: 'One photo has not been scanned for faces yet.',
    );
    return '$_temp0 Until that is done, nothing can appear here.';
  }

  @override
  String get personenJetztSuchen => 'Scan for faces now';

  @override
  String get personenSucheLaeuft =>
      'The face scan is running. The first results will appear here once it is done.';

  @override
  String get personenSchwellenHinweis =>
      'The similarity threshold lives in Tools → Face recognition.';

  @override
  String get personenDoppelklickHinweis =>
      'Double-click a face to open the whole photo and check it.';

  @override
  String get personenAutomatischGruppieren => 'Group automatically';

  @override
  String get personenAehnlicheAuswaehlen => 'Also select similar';

  @override
  String get personenAehnlicheAbwaehlen => 'Deselect similar';

  @override
  String personenZuordnen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Assign $anzahl faces',
      one: 'Assign face',
    );
    return '$_temp0';
  }

  @override
  String get personenModellFehlt =>
      'Finding similar faces needs the SFace model (see Settings → Models).';

  @override
  String personenKeineAehnlichen(String schwelle) {
    return 'No faces found above the $schwelle similarity threshold.';
  }

  @override
  String get personenZuWenigeFuerClustering =>
      'Not enough unnamed faces with an embedding to group them.';

  @override
  String get personenKeineGruppen => 'No similar groups found.';

  @override
  String get personenDauertTitel => 'This may take a while';

  @override
  String personenDauertText(int anzahl) {
    return 'Found $anzahl unnamed faces. Grouping compares every face with every other one, which takes a while at this many (the app stays usable meanwhile). Start anyway?';
  }

  @override
  String personenZusammenfuehrenMit(String name) {
    return 'Merge “$name” into …';
  }

  @override
  String get personenZusammenfuehrenTitel => 'Confirm merge';

  @override
  String personenZusammenfuehrenText(String quelle, String ziel) {
    return 'Every photo of “$quelle” will be assigned to “$ziel”. “$quelle” is then deleted. This cannot be undone.';
  }

  @override
  String get personenZusammenfuehren => 'Merge';

  @override
  String get spracheTitel => 'Language';

  @override
  String get spracheSystem => 'System language';

  @override
  String get spracheDeutsch => 'Deutsch';

  @override
  String get spracheEnglisch => 'English';

  @override
  String get spracheHinweis =>
      'Affects the interface only. Your albums, tags and people\'s names stay as they are.';

  @override
  String get spracheVokabularTitel => 'Translate the tag vocabulary too?';

  @override
  String spracheVokabularText(int bekannt, int gesamt) {
    return '$bekannt of the $gesamt terms come from the vocabulary shipped with the app and can be translated reliably. Tags you have already assigned come along; nothing is lost.';
  }

  @override
  String spracheVokabularSelbstAngelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl terms you added yourself stay unchanged.',
      one: 'One term you added yourself stays unchanged.',
      zero: '',
    );
    return '$_temp0';
  }

  @override
  String get spracheVokabularUebersetzen => 'Translate';

  @override
  String get spracheVokabularBehalten => 'Leave unchanged';

  @override
  String spracheVokabularFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl terms translated.',
      one: 'One term translated.',
    );
    return '$_temp0';
  }

  @override
  String get erkundenKeineOrte =>
      'No places resolved yet (see Tools → Jobs, “Resolve country/region/city”).';

  @override
  String get erkundenKeineFotos => 'No photos imported yet.';

  @override
  String get karteKeineOrteLang =>
      'No photos with a known location yet.\n\nLocations come from a photo\'s GPS data during import, if it has any. You can also set one by hand in a photo\'s info panel (full screen → ⓘ).';

  @override
  String einstOrdnerNichtGeoeffnet(String pfad) {
    return 'Could not open the folder: $pfad';
  }

  @override
  String einstBibWechselnTitel(String name) {
    return 'Switch to “$name”?';
  }

  @override
  String get einstBibWechselnText =>
      'The app closes afterwards and opens the chosen library on the next start.\n\nNo photos are moved or deleted – both libraries stay exactly where they are.';

  @override
  String get einstBibGewechselt =>
      'The library has been switched. Nothing was moved. The app is closing now – please open it again.';

  @override
  String get einstBibHinzufuegenAuswahl =>
      'Pick the folder of an existing library – or an empty folder for a new one. Nothing is moved.';

  @override
  String get einstBibBestehendHinzugefuegt => 'Existing library added.';

  @override
  String get einstBibLeerHinzugefuegt =>
      'Empty folder added – switching to it creates a new, empty library.';

  @override
  String einstBibEntfernenTitel(String name) {
    return 'Remove “$name” from the list?';
  }

  @override
  String get einstBibEntfernenText =>
      'The library only disappears from this list. Photos, database and folder stay untouched, and you can add it back at any time.';

  @override
  String get einstBibNichtEntfernbar => 'This entry cannot be removed.';

  @override
  String get einstBibListe => 'Libraries';

  @override
  String get einstBibStandard => 'Default';

  @override
  String get einstBibHinzufuegen => 'Add library…';

  @override
  String get einstBibAusListeEntfernen =>
      'Remove from the list (deletes no photos)';

  @override
  String get einstBibNichtGefunden =>
      'Folder not found – is the drive connected?';

  @override
  String get einstBibWechselHinweis =>
      'Switching only changes which library opens – no photos are moved. To move the current library somewhere else, use “Change location” further down.';

  @override
  String get einstBibVorigeFassung => 'Restore previous version';

  @override
  String einstBibVorigeFassungStand(String datum) {
    return 'State of $datum, before this version of Photo Vault converted the library to a new format.';
  }

  @override
  String get einstBibVorigeFassungAktion => 'Restore';

  @override
  String get einstBibVorigeFassungTitel => 'Restore previous version?';

  @override
  String einstBibVorigeFassungText(String datum) {
    return 'The library returns to its state of $datum. Everything changed since then will be missing: newly imported photos, albums, ratings, keywords, people and edits. The files of photos imported since then stay in the library folder; the library integrity check under Tools finds them.\n\nThe current state is first placed next to the library as library.vor-wiederherstellung.sqlite. The app then closes. On the next start this version converts the library to the new format again. To keep working with the previous version of Photo Vault, install it before the next start.';
  }

  @override
  String get einstBibVorigeFassungLaeuft => 'Restoring the previous version …';

  @override
  String get einstBibVorigeFassungFertig =>
      'The previous version has been restored. The app will now close – please reopen it manually.';

  @override
  String get einstBibVorigeFassungFehler => 'Restore failed';

  @override
  String get einstSpeicherortTitel => 'Location of the active library';

  @override
  String get einstSpeicherortWaehlen =>
      'Photos, videos, thumbnails and the database move into this folder. Pick a folder that already exists (create it in Finder first if needed).';

  @override
  String get einstSpeicherortZuruecksetzenTitel => 'Reset the location?';

  @override
  String get einstSpeicherortZuruecksetzenText =>
      'The library moves back into the standard app support folder. The app closes afterwards – please open it again.';

  @override
  String get einstSpeicherortZuruecksetzenLaeuft => 'Resetting the location …';

  @override
  String get einstSpeicherortGeaendert =>
      'The location has changed. The app is closing now – please open it again so it loads the library from its new place.';

  @override
  String get einstImFinderAnzeigen => 'Show in Finder';

  @override
  String get einstAendern => 'Change…';

  @override
  String get einstZuruecksetzen => 'Reset';

  @override
  String get einstWirdBerechnet => 'calculating …';

  @override
  String get einstUeberwachtTitel => 'Watched folder';

  @override
  String get einstUeberwachtKeiner => 'No folder set up';

  @override
  String get einstUeberwachtErklaerung =>
      'Anything that turns up in a chosen folder is taken into the library by itself – every five minutes and on every start.';

  @override
  String get einstUeberwachtAktiv =>
      'Checked every five minutes. Only new or changed files are read; a file still being written is picked up next time. The files stay where they are.';

  @override
  String get einstUeberwachtWaehlen => 'Choose folder…';

  @override
  String get einstUeberwachtAndererWaehlen => 'Choose another folder…';

  @override
  String get einstUeberwachtBeenden => 'Stop watching';

  @override
  String get einstUeberwachtAuswahl =>
      'Choose a folder to keep an eye on for new photos. The files stay there; they are only added to the library as well.';

  @override
  String einstUeberwachtUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Took $anzahl new photos from the folder.',
      one: 'Took 1 new photo from the folder.',
    );
    return '$_temp0';
  }

  @override
  String get einstUrheberTitel => 'Creator and copyright';

  @override
  String get einstUrheberText =>
      'Photos whose file names neither a creator nor a copyright get these details on import. Whatever the file or its XMP sidecar says stays as it is. Exported photos and XMP sidecars carry the details; the export without metadata leaves them out.';

  @override
  String get einstUrheberFeld => 'Creator';

  @override
  String get einstUrheberFeldHinweis => 'First and last name';

  @override
  String get einstRechteFeld => 'Copyright';

  @override
  String einstRechteFeldHinweis(String platzhalter) {
    return '© $platzhalter First and last name';
  }

  @override
  String einstRechteJahr(String platzhalter) {
    return '$platzhalter stands for the year the photo was taken.';
  }

  @override
  String get einstUrheberGespeichert =>
      'Template saved. It applies to every photo that comes in from now on.';

  @override
  String get einstUrheberAnwenden => 'Apply to existing photos without details';

  @override
  String get einstUrheberAnwendenText =>
      'Fills in photos in the library that carry neither a creator nor a copyright. Existing details stay, and locked photos are left alone.';

  @override
  String get einstUrheberLiestDateien =>
      'Reading what the files already say first …';

  @override
  String einstUrheberAngewendet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Filled in $anzahl photos.',
      one: 'Filled in 1 photo.',
      zero: 'No photo without details found.',
    );
    return '$_temp0';
  }

  @override
  String get einstUrheberAmServer =>
      'The server fills in the photos; the details arrive with the next sync.';

  @override
  String get einstUrheberKeineVorlage => 'Enter and save a template first.';

  @override
  String einstUrheberFehler(String fehler) {
    return 'Failed: $fehler';
  }

  @override
  String get einstUrheberJeKamera => 'Different for individual cameras';

  @override
  String get einstUrheberJeKameraText =>
      'In the camera presets you can set a creator and copyright of their own for each camera. They then replace this template.';

  @override
  String get einstKiHinweis =>
      'As in digiKam, every AI feature runs offline on this machine. The model files are not bundled with the app but downloaded on demand from official open-source sources – once, after which everything works offline.';

  @override
  String get einstFormateStapelnTitel =>
      'Stack the same photo in different file formats';

  @override
  String einstFormateStapelnFehler(String fehler) {
    return 'Stacking failed: $fehler';
  }

  @override
  String get einstFormateStapelnText =>
      'If a photo exists as both HEIC and JPG or RAW and JPG, the timeline shows one version. A downsized copy from a messenger app also goes behind its original, recognised by the picture itself. The others stay behind it. Switching this off shows them separately again.';

  @override
  String get einstAutoAnalyseTitel =>
      'Run AI analysis automatically after importing';

  @override
  String get einstAutoAnalyseText =>
      'Importing only files the photos away, which keeps it fast. Faces, text recognition, image search and descriptions follow in the background. Switched off, you can start them by hand under Tools at any time.';

  @override
  String get einstNurErkennung =>
      'Detection only (recognition still needs the SFace model)';

  @override
  String get einstAufgabenTitel => 'Task overview';

  @override
  String get einstAufgabenText =>
      'Every analysis with the number of photos still waiting, each one startable on its own';

  @override
  String get einstModellLoeschen => 'Delete model';

  @override
  String einstModellNichtGeladen(String beschreibung) {
    return '$beschreibung\n\nThe model this needs is not downloaded yet.';
  }

  @override
  String get einstVokabularText =>
      'Terms the image search model (CLIP) applies automatically to newly imported photos. Changes here only affect future photos – to apply them to the existing library, see Tools → “Jobs” → “AI tags” → “All”.';

  @override
  String get einstBegriffHinzufuegenFeld => 'Add a term …';

  @override
  String get einstBegriffHinzufuegen => 'Add term';

  @override
  String get einstOrteText =>
      'Turns a photo\'s GPS position into country, state or province and city – entirely locally, via the nearest known city (GeoNames data), without asking an online map service. Needed for the country, state and city filters in the search options.';

  @override
  String get einstGeoTitel => 'GeoNames – cities, countries, states';

  @override
  String einstGeoText(String lizenz) {
    return 'Cities from 1000 inhabitants worldwide (~10 MB). Licence: $lizenz.';
  }

  @override
  String get einstGeoLoeschen => 'Delete the GeoNames data';

  @override
  String get einstGesperrtText =>
      'Encrypts private photos with AES-256 – real encryption, not just a display filter – and hides them everywhere else (timeline, search, albums, people, map, backup). Without the PIN there is no way back.';

  @override
  String get einstGesperrtEntsperrt =>
      'PIN set up – already unlocked for this session.';

  @override
  String get einstGesperrtOeffnen => 'Open';

  @override
  String get einstPinAendern => 'Change PIN';

  @override
  String get einstGesperrtAufloesenText =>
      'Every photo in the locked folder is decrypted and becomes visible again everywhere (timeline, search, albums, people, map, backup). This cannot be undone.';

  @override
  String get einstBackupVerschluesselungTitel => 'Backup encryption';

  @override
  String get einstBackupVerschluesselungText =>
      'Lets you encrypt manual and automatic backups with AES-256. Its own passphrase, separate from the locked folder\'s PIN – a backup often ends up elsewhere and has to be decryptable without this machine.';

  @override
  String get einstBackupEntsperrt =>
      'Set up – already unlocked for this session.';

  @override
  String get einstBackupGesperrt =>
      'Set up – you will be asked at the next backup.';

  @override
  String get einstBackupAendern => 'Change';

  @override
  String get einstBackupNieGesichert => 'Never backed up.';

  @override
  String get einstBackupVerschluesseln => 'Encrypt backup';

  @override
  String get einstBackupPassphraseAbfrage =>
      'Asks for the backup passphrase above when needed.';

  @override
  String get einstBackupZielWaehlen =>
      'Choose a backup destination (e.g. your Dropbox or Google Drive folder)';

  @override
  String get einstBackupOrdnerWaehlen =>
      'Choose the backup folder (the one containing “PhotoVault-Backup” or “originals”)';

  @override
  String get einstBackupEntschluesselnTitel => 'Turn off backup encryption?';

  @override
  String get einstBackupEntschluesselnText =>
      'New backups will no longer be encrypted. Encrypted backups already at the destination stay as they are and remain decryptable only with the previous passphrase.';

  @override
  String einstBackupErgebnis(String text) {
    return 'Automatic backup: $text';
  }

  @override
  String einstBackupFehlgeschlagen(String fehler) {
    return 'Automatic backup failed: $fehler';
  }

  @override
  String get einstBackupKeineNeuen =>
      'No new files – refreshing the database snapshot.';

  @override
  String get einstBackupZielHinweis =>
      'Point this at your local Dropbox or Google Drive folder, for instance – that provider\'s desktop app then uploads the files to the cloud for you.';

  @override
  String get einstBackupAutoHinweis =>
      'Runs only while the app is open (there is no background service) – it checks at start-up and every 30 minutes afterwards whether the interval has elapsed. Always encrypted, and alongside the original files it saves a snapshot of the whole database (faces, places, tags, albums, favourites, …) so the complete state can be restored after data loss. It never deletes anything at the destination – local deletions are deliberately not mirrored.';

  @override
  String get einstBackupZuerstZiel => 'Choose a destination folder first.';

  @override
  String get einstBackupKeinOrdner => 'No folder chosen.';

  @override
  String get einstBackupAutoZielWaehlen =>
      'Choose the destination for automatic backups';

  @override
  String get einstWaehlen => 'Choose…';

  @override
  String get einstStuendlich => 'Hourly';

  @override
  String get einstTaeglich => 'Daily';

  @override
  String get einstWoechentlich => 'Weekly';

  @override
  String get einstBackupGrenzeText =>
      'Caps how much each run writes to the destination. Worth setting for cloud folders: otherwise the upload falls behind for days. The rest follows at the next interval.';

  @override
  String get einstNieAusgefuehrt => 'Never run.';

  @override
  String get einstBackupPassphraseGesperrt =>
      'The backup passphrase still needs unlocking for this session before the automatic backup can run – via “Sync now”, for instance.';

  @override
  String get einstPapierkorbText =>
      'Permanently deletes photos and videos once the chosen period has passed since they went to the trash – irreversibly, including from the locked folder\'s PIN-protected trash. Off by default.';

  @override
  String get einstPapierkorbAus => 'Trash expiry is switched off by default.';

  @override
  String get einstResetText =>
      'Irreversibly deletes ALL photos, videos and the entire database of this library, then starts over with an empty one. Downloaded AI models and geo data are kept, so nothing needs downloading again.';

  @override
  String get einstResetTitel => 'Reset the database';

  @override
  String get einstResetKurz =>
      'Deletes all media and metadata – cannot be undone.';

  @override
  String get einstResetKnopf => 'Reset…';

  @override
  String get einstResetBestaetigenTitel => 'Really reset the database?';

  @override
  String get einstResetBestaetigenText =>
      'IRREVERSIBLY deletes all photos, videos, thumbnails and the entire database of this library (albums, people, tags, places, favourites, locked folder, trash, saved searches, …). Downloaded AI models and geo data are kept. Make a backup first if you are unsure – this CANNOT be undone.';

  @override
  String get einstResetWort => 'RESET';

  @override
  String get einstResetEndgueltig => 'Reset for good';

  @override
  String get einstResetLaeuft => 'Deleting the library …';

  @override
  String get einstResetFertig =>
      'The library has been deleted completely. The app is closing now – please open it again to start with an empty library.';

  @override
  String get einstResetFehlgeschlagen => 'Reset failed';

  @override
  String get einstResetTextVerbunden =>
      'This library is a copy of a library on the server. Resetting only empties the copy on this computer and then reloads it from the server; nothing is deleted on the server.';

  @override
  String get einstResetKurzVerbunden =>
      'Empties the local copy and reloads it from the server.';

  @override
  String get einstResetBestaetigenTextVerbunden =>
      'Empties the copy of this library on this computer – database, previews and cached originals – and reloads it from the server. Nothing is deleted on the server. The connection and sign-in stay, as do the PIN of the locked folder and this computer\'s settings. Changes the server has not received yet are lost.';

  @override
  String get einstResetLaeuftVerbunden =>
      'Reloading the copy from the server …';

  @override
  String get einstResetFertigVerbunden =>
      'The copy has been reloaded from the server. The app is closing now – please open it again.';

  @override
  String get einstUeberTitel => 'About this app';

  @override
  String get einstKeineModelle => 'No AI models downloaded';

  @override
  String einstModelleGeladen(int geladen, int gesamt) {
    return '$geladen of $gesamt AI models downloaded';
  }

  @override
  String get einstModelleUnbenutzt =>
      'The AI features stay unused without them.';

  @override
  String get einstAktualisierungHinweis =>
      'The check asks the public release list once for the latest version number. Nothing about your library is sent, and it happens only when you press this button – never on its own.';

  @override
  String get einstAktualisierungAppStore =>
      'Updates come through the Mac App Store.';

  @override
  String einstAktualisierungNeuer(String version) {
    return 'A newer version is available: $version';
  }

  @override
  String get einstAktualisierungAktuell => 'This version is up to date.';

  @override
  String einstAktualisierungFehler(String fehler) {
    return 'Check failed: $fehler';
  }

  @override
  String get einstVerschiebenFehlgeschlagen => 'Moving failed';

  @override
  String einstVerschiebenKeinZugriff(String ordner) {
    return 'Photo Vault is not allowed to write to “$ordner”. Check the permissions of this folder and the folders inside it, or choose another one. The library stays where it was.';
  }

  @override
  String einstVerschiebenKeinPlatz(String ordner) {
    return 'There is not enough space in “$ordner” for the library. The library stays where it was.';
  }

  @override
  String einstVerschiebenKopieFehler(String ordner, String grund) {
    return 'The library could not be copied completely to “$ordner” ($grund). It stays where it was.';
  }

  @override
  String get einstVerschiebenDateiUnvollstaendig =>
      'a file did not arrive completely';

  @override
  String get einstWechselnFehlgeschlagen => 'Switching failed';

  @override
  String get einstNeustartTitel => 'Restart required';

  @override
  String get einstNeustartNachFehler =>
      'The library database had already been closed for this operation, so Photo Vault needs to restart. The app will now close – please reopen it manually afterwards.';

  @override
  String get einstUebersetzeBeschreibungTitel =>
      'Translate image descriptions into the interface language';

  @override
  String get einstUebersetzeBeschreibungText =>
      'The description model only produces English, and there is no comparably small German one. With the “Translation English → German” model downloaded, every new description is translated as well. The English original is kept, and search finds both.';

  @override
  String get einstUebersetzeSucheTitel => 'Translate search terms and tags';

  @override
  String get einstUebersetzeSucheText =>
      'The text side of the image search model only understands English, while the tag vocabulary is German. Switched on, search terms and vocabulary go through the translation first. Measured across 103 photos it is more precise for 33 of 56 terms and worse for 19 – and it assigns noticeably fewer tags. Worth trying, not worth defaulting to.';

  @override
  String get allgEntfernen => 'Remove';

  @override
  String get allgEinrichten => 'Set up';

  @override
  String get allgHerunterladen => 'Download';

  @override
  String get allgAktiv => 'On';

  @override
  String get einstAbschnittErscheinungsbild => 'Appearance';

  @override
  String get einstAbschnittModelle => 'AI models (local & open source)';

  @override
  String get einstAbschnittHintergrund => 'Background tasks';

  @override
  String get einstAbschnittVokabular => 'AI tagging vocabulary';

  @override
  String get einstAbschnittStandortdaten =>
      'Location data (local & open source)';

  @override
  String get einstAbschnittGesperrterOrdner => 'Locked folder';

  @override
  String get einstAbschnittManuellesBackup => 'Manual cloud backup';

  @override
  String get einstAbschnittAutoBackup => 'Automatic backup';

  @override
  String get einstAbschnittPapierkorb => 'Trash';

  @override
  String get einstAbschnittGefahrenzone => 'Danger zone';

  @override
  String get einstDesign => 'Theme';

  @override
  String get einstDesignHell => 'Light';

  @override
  String get einstDesignDunkel => 'Dark';

  @override
  String get einstDesignSystem => 'System';

  @override
  String get einstUeberwachtNichtsNeues => 'Folder set up – nothing new found.';

  @override
  String get einstBibWechselnAktion => 'Switch';

  @override
  String get einstBibWechselnLaeuft => 'Switching library …';

  @override
  String get einstBibAktiv => 'open';

  @override
  String get einstBibImmerVorhanden => 'always present';

  @override
  String get einstSpeicherort => 'Storage location';

  @override
  String get einstSpeicherortVerschiebenLaeuft => 'Moving library …';

  @override
  String einstSpeicherortFortschritt(
    String kopiert,
    String gesamt,
    int dateien,
    int dateienGesamt,
  ) {
    return '$kopiert of $gesamt · $dateien of $dateienGesamt files';
  }

  @override
  String get einstSpeicherbedarf => 'Space used';

  @override
  String get belegung_originals => 'Originals';

  @override
  String get belegung_previews => 'Previews';

  @override
  String get belegung_thumbnails => 'Thumbnails';

  @override
  String get belegung_developed => 'Developed versions';

  @override
  String get belegung_restored => 'Restored versions';

  @override
  String get belegung_trimmed => 'Trimmed videos';

  @override
  String get belegung_masks => 'Masks';

  @override
  String get belegung_faces => 'Face crops';

  @override
  String get belegung_tiere => 'Pet crops';

  @override
  String get belegung_luts => 'Colour tables';

  @override
  String get belegung_trash => 'Trash';

  @override
  String get belegung_datenbank => 'Database';

  @override
  String get belegung_sonstiges => 'Other';

  @override
  String einstModellLaedt(String titel) {
    return 'Downloading “$titel” …';
  }

  @override
  String get einstModellePruefenTitel => 'Verify models';

  @override
  String get einstModellePruefenText =>
      'Recomputes the checksum of every installed model file and compares it with the catalogue. Takes a few seconds. Finds files that changed after they were downloaded – the download itself is always checked.';

  @override
  String einstModellePruefenLaeuft(String datei) {
    return 'Verifying: $datei';
  }

  @override
  String einstModellePruefenAlleGut(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl model files checked, all match.',
      one: 'One model file checked, it matches.',
    );
    return '$_temp0';
  }

  @override
  String get einstModellePruefenNichtsDa => 'No model is installed.';

  @override
  String get einstModellePruefenBefundTitel => 'Model files that stand out';

  @override
  String get einstModellePruefenBefundText =>
      'These files are not the ones the catalogue names. Delete the affected model and download it again – only then is what it produces trustworthy.';

  @override
  String get einstModellZustandFehlt => 'missing';

  @override
  String get einstModellZustandZuKurz => 'wrong length';

  @override
  String get einstModellZustandWeichtAb => 'content differs';

  @override
  String einstModelleBelegterPlatz(String groesse) {
    return 'Space used by all models: $groesse';
  }

  @override
  String einstModellLizenzZeile(String lizenz) {
    return 'Licence: $lizenz';
  }

  @override
  String get einstGesichtserkennungAktiv => 'Face detection active';

  @override
  String get einstGesichtserkennungBeides =>
      'Detection + recognition embeddings active';

  @override
  String get einstGesichtserkennungInaktiv =>
      'Inactive – download the YuNet model above';

  @override
  String get einstGeoLaedt => 'Downloading location data …';

  @override
  String get einstPinEinrichten => 'Set up a PIN';

  @override
  String get einstGesperrterOrdner => 'Locked folder';

  @override
  String get einstPinEingerichtet => 'PIN is set.';

  @override
  String get einstPinEntfernen => 'Remove PIN';

  @override
  String get einstGesperrtAufloesenTitel => 'Remove PIN protection?';

  @override
  String get einstSitzungSperren => 'Lock this session now';

  @override
  String get einstPassphraseEinrichten => 'Set up a passphrase';

  @override
  String get einstBackupPassphrase => 'Backup passphrase';

  @override
  String get einstBackupPassphraseEingeben => 'Enter the backup passphrase';

  @override
  String get einstBackupSichertLaeuft => 'Backing up the library …';

  @override
  String get einstBackupWiederherstellenLaeuft => 'Restoring the library …';

  @override
  String get einstLetztesBackup => 'Last backup';

  @override
  String einstBackupZusammenfassung(String datum, int anzahl, String ziel) {
    return '$datum – $anzahl file(s) to $ziel';
  }

  @override
  String get einstJetztSichern => 'Back up now';

  @override
  String get einstWiederherstellen => 'Restore';

  @override
  String get einstBackupPruefen => 'Verify backup';

  @override
  String get einstBackupPruefungLaeuft => 'Checking recoverability …';

  @override
  String einstBackupPruefungErfolgreich(int anzahl) {
    return '$anzahl file(s) can be fully restored.';
  }

  @override
  String einstBackupPruefungFehler(int gueltig, int fehlend, int beschaedigt) {
    return '$gueltig valid, $fehlend missing, $beschaedigt corrupted.';
  }

  @override
  String get einstZielordner => 'Destination folder';

  @override
  String get einstIntervall => 'Interval';

  @override
  String get einstIntervallSechsStunden => 'Every 6 hours';

  @override
  String get einstMengeJeLauf => 'Amount per run';

  @override
  String get einstUnbegrenzt => 'Unlimited';

  @override
  String get einstLetzterLauf => 'Last run';

  @override
  String get einstJetztSynchronisieren => 'Synchronise now';

  @override
  String get einstNachTagen => 'After';

  @override
  String einstTageDropdown(int tage) {
    return '$tage days';
  }

  @override
  String get einstDatenbank => 'Database';

  @override
  String einstDatenbankStand(int version) {
    return 'Version $version';
  }

  @override
  String einstBauZeile(String bau, String system, String systemversion) {
    return 'Build $bau · $system $systemversion';
  }

  @override
  String get einstLizenzen => 'Licences';

  @override
  String get einstLizenzenText =>
      'The licences of the bundled fonts and of every library in use.';

  @override
  String get einstUnterstuetzen => 'Support Photo Vault';

  @override
  String get einstUnterstuetzenText =>
      'Photo Vault is free and has no ads. If you would like to support the work on it, you can buy a coffee on Ko-fi.';

  @override
  String get einstNachAktualisierungSuchen => 'Check for updates';

  @override
  String get modellYunetTitel => 'Face detection – YuNet';

  @override
  String get modellYunetText =>
      'Finds faces (bounding boxes) in photos. A lightweight CNN, part of the OpenCV Zoo.';

  @override
  String get modellYunetLizenz => 'Apache-2.0';

  @override
  String get modellSfaceTitel => 'Face recognition – SFace';

  @override
  String get modellSfaceText =>
      'Computes one embedding per face so that similar or identical faces group together while you assign them by hand. Part of the OpenCV Zoo.';

  @override
  String get modellSfaceLizenz => 'Apache-2.0';

  @override
  String get modellClipTitel => 'AI image search – CLIP ViT-B/32';

  @override
  String einstAlleModelleLaden(int anzahl) {
    return 'Download all missing ($anzahl)';
  }

  @override
  String get einstAlleModelleDa => 'All models are ready';

  @override
  String einstAlleModelleLaeuft(int nummer, int gesamt) {
    return 'Model $nummer of $gesamt';
  }

  @override
  String get modellClipText =>
      'Lets you search for photos in plain language (for example “sunset over the sea”). Original OpenAI weights, exported as separate image and text encoder ONNX graphs.';

  @override
  String get modellClipLizenz => 'MIT (weights: OpenAI CLIP, see source)';

  @override
  String get modellSamTitel => 'AI object masks – SAM ViT-Base';

  @override
  String get modellSamText =>
      'Lets you adjust one chosen area instead of the whole picture in the develop screen – brightening only the sky, say. You place foreground and background points, and a promptable segmentation model proposes the matching mask.';

  @override
  String get modellSamLizenz =>
      'Apache-2.0 (weights: Meta Segment Anything, see source)';

  @override
  String get modellCaptionTitel => 'AI image captions – Florence-2 (English)';

  @override
  String get modellCaptionText =>
      'Generates a caption for each photo – for search and as a quick overview. It also reads text in the image, such as shop signs or place names. Output is English; the app can translate it into your language with a separate model. There is no comparably small multilingual model – the multilingual ones are gigabytes in size.';

  @override
  String get modellCaptionLizenz =>
      'MIT (base: microsoft/Florence-2-base-ft, ONNX port: onnx-community)';

  @override
  String get modellOcecTitel => 'Closed-eye detection – OCEC';

  @override
  String get modellOcecText =>
      'Marks faces with closed eyes while you cull – a quicker way to weed out blinks from portrait and group series.';

  @override
  String get modellOcecLizenz => 'MIT';

  @override
  String get modellTiereTitel => 'Pet recognition – YOLOX-S and DINOv2';

  @override
  String get modellTiereText =>
      'Finds dogs, cats and horses in photos and recognises the same animal in other photos. You name them under People › Pets. Only photos where image search (CLIP) suspects an animal are searched; without CLIP the detector looks at every photo.';

  @override
  String get modellTiereLizenz =>
      'Apache-2.0 (YOLOX: Megvii, via OpenCV Zoo; DINOv2: Meta, ONNX export: Xenova)';

  @override
  String get modellEsrganTitel => 'AI restoration – Real-ESRGAN x4';

  @override
  String get modellEsrganText =>
      'Scales a photo up by a factor of four and removes noise along the way. Runs as a background queue (Settings/Develop) and takes several minutes depending on the size of the photo. “Upscale …” (2×, 3×, 4×) in the full-screen view and in Develop uses it as well.';

  @override
  String get modellNafnetTitel => 'AI denoise (NAFNet)';

  @override
  String get modellNafnetText =>
      'Removes noise from high-ISO photos without changing the resolution – in Develop, with adjustable strength. Trained on real sensor noise (SIDD). Runs on the device, about half a minute to a minute per photo.';

  @override
  String get modellNafnetLizenz => 'MIT (NAFNet, Megvii Research)';

  @override
  String get modellSchaerfenTitel => 'AI sharpen (NAFNet)';

  @override
  String get modellSchaerfenText =>
      'Sharpens photos blurred by camera shake without changing the resolution; the result is added as a variant next to the original. Trained on motion blur, it helps only a little against missed focus. Runs on the device in the AI restoration queue, a few minutes depending on size.';

  @override
  String get modellSchaerfenLizenz =>
      'MIT (NAFNet, Megvii Research), Apache 2.0 (BasicSR)';

  @override
  String get entwEntrauschen => 'AI denoise …';

  @override
  String get entwEntrauschenModellFehlt =>
      'AI denoise: first download the model under Settings → AI models';

  @override
  String get entwEntrauschenTitel => 'AI denoise';

  @override
  String get entwEntrauschenText =>
      'The photo, as currently developed, goes through a network trained on real sensor noise at full size. The result is shown like a restoration and can be undone with “Remove restoration”. The network also smooths fine structure – the strength brings some of it back.';

  @override
  String entwEntrauschenStaerke(String prozent) {
    return 'Strength $prozent %';
  }

  @override
  String entwEntrauschenLaeuft(int fertig, int gesamt) {
    return 'Denoising … $fertig of $gesamt tiles';
  }

  @override
  String get entwEntrauschenFertig => 'Denoised.';

  @override
  String entwEntrauschenFehler(String grund) {
    return 'Denoising failed: $grund';
  }

  @override
  String get modellEsrganLizenz =>
      'BSD-3-Clause (original Real-ESRGAN weights)';

  @override
  String get modellEnDeTitel => 'Translation English → German – OPUS-MT';

  @override
  String get modellEnDeText =>
      'Translates the automatically generated captions into German. The captioning model itself only produces English, so without this you have to search in English for what you see in German. About 100 MB.';

  @override
  String get modellEnDeLizenz =>
      'Apache-2.0 (base: Helsinki-NLP/opus-mt-en-de, ONNX port: Xenova)';

  @override
  String get modellDeEnTitel => 'Translation German → English – OPUS-MT';

  @override
  String get modellDeEnText =>
      'Translates German search terms and tags before they reach the AI image search, whose text encoder only understands English. About 100 MB.';

  @override
  String get modellDeEnLizenz =>
      'Apache-2.0 (base: Helsinki-NLP/opus-mt-de-en, ONNX port: Xenova)';

  @override
  String get werkzKeineUnbewerteten => 'No unrated photos found.';

  @override
  String get werkzKeinePassenden => 'No matching photos found.';

  @override
  String get werkzGesichterScannenTitel => 'Scan for faces';

  @override
  String get werkzScanneNeue => 'Scanning new photos …';

  @override
  String get werkzScanneAlle => 'Scanning all photos again …';

  @override
  String get werkzErstelleFehlende => 'Creating the missing previews …';

  @override
  String get werkzErstelleAlle => 'Rebuilding all previews …';

  @override
  String get werkzRendereNeu => 'Re-rendering developed photos …';

  @override
  String get werkzKeineEntwickelten => 'No developed photos found.';

  @override
  String werkzRendernBilanz(int getan, int gesamt, int uebersprungen) {
    String _temp0 = intl.Intl.pluralLogic(
      uebersprungen,
      locale: localeName,
      other: '$uebersprungen photos were left as they were',
      one: 'one photo was left as it was',
    );
    return '$getan of $gesamt re-rendered – $_temp0: their colour table is missing on this computer, or rendering failed.';
  }

  @override
  String get werkzPruefeLivePhotos => 'Looking for Live Photo pairs …';

  @override
  String get werkzKeineUnverknuepften => 'No unlinked photos found.';

  @override
  String get werkzBerechneEmbeddings => 'Computing CLIP embeddings …';

  @override
  String get werkzAlleHabenEmbedding => 'Every photo already has an embedding.';

  @override
  String get werkzBerechneKiTags => 'Computing AI tags …';

  @override
  String get werkzLeseOrte => 'Reading locations from photos …';

  @override
  String get werkzAlleHabenOrt =>
      'Every photo already has a location (or no EXIF GPS data).';

  @override
  String get werkzLoeseOrteAuf => 'Resolving country/region/city …';

  @override
  String get werkzAlleAufgeloest =>
      'Every photo with a known location has already been resolved.';

  @override
  String get werkzLeseKameradaten => 'Reading camera data from photos …';

  @override
  String get werkzAlleHabenKameradaten =>
      'Every photo already has camera data (or no matching EXIF data).';

  @override
  String get werkzSchreibeXmp => 'Writing XMP sidecars …';

  @override
  String werkzXmpBilanz(int geschrieben, int gesamt, int uebersprungen) {
    return '$geschrieben of $gesamt written, $uebersprungen skipped (unreadable or duplicate)';
  }

  @override
  String get werkzKeineFotosGesperrt =>
      'No photos found (locked photos are skipped).';

  @override
  String get werkzErkenneText => 'Recognising text in photos …';

  @override
  String get werkzAlleTextDurchsucht =>
      'Every photo has already been searched for text.';

  @override
  String get werkzErzeugeBeschreibungen => 'Generating image captions …';

  @override
  String get werkzAlleHabenBeschreibung =>
      'Every photo already has an AI caption.';

  @override
  String get werkzBerechneUnschaerfe => 'Computing blur scores …';

  @override
  String get werkzAlleHabenUnschaerfe =>
      'A blur score has already been computed for every photo.';

  @override
  String get werkzAbschnittStatistik => 'Statistics';

  @override
  String get werkzAnalyseseiteTitel => 'Analysis page';

  @override
  String get werkzAnalyseseiteText =>
      'Number of photos and videos, disk space, shots per year and month, most-used cameras';

  @override
  String get werkzAbschnittGesichtserkennung => 'Face detection';

  @override
  String get werkzSchwelleLabel =>
      'Similarity threshold for\n\"Select similar as well\"';

  @override
  String get werkzSchwelleErklaerung =>
      'Higher values mean a stricter match: fewer hits, but safer ones. It applies to the \"Select similar as well\" button under \"Unnamed faces\" in the People tab.';

  @override
  String get werkzAbschnittVorschau => 'Previews';

  @override
  String get werkzHeicTitel => 'HEIC/HEIF & RAW support';

  @override
  String get werkzHeicAktiv =>
      'Active – iPhone photos (HEIC) and RAW files (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 and the rest) go through native macOS image conversion.';

  @override
  String get werkzHeicInaktiv =>
      'Inactive – the native Swift file still has to be added to the Xcode project (see the README). JPG/PNG/WebP/GIF/BMP/TIFF work without it.';

  @override
  String get werkzHeicWerkzeugeAktiv =>
      'Active – iPhone photos (HEIC) and RAW files (DNG, CR2/CR3, NEF, ARW, RAF, ORF, RW2 and the rest) go through the bundled tools.';

  @override
  String werkzHeicWerkzeugeFehlen(String namen) {
    return 'Limited – missing: $namen. The formats that depend on them stay without a preview; JPG/PNG/WebP/GIF/BMP/TIFF keep working.';
  }

  @override
  String get werkzNeuRendernTitel => 'Re-render developed photos';

  @override
  String get werkzAbschnittOrte => 'Locations';

  @override
  String get werkzOrteAufloesenTitel => 'Resolve country/region/city';

  @override
  String get werkzAbschnittKamera => 'Camera';

  @override
  String get werkzPresetsTitel => 'Manage camera presets';

  @override
  String get werkzPresetsText =>
      'Automatically put photos from a particular camera into an album or tag, or mark them as favourites, as they are imported – digiKam\'s \"preset the camera for import\" by another name.';

  @override
  String get werkzRegelnTitel => 'Manage automation rules';

  @override
  String get werkzRegelnText =>
      'Automatically put photos into an album or tag, or mark them as favourites, based on location, AI tag or capture date – like camera presets, but for other conditions.';

  @override
  String get werkzAllesNachholenTitel => 'Catch up on all analysis now';

  @override
  String get werkzAllesNachholenText =>
      'Starts every expensive step one after another in the background: image analysis (blur, faces, image search), video stills, text recognition, tags, pets, captions, speech recognition and recognition of named people. Each step skips what it already has, and the app stays usable throughout.';

  @override
  String get werkzAbschnittBibliothek => 'Library';

  @override
  String get werkzSichtenTitel => 'Cull unrated photos';

  @override
  String get werkzSichtenText =>
      'Opens every photo and video that is still unrated in full-screen culling mode, for going through and rating them quickly.';

  @override
  String get werkzDuplikateTitel => 'Find duplicates & similar photos';

  @override
  String get werkzDuplikateText => 'Based on the CLIP image embeddings';

  @override
  String get aufrTitel => 'Clean up';

  @override
  String get aufrText =>
      'Lists to go through: screenshots, received images, blurry photos, the largest videos and month by month. Keep, archive or trash each photo.';

  @override
  String get aufrListeBildschirmfotos => 'Screenshots';

  @override
  String get aufrListeBildschirmfotosText =>
      'By file name, or PNG without camera data';

  @override
  String get aufrListeEmpfangen => 'Received';

  @override
  String get aufrListeEmpfangenText =>
      'Messenger images and photos without camera data';

  @override
  String get aufrListeUnscharf => 'Blurry';

  @override
  String get aufrListeUnscharfText => 'Blurriest photo first';

  @override
  String get aufrListeGrosseVideos => 'Largest videos';

  @override
  String get aufrListeGrosseVideosText => 'Largest video first';

  @override
  String get aufrListeMonat => 'Month by month';

  @override
  String get aufrListeMonatText =>
      'Everything from one month, oldest month first';

  @override
  String aufrAnzahl(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items',
      one: '1 item',
    );
    return '$_temp0 · $groesse';
  }

  @override
  String get aufrNichts => 'Nothing left to go through here.';

  @override
  String get aufrDurchsehen => 'Review';

  @override
  String get aufrBehalten => 'Keep';

  @override
  String get aufrArchiv => 'Archive';

  @override
  String get aufrPapierkorb => 'Trash';

  @override
  String get aufrSpaeter => 'Later';

  @override
  String get aufrTasten =>
      'Keys: → keep, ↑ archive, ← or Delete trash, ↓ later, Z undo. Or swipe: right, up, left.';

  @override
  String aufrPosition(int nummer, int gesamt) {
    return '$nummer of $gesamt';
  }

  @override
  String get aufrVorgemerkt => 'Marked for the trash';

  @override
  String get aufrFertigTitel => 'All done';

  @override
  String aufrBilanz(int behalten, int archiv, int papierkorb) {
    return '$behalten kept, $archiv archived, $papierkorb marked for the trash.';
  }

  @override
  String aufrPapierkorbFrage(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items',
      one: '1 item',
    );
    return 'Move $_temp0 to the trash? $groesse will be freed once it is emptied.';
  }

  @override
  String get aufrInDenPapierkorb => 'Move to trash';

  @override
  String get aufrVerwerfen => 'Discard marks';

  @override
  String get aufrWeiter => 'Keep reviewing';

  @override
  String aufrGewonnen(String groesse) {
    return '$groesse gained once the trash is emptied.';
  }

  @override
  String get aufrNichtsGewonnen =>
      'No space gained: nothing went to the trash.';

  @override
  String aufrInPapierkorbGelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items',
      one: '1 item',
    );
    return '$_temp0 moved to the trash.';
  }

  @override
  String get werkzStapelTitel => 'Group burst shots';

  @override
  String get werkzStapelText =>
      'Finds similar photos taken close together in time – burst shots, typically – and, if you want, collapses them into one stack with a cover image.';

  @override
  String get werkzIntegritaetTitel => 'Library integrity check';

  @override
  String get werkzIntegritaetText =>
      'Compares the database against the files actually on disk: missing files, orphaned files and, if you like, checksum mismatches.';

  @override
  String get werkzAbschnittInterop => 'Interoperability';

  @override
  String get werkzXmpSchreibenTitel => 'Write XMP sidecars';

  @override
  String get werkzXmpLesenTitel => 'Read XMP sidecars';

  @override
  String get werkzXmpLesenText =>
      'Reads existing .xmp files – edited externally in Lightroom, darktable or digiKam, say – and shows where they differ from the database: rating, colour label, description, tags, location.';

  @override
  String sichtungHilfeleiste(int aktuell, int gesamt) {
    return '$aktuell / $gesamt   ·   0–5 rating   ·   ⇧ + digit: and next   ·   ⌫ reject   ·   ← → next';
  }

  @override
  String get sichtungWeiterNachBewertung =>
      'Next after rating: digits move to the next photo even without Shift';

  @override
  String get ansicht360 => '360° view';

  @override
  String personenZuordnenKnopf(int anzahl) {
    return 'Assign $anzahl';
  }

  @override
  String get aufgStatus => 'Status';

  @override
  String get aufgBereit => 'Ready';

  @override
  String get aufgLaeuft => 'Analysis is running in the background.';

  @override
  String get aufgServerWertetAus =>
      'This library is connected to the server – analysis runs there. The results arrive with the sync.';

  @override
  String get aufgJetztStarten => 'Start now';

  @override
  String get aufgWartend => 'Waiting';

  @override
  String get aufgWenigerGleichzeitig => 'One fewer';

  @override
  String get aufgMehrGleichzeitig => 'One more';

  @override
  String get aufgBetrifft => 'Affects';

  @override
  String aufgStufe(
    String stufe,
    int erledigt,
    int gesamt,
    int nummer,
    int stufenGesamt,
  ) {
    return '$stufe ($erledigt/$gesamt) – step $nummer of $stufenGesamt';
  }

  @override
  String aufgModellNoetig(String modell, String wo) {
    return 'This needs $modell first ($wo).';
  }

  @override
  String get aufgYunetModell => 'the YuNet model';

  @override
  String get aufgClipModell => 'the CLIP model';

  @override
  String get aufgBeschreibungsmodell => 'the image captioning model';

  @override
  String get aufgGeoDatensatz => 'the GeoNames dataset';

  @override
  String get aufgWoModelle => 'Settings → AI models';

  @override
  String get aufgWoStandortdaten => 'Settings → Location data';

  @override
  String get aufgGesichterText =>
      'Finds faces and assigns them, as long as the YuNet model is installed.';

  @override
  String get aufgVorschauText =>
      'Creates thumbnails and previews for photos and videos. For a video this produces a still frame from the first second – only then can it be analysed at all (description, tags, faces, text). A pass over the other tasks pays off afterwards.';

  @override
  String get aufgFehlende => 'Missing';

  @override
  String get aufgModusDarktable => 'darktable file names';

  @override
  String get aufgGesichtsschaerfeTitel => 'Face sharpness';

  @override
  String get aufgGesichtsschaerfeText =>
      'Measures how sharp each recognised face is – on the crop that is already stored, without decoding the photos again. When culling, the app then warns if even the sharpest face in a shot is soft.';

  @override
  String get werkzBerechneGesichtsschaerfe => 'Measure face sharpness';

  @override
  String get aufgOcrTitel => 'Recognise text (OCR)';

  @override
  String get aufgOcrText =>
      'Finds visible text in photos, entirely locally through Apple\'s Vision framework.';

  @override
  String get aufgBeschreibungenTitel => 'Image captions';

  @override
  String get aufgBeschreibungenText =>
      'Writes one short English AI caption per photo.';

  @override
  String get aufgEmbeddingsTitel => 'CLIP embeddings';

  @override
  String get aufgEmbeddingsText =>
      'The basis for AI image search and duplicate detection.';

  @override
  String get aufgTiereTitel => 'Find pets';

  @override
  String get aufgTiereText =>
      'Searches photos for dogs, cats and horses and crops them for the “Pets” tab under People. With image search (CLIP), only photos where it suspects an animal are searched.';

  @override
  String get aufgKiTagsTitel => 'AI tags';

  @override
  String get aufgKiTagsText =>
      'Automatically assigns photos fitting tags from the vocabulary, using CLIP.';

  @override
  String get aufgUnschaerfeTitel => 'Blur';

  @override
  String get aufgUnschaerfeText =>
      'What the \"Show blurry photos only\" search filter needs.';

  @override
  String get aufgOrteTitel => 'Read locations';

  @override
  String get aufgOrteText =>
      'Reads EXIF GPS data from photos after the fact. The number counts photographs without a place; how many carry one in the file only the run itself can tell.';

  @override
  String get aufgOrteAufloesenText =>
      'Works out the country, state or province and city behind a photo\'s GPS position.';

  @override
  String get aufgKameraTitel => 'Read camera data';

  @override
  String get aufgKameraText =>
      'Reads camera, lens, focal length, aperture, ISO and shutter speed from the metadata - from EXIF for photographs, from the container for videos. The number counts items without a camera, after the first run only those added since; those carrying no metadata at all stay in it.';

  @override
  String get aufgDateiartTitel => 'Check file kinds';

  @override
  String get aufgDateiartText =>
      'Some stills arrive under a video name. Treated as a video they drop out of every analysis, get no thumbnail and no location. This run looks at the bytes and corrects the kind. A pass over the other tasks pays off afterwards.';

  @override
  String get werkzPruefeDateiarten => 'Checking file kinds …';

  @override
  String get werkzAlleArtenStimmen => 'Every photo is filed correctly.';

  @override
  String get aufgLivePhotoTitel => 'Check Live Photo pairs';

  @override
  String get aufgLivePhotoText =>
      'Links HEIC/JPG stills with MOV videos of the same name and extracts the video embedded in Google and Samsung Motion Photos. Wrongly linked pairs – photo and video taken far apart in time – are separated again. The number counts photographs without a partner; most have none and never will. After the first run it only counts what has been added since.';

  @override
  String get aufgRendernText =>
      'Renders photos with saved develop adjustments again, unchanged.';

  @override
  String get aufgXmpText =>
      'Puts an .xmp file next to every photo for Lightroom, darktable or digiKam. If one from darktable or Lightroom is already there, only rating, colour label, description, tags and location go into it – their edits stay.';

  @override
  String get auswAufheben => 'Clear selection';

  @override
  String auswAnzahl(int anzahl) {
    return '$anzahl selected';
  }

  @override
  String get auswFavorisieren => 'Mark as favourite';

  @override
  String get auswZuAlbum => 'Add to album';

  @override
  String get auswTagHinzufuegen => 'Add a tag';

  @override
  String get auswBewertungSetzen => 'Set rating';

  @override
  String get auswFarbeSetzen => 'Set colour label';

  @override
  String get auswMetadaten => 'Edit metadata';

  @override
  String get auswEntwicklungUebertragen => 'Paste copied develop settings';

  @override
  String get auswExportieren => 'Export';

  @override
  String get allgLoeschen => 'Delete';

  @override
  String get allgHinzufuegen => 'Add';

  @override
  String get allgWaehlen => 'Choose';

  @override
  String auswBewertungTitel(int anzahl) {
    return 'Rating for $anzahl photo(s)';
  }

  @override
  String get auswKeineBewertung => 'No rating';

  @override
  String auswFarbeTitel(int anzahl) {
    return 'Colour label for $anzahl photo(s)';
  }

  @override
  String get auswKeineFarbe => 'No colour';

  @override
  String auswMetadatenTitel(int anzahl) {
    return 'Edit metadata for $anzahl photo(s)';
  }

  @override
  String get auswBeschreibungFeld => 'Description (overwrites existing ones)';

  @override
  String get auswDatumUnveraendert => 'Leave the date unchanged';

  @override
  String auswDatumGesetzt(String datum) {
    return 'Date: $datum';
  }

  @override
  String get auswOrtHinweis => 'Location (to leave it unchanged, do not tap)';

  @override
  String get auswOrtEntfernen => 'Remove location';

  @override
  String get auswKiUebernehmen =>
      'Where there is no description, use the AI description';

  @override
  String auswTagTitel(int anzahl) {
    return 'Add a tag to $anzahl photo(s)';
  }

  @override
  String get auswTagFeld => 'Tag';

  @override
  String auswExportTitel(int anzahl) {
    return 'Export $anzahl photo(s)';
  }

  @override
  String get auswVorgabeAnwenden => 'Apply preset';

  @override
  String auswVorgabeAnwendenTitel(int anzahl) {
    return 'Apply preset to $anzahl photo(s)';
  }

  @override
  String auswUebertragenTitel(int anzahl) {
    return 'Paste develop settings onto $anzahl photo(s)?';
  }

  @override
  String get auswUebertragenText =>
      'Everything that applies to the whole image is carried over: exposure, white balance, contrast, highlights, shadows, texture, clarity, dehaze, sharpness, noise reduction, vignette, grain, defringe, lens correction, colour table, tone curve and colour mixer. Each photo is re-rendered.\n\nMasks are not carried over. Each photo\'s previous state stays in its history.';

  @override
  String get auswUebertragen => 'Paste';

  @override
  String get auswUebertrageLaeuft => 'Pasting develop settings …';

  @override
  String auswUebertragenGescheitert(int anzahl, String namen) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Could not paste onto $anzahl photos',
      one: 'Could not paste onto one photo',
    );
    return '$_temp0 – the original or the colour table is missing on this computer, or rendering failed: $namen';
  }

  @override
  String get auswKeineGeeigneten =>
      'No suitable photos – locked photos and videos are left out.';

  @override
  String auswZielordner(int anzahl) {
    return 'Choose a destination folder for $anzahl photo(s)';
  }

  @override
  String auswExportiereLaeuft(int erledigt, int gesamt) {
    return 'Exporting … ($erledigt / $gesamt)';
  }

  @override
  String auswExportFertig(int erledigt, int gesamt, String ziel) {
    return 'Exported $erledigt of $gesamt photo(s) to $ziel';
  }

  @override
  String auswExportWirdAbgebrochen(int erledigt, int gesamt) {
    return 'Cancelling … ($erledigt / $gesamt)';
  }

  @override
  String auswExportAbgebrochen(int erledigt, int gesamt, String ziel) {
    return 'Export cancelled: $erledigt of $gesamt photo(s) are complete in $ziel';
  }

  @override
  String get exportOriginal => 'Original';

  @override
  String get exportGross => 'Large – 4096 px';

  @override
  String get exportWeb => 'Web – 2048 px';

  @override
  String get exportEmail => 'E-mail – 1024 px';

  @override
  String get exportUnveraendert => 'File unchanged, with an XMP file alongside';

  @override
  String get einstHdrAnzeigenTitel => 'Show HDR';

  @override
  String get einstHdrAnzeigenText =>
      'Photos with a gain map – the HDR shots of recent phones – appear as bright as in the Photos app in full screen on an HDR display, as long as they are not zoomed and no frames are shown on top. Applies to this Mac.';

  @override
  String get exportHdrTitel => 'Keep HDR';

  @override
  String get exportHdrText =>
      'Photos with a gain map stay bright in the JPEG. Does not apply to developed or restored photos, with a watermark, or with an output profile other than “Keep embedded colour space”.';

  @override
  String exportJpegKante(int kante) {
    return 'As JPEG, long edge at most $kante px';
  }

  @override
  String get allgUebernehmen => 'Apply';

  @override
  String get allgAlle => 'All';

  @override
  String get suchoptTagsWaehlen => 'Choose tags';

  @override
  String get suchoptTagsFiltern => 'Filter tags …';

  @override
  String get suchoptKeineTags => 'No tags found.';

  @override
  String get suchoptTitel => 'Search options';

  @override
  String get suchoptKeineTreffer =>
      'No photos found – this combination of filters returns 0 results.';

  @override
  String get suchoptAllesLeeren => 'Clear everything';

  @override
  String get suchoptSuchen => 'Search';

  @override
  String get suchoptPersonenFiltern => 'Filter people';

  @override
  String get suchoptKeinePersonenBenannt => 'No one has been named yet.';

  @override
  String get suchoptKeinePersonenGefunden => 'No people found.';

  @override
  String get suchoptTypTitel => 'Search by type';

  @override
  String get suchoptTypKontext => 'Context';

  @override
  String get suchoptTypDateiname => 'File name';

  @override
  String get suchoptTypBeschreibung => 'Description';

  @override
  String get suchoptTypOcr => 'Text in the photo (OCR)';

  @override
  String get suchoptTypCaption => 'AI caption (English)';

  @override
  String get suchoptNachKontext => 'Search by context';

  @override
  String get suchoptNachDateiname => 'Search by file name';

  @override
  String get suchoptNachBeschreibung => 'Search by description';

  @override
  String get suchoptNachOcr => 'Search text recognised in the photo';

  @override
  String get suchoptNachCaption => 'Search by AI caption (English)';

  @override
  String get suchoptHintKontext =>
      'e.g. \"sunrise on the beach\", \"dog in the snow\" …';

  @override
  String get suchoptHintDateiname => 'File name …';

  @override
  String get suchoptHintBeschreibung => 'Description …';

  @override
  String get suchoptHintOcr => 'Text in the photo …';

  @override
  String get suchoptHintCaption => 'e.g. \"dog\", \"sunset\" …';

  @override
  String get suchoptClipFehlt =>
      'AI image search is unavailable – the model is missing (see Settings → AI models).';

  @override
  String get suchoptCaptionFehlt =>
      'AI captions are unavailable – the model is missing (see Settings → AI models).';

  @override
  String get suchoptTagsTitel => 'Tags';

  @override
  String get suchoptTagsHint => 'Search for tags …';

  @override
  String get suchoptOhneTag => 'Without a tag';

  @override
  String get suchoptMindestbewertung => 'Minimum rating';

  @override
  String get suchoptFarbmarkierung => 'Colour label';

  @override
  String get suchoptDateiformat => 'File format';

  @override
  String get suchoptNurRaw => 'RAW only';

  @override
  String get farbeRot => 'Red';

  @override
  String get farbeGelb => 'Yellow';

  @override
  String get farbeGruen => 'Green';

  @override
  String get farbeBlau => 'Blue';

  @override
  String get farbeLila => 'Purple';

  @override
  String get suchoptAufnahmewerte => 'Capture settings';

  @override
  String get suchoptIsoVon => 'ISO from';

  @override
  String get suchoptIsoBis => 'ISO to';

  @override
  String get suchoptBlendeVon => 'Aperture from (f/…)';

  @override
  String get suchoptBlendeBis => 'Aperture to (f/…)';

  @override
  String get suchoptBrennweiteVon => 'Focal length from (mm)';

  @override
  String get suchoptBrennweiteBis => 'Focal length to (mm)';

  @override
  String get suchoptNurUnscharfe => 'Show blurry photos only';

  @override
  String get suchoptMarke => 'Make';

  @override
  String get suchoptModell => 'Model';

  @override
  String get suchoptObjektiv => 'Lens';

  @override
  String get suchoptOrtTitel => 'Location';

  @override
  String get suchoptLand => 'Country';

  @override
  String get suchoptBundesland => 'State/province';

  @override
  String get suchoptStadt => 'City';

  @override
  String get suchoptGeoFehlt =>
      'No locations resolved yet – download the GeoNames dataset (Settings → Location data) and resolve your photos (Tools → Jobs, “Resolve country/region/city”).';

  @override
  String get suchoptAnfangsdatum => 'Start date';

  @override
  String get suchoptEnddatum => 'End date';

  @override
  String get suchoptDatumEntfernen => 'Clear the date';

  @override
  String get suchoptDatumPlatzhalter => 'dd/mm/yyyy';

  @override
  String get suchoptMedientyp => 'Media type';

  @override
  String get suchoptBild => 'Image';

  @override
  String get suchoptVideo => 'Video';

  @override
  String get suchoptAnzeigeoptionen => 'Display options';

  @override
  String get suchoptInKeinemAlbum => 'In no album';

  @override
  String get suchoptFavoriten => 'Favourites';

  @override
  String get entwTitel => 'Develop';

  @override
  String get entwVerlaufSitzung => 'This session';

  @override
  String get entwVerlaufGespeichert => 'Saved';

  @override
  String get entwVerlaufAusgangsstand => 'State when opened';

  @override
  String get entwVerlaufOhneAenderung => 'No change';

  @override
  String get entwVerlaufJetzt => 'Current state';

  @override
  String get entwWerkzBelichtung => 'Exposure';

  @override
  String get entwWerkzWeissabgleich => 'White balance';

  @override
  String get entwWerkzTemperatur => 'Temperature';

  @override
  String get entwWerkzTint => 'Tint';

  @override
  String get entwWerkzKontrast => 'Contrast';

  @override
  String get entwWerkzLichter => 'Highlights';

  @override
  String get entwWerkzSchatten => 'Shadows';

  @override
  String get entwWerkzSchaerfe => 'Sharpness';

  @override
  String get entwWerkzRauschen => 'Noise reduction';

  @override
  String get entwWerkzKlarheit => 'Clarity';

  @override
  String get entwWerkzVignettierung => 'Vignette';

  @override
  String get entwWerkzDunst => 'Dehaze';

  @override
  String get entwWerkzStruktur => 'Texture';

  @override
  String get entwWerkzKoernung => 'Grain';

  @override
  String get entwWerkzFarbsaum => 'Defringe';

  @override
  String get entwWerkzKurve => 'Tone curve';

  @override
  String get entwWerkzFarbmischer => 'Colour mixer';

  @override
  String get entwWerkzFarbtabelle => 'Colour table';

  @override
  String get entwWerkzObjektiv => 'Lens correction';

  @override
  String get entwKeinVerlauf =>
      'No history yet – an entry appears once you save again after a first adjustment.';

  @override
  String get entwKopiert =>
      'Settings copied. You can now paste them onto other photos, even without saving this one.';

  @override
  String get entwEingesetzt => 'Copied settings applied – not saved yet.';

  @override
  String get entwSpeichernFehlgeschlagen =>
      'Saving failed: the image could not be rendered.';

  @override
  String get entwSpeichernServerFehlt =>
      'Saving failed: the server is unreachable – the developed image has to go there.';

  @override
  String get entwRestaurierungLaeuft => 'AI restoration';

  @override
  String get entwRestaurierungEingereiht =>
      'Added to the AI restoration queue.';

  @override
  String entwRestaurierungFehler(String fehler) {
    return 'Could not be added to the queue: $fehler';
  }

  @override
  String entwKiAuswahlLadefehler(String fehler) {
    return 'AI selection could not be loaded: $fehler';
  }

  @override
  String get entwVorschauNichtDekodiert =>
      'The preview image could not be decoded for masking.';

  @override
  String entwKiAuswahlFehler(String fehler) {
    return 'AI selection failed: $fehler';
  }

  @override
  String entwMaskeNummer(int nummer) {
    return 'Mask $nummer';
  }

  @override
  String get entwAufloesungUnbekannt =>
      'Image resolution unknown – the mask cannot be saved.';

  @override
  String get entwRestaurierungEntfernen => 'Remove AI restoration';

  @override
  String get entwRestaurierungModellFehlt =>
      'Needs the restoration model (Settings → AI models)';

  @override
  String get entwRestaurierungAnwenden =>
      'Apply AI restoration (runs in the background, takes several minutes)';

  @override
  String get entwMaskeHinzufuegen => 'Add a mask';

  @override
  String get entwVerlauf => 'History';

  @override
  String get entwEinstellungenKopieren =>
      'Copy settings (to paste onto other photos)';

  @override
  String get entwEinstellungenEinsetzen =>
      'Put the copied settings into the sliders';

  @override
  String get entwOriginal => 'Original';

  @override
  String get entwVergleichen => 'Press and hold to compare';

  @override
  String get entwVorher => 'Before';

  @override
  String get entwNachher => 'After';

  @override
  String get entwTrennstrich =>
      'Before and after side by side (drag the divider)';

  @override
  String get entwTrennstrichWartet =>
      'The unedited image is still being rendered – one moment.';

  @override
  String get entwMaskeErstellen => 'Create a mask';

  @override
  String get entwFormKi => 'AI';

  @override
  String get entwFormKiFehlt =>
      'Needs the segmentation model (Settings → AI models)';

  @override
  String get entwFormPinsel => 'Brush';

  @override
  String get entwFormEllipse => 'Ellipse';

  @override
  String get entwFormVerlauf => 'Gradient';

  @override
  String get allgFertig => 'Done';

  @override
  String get entwKiHinweis =>
      'Tap the area you want to adjust. Several taps refine the selection.';

  @override
  String get entwPunktHinzufuegen => 'Add';

  @override
  String get entwPunktEntfernen => 'Remove';

  @override
  String get entwLetztenPunktEntfernen => 'Remove the last point';

  @override
  String get entwPinselHinweis => 'Drag across the area you want to adjust.';

  @override
  String get entwNeuZeichnen => 'Draw again';

  @override
  String get entwEllipseHinweis =>
      'Drag across the area to pull open the ellipse.';

  @override
  String get entwVerlaufHinweis =>
      'Drag from one edge to the other to set the gradient.';

  @override
  String get entwAnpassungFuer => 'Adjusting';

  @override
  String get entwGanzesBild => 'The whole image';

  @override
  String get entwFormBearbeiten => 'Edit the shape';

  @override
  String get entwAutoWeissabgleich => 'Automatic white balance';

  @override
  String get entwObjektivkorrektur => 'Lens correction';

  @override
  String get entwObjektivkorrekturHinweis =>
      'Only takes effect on RAW photos whose camera and lens are supported.';

  @override
  String get entwMaskenHinweis =>
      'These adjustments apply only inside the selected mask.';

  @override
  String get entwBelichtung => 'Exposure';

  @override
  String get entwTemperatur => 'Temperature (K)';

  @override
  String get entwTint => 'Tint';

  @override
  String get entwKontrast => 'Contrast';

  @override
  String get entwBeschneidungWarnung =>
      'Show clipping (red = blown, blue = crushed)';

  @override
  String get entwBeschneidungMitMasken =>
      'Clipping cannot be shown while masks are on the photo – the marks come from the shader preview, and it cannot draw masks.';

  @override
  String get entwVorgabeSichern => 'Save as preset';

  @override
  String get entwVorgabeAnwenden => 'Apply preset';

  @override
  String get entwVorgabeWaehlen => 'Choose a preset';

  @override
  String get entwVorgabeName => 'Preset name';

  @override
  String get entwKeineVorgaben => 'There is no develop preset yet.';

  @override
  String entwVorgabeGesichert(String name) {
    return 'Preset “$name” saved';
  }

  @override
  String entwVorgabeNameVergeben(String name) {
    return 'A preset named “$name” already exists.';
  }

  @override
  String get entwAutomatisch => 'Auto exposure and contrast';

  @override
  String get entwAutomatikOhneHistogramm => 'No histogram yet – one moment.';

  @override
  String get entwTiefenmaske => 'Mask from depth map';

  @override
  String get entwTiefenmaskeName => 'Depth';

  @override
  String get entwTiefenKeine =>
      'This photo carries no depth map. Only portrait shots from newer iPhones do.';

  @override
  String get entwTiefenNichtLesbar => 'The depth map could not be evaluated.';

  @override
  String get entwTiefenNurMacos =>
      'This photo may carry a depth map, but the installed image tool cannot read its auxiliary image. Update the bundled libheif toolchain.';

  @override
  String get entwAutomasken => 'Automatic';

  @override
  String get entwAutoMotiv => 'Subject';

  @override
  String get entwAutoHimmel => 'Sky';

  @override
  String get entwAutoHintergrund => 'Background';

  @override
  String get entwAutoPersonen => 'People';

  @override
  String get entwAutoColorKey => 'Colour key';

  @override
  String get entwAutoColorKeyHinweis =>
      'Background grey, the subject keeps its colour';

  @override
  String get entwAutoHinweis =>
      'Found in the photo – also when the development is transferred to other photos.';

  @override
  String get entwAutoKeinePersonen =>
      'No face has been detected on this photo. The mask finds people by their faces.';

  @override
  String entwAutoNichtGefunden(String art) {
    return '$art: nothing found on this photo.';
  }

  @override
  String entwAutoFehler(String fehler) {
    return 'The automatic mask could not be calculated: $fehler';
  }

  @override
  String get entwLichter => 'Highlights';

  @override
  String get entwSchatten => 'Shadows';

  @override
  String get entwSchaerfe => 'Sharpness';

  @override
  String get entwRauschunterdrueckung => 'Noise reduction';

  @override
  String get entwStrichbreite => 'Stroke width';

  @override
  String get entwRotation => 'Rotation (°)';

  @override
  String get entwWeichzeichnung => 'Feather';

  @override
  String get entwGesperrt =>
      'Develop is not available for photos in the locked folder.';

  @override
  String get entwVorschauFehlt =>
      'The preview could not be created – is native image conversion unavailable?';

  @override
  String get entwModellLaedt => 'Loading the model for AI selection …';

  @override
  String get entwBildWirdVorbereitet => 'Preparing the image for masking …';

  @override
  String get allgOder => '— or —';

  @override
  String get albumBestehendes => 'Existing album';

  @override
  String get albumNeuAnlegen => 'Create a new album';

  @override
  String get personZuordnenTitel => 'Assign a person';

  @override
  String personAktuell(String name) {
    return 'Currently: $name';
  }

  @override
  String get personZuordnenAktion => 'Assign';

  @override
  String get bestaetigEndgueltigLoeschen => 'Delete permanently';

  @override
  String get bestaetigTippeVor => 'Type ';

  @override
  String get bestaetigTippeNach => ' to confirm:';

  @override
  String fortschrittFehlgeschlagen(String fehler) {
    return 'Failed: $fehler';
  }

  @override
  String sterneStern(int nummer) {
    return 'Star $nummer of 5';
  }

  @override
  String sterneSternVoll(int nummer) {
    return 'Star $nummer of 5, filled';
  }

  @override
  String sterneSetzen(int nummer) {
    return 'Set a rating of $nummer out of 5 stars';
  }

  @override
  String sterneBewertungAnzeige(int nummer) {
    return 'Rated $nummer out of 5 stars';
  }

  @override
  String get scrubberTooltip => 'Jump to a date';

  @override
  String get farbeViolett => 'Violet';

  @override
  String farbeAusgewaehlt(String farbe) {
    return '$farbe, selected';
  }

  @override
  String farbeSetzen(String farbe) {
    return 'Set the $farbe colour label';
  }

  @override
  String get histogrammTitel => 'Histogram';

  @override
  String get histogrammKeineVorschau => 'No preview yet';

  @override
  String get histogrammHelligkeit => 'Luminance';

  @override
  String get livePhotoHalten => 'Press and hold to play';

  @override
  String get metaBelichtungBeispiel => 'e.g. 1/125 or 0.5';

  @override
  String get karteTippenFuerOrt => 'Tap to set a location';

  @override
  String get rasterFotoNichtGefunden => 'That photo is not in the timeline.';

  @override
  String get kameraImportTitel => 'Import from a camera or SD card';

  @override
  String get kameraKeinDatentraeger =>
      'No volume with photos or videos found. Plug in a camera or SD card over USB – the list updates by itself as soon as one is recognised.';

  @override
  String get kameraWechselmedienRecht =>
      'Card inserted but not listed? Photo Vault then needs access to removable volumes: System Settings → Privacy & Security → Files and Folders.';

  @override
  String get mischerTitel => 'Colour mixer';

  @override
  String get mischerColorKey => 'Colour key';

  @override
  String mischerColorKeyHinweis(String band) {
    return 'Everything grey except $band';
  }

  @override
  String get mischerFarbton => 'Hue';

  @override
  String get mischerSaettigung => 'Saturation';

  @override
  String get mischerHelligkeit => 'Luminance';

  @override
  String get mischerHinweis =>
      'Only affects coloured areas – greys are left untouched.';

  @override
  String get farbeDynamik => 'Vibrance';

  @override
  String get toenungTitel => 'Toning';

  @override
  String get toenungSchatten => 'Shadows';

  @override
  String get toenungMitten => 'Midtones';

  @override
  String get toenungLichter => 'Highlights';

  @override
  String get toenungStaerke => 'Strength';

  @override
  String get entwFormHelligkeit => 'Brightness';

  @override
  String get entwHelligkeitHinweis =>
      'Selects everything in the chosen brightness range. Red shows the selection.';

  @override
  String get entwHelligkeitVon => 'From';

  @override
  String get entwHelligkeitBis => 'To';

  @override
  String get entwGraupunkt => 'Pick gray point';

  @override
  String get entwGraupunktAktiv =>
      'Click something that should be gray or white';

  @override
  String get entwGraupunktUngeeignet =>
      'This spot is too dark or blown out. Pick another one.';

  @override
  String get bandRot => 'Red';

  @override
  String get bandOrange => 'Orange';

  @override
  String get bandGelb => 'Yellow';

  @override
  String get bandGruen => 'Green';

  @override
  String get bandAqua => 'Aqua';

  @override
  String get bandBlau => 'Blue';

  @override
  String get bandViolett => 'Violet';

  @override
  String get bandMagenta => 'Magenta';

  @override
  String get kurveTitel => 'Tone curve';

  @override
  String get kurveHinweis =>
      'Drag to place or move a point; press and hold to remove one.';

  @override
  String get pinFeld => 'PIN';

  @override
  String get pinFestlegenTitel => 'Set a PIN';

  @override
  String get pinNeuFeld => 'New PIN (8-10 digits)';

  @override
  String get pinWiederholen => 'Repeat the PIN';

  @override
  String get pinWarnung =>
      'Important: photos in the locked folder are genuinely encrypted (AES-256). Without this PIN there is NO way to get them back – not even by resetting the app.';

  @override
  String get pinZiffernFehler => 'The PIN has to be 8 to 10 digits.';

  @override
  String get pinUngleich => 'The PINs do not match.';

  @override
  String get allgFestlegen => 'Set';

  @override
  String get pinEingebenTitel => 'Enter your PIN';

  @override
  String get pinFalsch => 'Wrong PIN.';

  @override
  String get passphraseFeld => 'Passphrase';

  @override
  String get passphraseFestlegenTitel => 'Set a backup passphrase';

  @override
  String get passphraseNeuFeld => 'New passphrase (at least 8 characters)';

  @override
  String get passphraseWiederholen => 'Repeat the passphrase';

  @override
  String get passphraseWarnung =>
      'Important: backups are genuinely encrypted (AES-256). Without this passphrase there is NO way to restore them – not even on another machine. Best write it down somewhere safe as well.';

  @override
  String get passphraseUngleich => 'The passphrases do not match.';

  @override
  String get passphraseFalsch => 'Wrong passphrase.';

  @override
  String get allgFoto => 'Photo';

  @override
  String get allgVideo => 'Video';

  @override
  String get kachelFavorisiert => 'favourite';

  @override
  String kachelBeschreibung(String typ, String name, String datum) {
    return '$typ $name, $datum';
  }

  @override
  String albumFotosLoeschenTitel(int anzahl) {
    return 'Delete $anzahl photo(s)?';
  }

  @override
  String get albumFotosLoeschenText =>
      'These photos are removed from the album and moved to the trash.';

  @override
  String albumZielordner(String album) {
    return 'Choose a destination folder for \"$album\"';
  }

  @override
  String get albumExportieren => 'Export the album';

  @override
  String get albumLeer => 'This album has no photos in it yet.';

  @override
  String albumRitualTaeglich(String uhrzeit) {
    return 'Photo ritual: every day at $uhrzeit';
  }

  @override
  String albumRitualWoche(String tage, String uhrzeit) {
    return 'Photo ritual: $tage at $uhrzeit';
  }

  @override
  String albumRitualMonat(int tag, String uhrzeit) {
    return 'Photo ritual: every month on day $tag at $uhrzeit';
  }

  @override
  String albumRitualJahr(String datum, String uhrzeit) {
    return 'Photo ritual: every year on $datum at $uhrzeit';
  }

  @override
  String get albumFotosHinzufuegen => 'Add photos';

  @override
  String get albumTitelbildSetzen => 'Use as cover';

  @override
  String get albumTitelbildGesetzt => 'Cover set';

  @override
  String get albumBeschreibung => 'Description';

  @override
  String get albumBeschreibungBearbeiten => 'Edit description';

  @override
  String get albumBeschreibungGeaendert => 'Description changed';

  @override
  String get albumEigeneReihenfolge => 'Custom order';

  @override
  String get albumReihenfolgeZiehen => 'You can now drag photos into place.';

  @override
  String get albumReihenfolgeGeaendert => 'Order changed';

  @override
  String albumFotosWaehlenTitel(String album) {
    return 'Photos for “$album”';
  }

  @override
  String get regelLoeschenTitel => 'Delete the rule?';

  @override
  String regelLoeschenText(String name) {
    return 'Really delete the rule \"$name\"? Actions it has already applied are kept.';
  }

  @override
  String get regelOrtUnvollstaendig => 'Location: not fully configured';

  @override
  String get regelDatumUnvollstaendig => 'Date range: not fully configured';

  @override
  String get regelTitel => 'Automation rules';

  @override
  String get regelNeu => 'New rule';

  @override
  String get regelLeer =>
      'No automation rules yet.\n\nCreate a rule to put photos into an album or tag automatically, or mark them as favourites, based on location, AI tag or capture date – like camera presets, but for other conditions.';

  @override
  String get allgBearbeiten => 'Edit';

  @override
  String get regelNameNoetig => 'The rule needs a name.';

  @override
  String get regelKoordinatenUngueltig =>
      'Latitude and longitude have to be valid numbers.';

  @override
  String get regelBreitengradBereich =>
      'Latitude has to be between -90 and 90.';

  @override
  String get regelLaengengradBereich =>
      'Longitude has to be between -180 and 180.';

  @override
  String get regelTagWaehlen => 'Please choose an AI tag term.';

  @override
  String get regelDatumWaehlen => 'Please choose a start and an end date.';

  @override
  String get regelDatumReihenfolge =>
      'The start date has to come before the end date.';

  @override
  String get regelBreitengrad => 'Latitude';

  @override
  String get regelLaengengrad => 'Longitude';

  @override
  String get regelKeinVokabular =>
      'There is no AI tag vocabulary (Settings → AI tagging vocabulary).';

  @override
  String get regelTagBegriff => 'AI tag term';

  @override
  String get regelNameFeld => 'Name (e.g. \"Holiday in Italy\")';

  @override
  String get regelBedingung => 'Condition';

  @override
  String get presetZielalbum => 'Destination album (optional)';

  @override
  String get presetKeinAlbum => 'No album';

  @override
  String get presetNeuesAlbum => 'or: create a new album';

  @override
  String get presetFavorisieren => 'Mark as favourite automatically';

  @override
  String get presetTagsWaehlenPlatzhalter => 'Choose tags …';

  @override
  String get presetKeineTags => 'There are no tags.';

  @override
  String get presetLoeschenTitel => 'Delete the preset?';

  @override
  String presetLoeschenText(String kamera) {
    return 'Really delete the camera preset for \"$kamera\"? Photos already imported stay as they are.';
  }

  @override
  String get presetTitel => 'Camera presets';

  @override
  String get presetNeu => 'New preset';

  @override
  String get presetLeer =>
      'No camera presets yet.\n\nCreate a preset for a particular camera to put its future imports into an album or tag automatically – even before the first photo from that camera has arrived.';

  @override
  String get presetHerstellerModellNoetig =>
      'Both make and model are required.';

  @override
  String get presetBekannteKamera => 'Use a known camera (optional)';

  @override
  String get presetHersteller => 'Make (e.g. Canon, Apple)';

  @override
  String get presetModell => 'Model (e.g. EOS R5, iPhone 15 Pro)';

  @override
  String get allgClipNoetigKurz =>
      'Needs the CLIP model (Settings → AI models).';

  @override
  String get duplNichtsLoeschbar =>
      'Nothing can be deleted automatically: every group has more than one photo marked as a favourite or rated – please go through those by hand.';

  @override
  String get duplNichtsZuLoeschen => 'Nothing to delete.';

  @override
  String get duplPapierkorbTitel => 'Move the copies to the trash?';

  @override
  String duplPapierkorbAnzahl(int fotos, int gruppen) {
    return '$fotos photo(s) from $gruppen group(s) will be moved to the trash.';
  }

  @override
  String get duplBehaltenRegel =>
      'Kept in each group: the favourite, otherwise the highest rating, otherwise the full-resolution version (not a downsized copy, RAW before other formats), otherwise the sharpest, otherwise the one with the most pixels.';

  @override
  String duplUebersprungen(int anzahl) {
    return '$anzahl group(s) are left untouched, because more than one photo there is a favourite or rated.';
  }

  @override
  String get duplRueckgaengig => 'Undo: they can be restored from the trash.';

  @override
  String get duplInPapierkorb => 'Move to trash';

  @override
  String duplVerschoben(int anzahl) {
    return '$anzahl photo(s) moved to the trash.';
  }

  @override
  String get duplTitel => 'Duplicates & similar photos';

  @override
  String get duplZweiteBibliothek => 'Second library';

  @override
  String get duplAehnlichkeit => 'Similarity:';

  @override
  String get duplSchwelleHinweis =>
      'Higher values mean only very similar photos are recognised as a group. Lower values find more, but less certain, matches.';

  @override
  String get duplKeineGruppen => 'No groups of similar photos found.';

  @override
  String duplZusammengefuehrt(int anzahl) {
    return 'Merged $anzahl photo(s) and moved them to trash.';
  }

  @override
  String get clusterTitel => 'Review suggestions';

  @override
  String get clusterFertig => 'All suggestions have been reviewed.';

  @override
  String clusterAehnlichZu(String name) {
    return 'Similar to: $name';
  }

  @override
  String get clusterUeberspringen => 'Skip';

  @override
  String get gesichtUmbenennen => 'Rename or change the person';

  @override
  String get gesichtNeuBenennen => 'Name a new face';

  @override
  String get gesichtGesperrt =>
      'Editing faces is not available for photos in the locked folder.';

  @override
  String get gesichtManuellHinzufuegen => 'Add a face by hand';

  @override
  String get gesichtHinzufuegenBeenden => 'Stop adding';

  @override
  String get gesichtRechteckHinweis =>
      'Drag a rectangle over a face to mark it by hand.';

  @override
  String get bearbBildNichtLesbar => 'The image could not be read.';

  @override
  String bearbBildNichtLesbarFehler(String fehler) {
    return 'The image could not be read: $fehler';
  }

  @override
  String get bearbSpeichernTitel => 'Save your changes?';

  @override
  String get bearbSpeichernText =>
      'The photo then shows the edited version. The previous original is kept as a variant in the same stack.';

  @override
  String get bearbNichtFinalisiert => 'The image could not be finalised.';

  @override
  String get bearbZuschneidenAnwenden => 'Apply the crop';

  @override
  String get bearbTitel => 'Edit';

  @override
  String get importWasTitel => 'What would you like to import?';

  @override
  String get importWasText =>
      'Pick individual photos and videos, import a whole folder including its subfolders, or import straight from a connected camera or SD card.';

  @override
  String get importEinzelneDateien => 'Choose individual files';

  @override
  String get importGanzerOrdner => 'Choose a whole folder';

  @override
  String get importVonKamera => 'From a camera or SD card';

  @override
  String get importOrdnerWaehlen => 'Choose a folder to import';

  @override
  String get importNichtsImOrdner =>
      'No supported photos or videos found in that folder.';

  @override
  String get importNichtsAufDatentraeger =>
      'No supported photos or videos found on that volume.';

  @override
  String get importAbgeschlossen => 'Import finished';

  @override
  String importBilanzNeu(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl added',
      one: '1 added',
    );
    return '$_temp0';
  }

  @override
  String importBilanzDuplikate(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl were already in the library and were skipped',
      one: '1 was already in the library and was skipped',
    );
    return '$_temp0';
  }

  @override
  String importBilanzFehler(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl did not come in',
      one: '1 did not come in',
    );
    return '$_temp0';
  }

  @override
  String get importFehlerWarum => 'Why?';

  @override
  String get importFehlerUnbekannt => 'Reason unknown';

  @override
  String get importFehlerKeineVerbindung => 'Server not reachable';

  @override
  String importFehlerServer(int status, String text) {
    return 'Server replied $status: $text';
  }

  @override
  String get importFehlerQuelleGeaendert =>
      'The file changed after it was checked';

  @override
  String importErneutVersuchen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Try $anzahl files again',
      one: 'Try 1 file again',
    );
    return '$_temp0';
  }

  @override
  String get importLaeuft => 'Importing photos & videos …';

  @override
  String get importJetztSichten => 'Cull them now';

  @override
  String get importImHintergrund => 'Continue in background';

  @override
  String get importAbgebrochen => 'Import cancelled';

  @override
  String get importAnzeigen => 'Show';

  @override
  String integPruefungFehlgeschlagen(String fehler) {
    return 'The check failed: $fehler';
  }

  @override
  String get integOriginalFehlt =>
      'The original is missing from disk – the whole photo or video is removed from the library.';

  @override
  String get integMaskeFehlt =>
      'The mask file is missing – the mask entry is removed.';

  @override
  String get integCropFehlt =>
      'The face crop is missing – only the preview is removed; the person it belongs to is kept.';

  @override
  String get integPfadEntfernt =>
      'The file path is removed from the database – the file can be recreated under Tools → Jobs (“Generate thumbnails”).';

  @override
  String get integDateiLoeschenTitel => 'Delete the file?';

  @override
  String integDateiLoeschenText(String pfad) {
    return '$pfad will be deleted from disk for good.';
  }

  @override
  String get integErneutPruefen => 'Check again';

  @override
  String get integPruefsummen => 'Check checksums';

  @override
  String get integPruefsummenHinweis =>
      'Reads every original file in full and compares it against the checksum stored at import – noticeably slower on a large library than checking only for missing and orphaned files.';

  @override
  String integKeineProbleme(int anzahl) {
    return 'No problems found ($anzahl files checked).';
  }

  @override
  String get integAusDbEntfernen => 'Remove from the database';

  @override
  String get integVerbundenHinweis =>
      'This library is connected to a server. Originals and previews are kept there; whatever is missing here is fetched when needed. Only the files stored here are checked.';

  @override
  String get integDateiLoeschen => 'Delete the file';

  @override
  String integAbweichungen(int anzahl) {
    return 'Checksum mismatches ($anzahl)';
  }

  @override
  String get integInhaltGeaendert => 'The contents have changed since import';

  @override
  String get integAnsehen => 'View';

  @override
  String get integVorschauTitel => 'Preview';

  @override
  String get integKeineVorschau => 'No preview can be shown for this file.';

  @override
  String get integVorschauVerschluesselt =>
      'The photo is locked – its preview was decrypted only for viewing.';

  @override
  String get integFotoOeffnen => 'Open the photo';

  @override
  String integHeaderProbleme(int anzahl) {
    return 'Encrypted files with an invalid header ($anzahl)';
  }

  @override
  String get integBeschaedigt =>
      'The file may be damaged – not a valid encrypted file';

  @override
  String get gesperrtLeer =>
      'No locked photos. In a photo\'s full-screen view, the lock icon in the top right moves it here and encrypts it on the way.';

  @override
  String get gesperrtEntfernen => 'Take out of the locked folder (decrypt)';

  @override
  String get gesperrtEndgueltigTitel => 'Delete permanently?';

  @override
  String get gesperrtEndgueltigText =>
      'The file will be deleted for good – there is no recovery afterwards, not even with the right PIN.';

  @override
  String get gesperrtPapierkorbLeer =>
      'The locked trash is empty.\n\nPhotos deleted from the locked folder land here rather than in the normal, unprotected trash.';

  @override
  String get gesperrtWiederherstellen => 'Restore (stays locked)';

  @override
  String get personKeineGesichter => 'There are no faces for this person.';

  @override
  String get personProfilbildWaehlen => 'Choose a profile picture';

  @override
  String get personProfilbildAendern => 'Change the profile picture';

  @override
  String get personKeineFotos => 'No photos for this person yet.';

  @override
  String get personDoppelklickHinweis =>
      'Double-clicking a photo opens it for review with every face that was found.';

  @override
  String get personGelerntesVerworfen =>
      'What was learned has been discarded – the general threshold applies again.';

  @override
  String personSchwelleAngepasst(String schwelle, String allgemein) {
    return 'adjusted to $schwelle instead of $allgemein';
  }

  @override
  String personSchwelleWiderspruch(String allgemein) {
    return 'still $allgemein – the decisions contradict each other; a rejected face was more similar than a confirmed one';
  }

  @override
  String personSchwelleWirdAngepasst(int anzahl) {
    return 'adjusted from $anzahl decisions onwards';
  }

  @override
  String get personVerwerfen => 'Discard';

  @override
  String get restaurWartet => 'Waiting in the queue';

  @override
  String restaurProzentLaeuft(int prozent) {
    return 'AI restoration running – $prozent%';
  }

  @override
  String restaurProzentMitRest(int prozent, String rest) {
    return 'AI restoration running – $prozent%, about $rest left';
  }

  @override
  String restaurProzentMitWarteschlange(int prozent, int wartend) {
    return 'AI restoration running – $prozent%, $wartend queued';
  }

  @override
  String restaurZeileLaeuft(int prozent) {
    return 'Running – $prozent%';
  }

  @override
  String restaurZeileMitRest(int prozent, String rest) {
    return 'Running – $prozent%, about $rest left';
  }

  @override
  String restaurDauerMinuten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl minutes',
      one: 'one minute',
    );
    return '$_temp0';
  }

  @override
  String restaurDauerSekunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl seconds',
      one: 'one second',
    );
    return '$_temp0';
  }

  @override
  String get restaurWasPassiert =>
      'Real-ESRGAN scales the photo to four times its edge length and smooths noise and compression artefacts along the way. The original is untouched; the result sits beside it and can be removed at any time.';

  @override
  String get restaurTitel => 'AI restoration – queue';

  @override
  String get restaurLeer =>
      'There are no restoration jobs.\nYou can start an AI restoration from a photo\'s develop screen.';

  @override
  String get restaurAusListe => 'Remove from the list';

  @override
  String restaurFehlgeschlagen(String grund) {
    return 'Failed: $grund';
  }

  @override
  String get restaurFehlgeschlagenKurz => 'Failed';

  @override
  String get zweitOrdnerWaehlen =>
      'Choose the folder of the second PhotoVault library';

  @override
  String get zweitTitel => 'Compare against a second library';

  @override
  String get allgErneutVersuchen => 'Try again';

  @override
  String get zweitErklaerung =>
      'Compares your own library against a second, independent PhotoVault library – on an external drive or an old machine, say – by AI image similarity, and finds photos that are already there before you import them again.\n\nLocked photos in the second library are never included, and its PIN is never needed.';

  @override
  String get zweitOrdnerKnopf => 'Choose the second library\'s folder';

  @override
  String get zweitSchwelleHinweis =>
      'Higher values mean only very similar photos count as a match.';

  @override
  String get zweitKeineTreffer =>
      'No similar photos found in the second library.';

  @override
  String zweitTreffer(int anzahl) {
    return '$anzahl possible match(es)';
  }

  @override
  String get zweitAndererOrdner => 'A different folder';

  @override
  String zweitAehnlichProzent(String prozent) {
    return '$prozent % similar';
  }

  @override
  String get zweitBibliothek => 'second library';

  @override
  String get aehnlTitel => 'Similar photos';

  @override
  String get aehnlClipFehlt =>
      'AI image search is unavailable – the CLIP model is missing (see Settings → AI models).';

  @override
  String get aehnlKeineTreffer =>
      'There is no AI embedding for this photo yet (the run is under Tools → Jobs (“CLIP embeddings”)), or there are no similar photos in the library.';

  @override
  String get stapelErklaerung =>
      'Photos that look alike AND were taken within a few seconds of each other are suggested here as a series. \"Apply\" collapses a group into one stack – only the cover image stays visible in the overview, and nothing is deleted.';

  @override
  String stapelAlleUebernehmen(int anzahl) {
    return 'Accept all $anzahl';
  }

  @override
  String get stapelAlleFrageTitel => 'Accept all series?';

  @override
  String stapelAlleFrage(int anzahl) {
    return '$anzahl groups will be combined into stacks. The sharpest photo becomes the cover. Nothing is lost – “Ungroup series” in the info sheet undoes any grouping.';
  }

  @override
  String werkzStapelGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl series are waiting',
      one: '1 series is waiting',
      zero: 'No series found',
    );
    return '$_temp0';
  }

  @override
  String get serienvergleichTitel => 'Compare series';

  @override
  String get serienvergleichErklaerung =>
      'The same faces side by side. On a whole photo you cannot see who blinked – on the crops you can, at once. The frame marks the shot with the sharpest face; that is a suggestion, not a decision.';

  @override
  String get serienvergleichOhneGesichter =>
      'No face was detected in these shots – only the images themselves are compared.';

  @override
  String get serienvergleichSchaerfstes => 'Sharpest face of the series';

  @override
  String serienvergleichSchaerfe(int wert) {
    return 'Sharpness $wert';
  }

  @override
  String serienvergleichAugen(int prozent) {
    return 'Eyes open: $prozent %';
  }

  @override
  String get serienvergleichOhneWert => 'Sharpness not measured yet';

  @override
  String get serienvergleichOeffnen => 'Compare faces';

  @override
  String get serienvergleichZuKurz => 'Comparing needs at least two shots.';

  @override
  String get variantenvergleichTitel => 'Compare versions';

  @override
  String get variantenvergleichErklaerung =>
      'Versions of the same photo side by side. The primary version is visible in overviews; every version remains a separate file.';

  @override
  String get variantenvergleichOeffnen => 'Compare versions';

  @override
  String get variantenvergleichHaupt => 'Primary version';

  @override
  String get variantenvergleichAlsHaupt => 'Use as primary version';

  @override
  String get stapelKeine => 'No burst series found.';

  @override
  String get allgVerwerfen => 'Discard';

  @override
  String get statTitel => 'Statistics';

  @override
  String get allgAktualisieren => 'Refresh';

  @override
  String get statLeer => 'No photos or videos in the library yet.';

  @override
  String get statProJahr => 'Photos & videos per year';

  @override
  String get statSaisonalitaet => 'Seasonality – shots per month';

  @override
  String get statKameras => 'Most-used cameras';

  @override
  String get statInsgesamt => 'Items in total';

  @override
  String get statFotos => 'Photos';

  @override
  String get statVideos => 'Videos';

  @override
  String get statSpeicherplatz => 'Disk space';

  @override
  String get statImPapierkorb => 'In the trash';

  @override
  String statDiagrammJahr(String werte) {
    return 'Bar chart, photos and videos per year: $werte';
  }

  @override
  String statDiagrammMonat(String werte) {
    return 'Bar chart, seasonality per month: $werte';
  }

  @override
  String get papierkorbTitel => 'Trash';

  @override
  String get papierkorbEndgueltigTitel => 'Delete permanently?';

  @override
  String papierkorbEndgueltigText(int anzahl) {
    return 'Delete $anzahl file(s) for good.';
  }

  @override
  String papierkorbAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return '$_temp0';
  }

  @override
  String papierkorbUmfang(int anzahl, String platz) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return '$_temp0 · $platz';
  }

  @override
  String get papierkorbLeer => 'The trash is empty.';

  @override
  String get papierkorbLeeren => 'Empty trash';

  @override
  String papierkorbLeerenText(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return 'Delete $_temp0 for good? When connected, this applies on all devices.';
  }

  @override
  String get papierkorbServerZuAlt =>
      'The server cannot delete permanently yet. Please update the server first.';

  @override
  String papierkorbLoeschenFehler(String fehler) {
    return 'Permanent deletion failed: $fehler';
  }

  @override
  String get videoNichtGeoeffnet => 'The video could not be opened.';

  @override
  String get videoZuschneidenFehler => 'The video could not be edited.';

  @override
  String get videoZuschneiden => 'Edit video';

  @override
  String get xmpAlleUebernehmen => 'Apply all';

  @override
  String get xmpErneutEinlesen => 'Read again';

  @override
  String xmpKeineAbweichungen(int anzahl) {
    return '$anzahl sidecar(s) checked – no differences from the database found.';
  }

  @override
  String get restaurWirdGestartet => 'Starting …';

  @override
  String get restaurAbgebrochen => 'Cancelled';

  @override
  String get restaurGrundModellLaedtNicht =>
      'The restoration model could not be loaded.';

  @override
  String get restaurGrundModellWeg => 'The model is no longer available.';

  @override
  String get restaurGrundFotoWeg =>
      'The photo has been deleted in the meantime.';

  @override
  String get restaurGrundGesperrt =>
      'AI restoration is not available for locked photos.';

  @override
  String get restaurGrundAufloesung => 'Image resolution unknown.';

  @override
  String get restaurGrundNichtGerendert => 'The image could not be rendered.';

  @override
  String get restaurGrundNichtDekodiert =>
      'The rendered image could not be decoded.';

  @override
  String get restaurNichtVerfuegbar =>
      'AI restoration is not available – the model is not installed.';

  @override
  String get hochskalierenMenue => 'Upscale …';

  @override
  String get freistellenMenue => 'Cut out subject …';

  @override
  String get freistellenTitel => 'Cut out subject';

  @override
  String get freistellenText =>
      'The subject is detected with the subject mask from Develop and added to the photo\'s stack as a PNG. The photo itself stays unchanged.';

  @override
  String get freistellenDurchsichtig => 'Transparent';

  @override
  String get freistellenWeiss => 'White';

  @override
  String get freistellenSchwarz => 'Black';

  @override
  String get freistellenStarten => 'Cut out';

  @override
  String get freistellenDateizusatz => 'cutout';

  @override
  String get freistellenSamModell => 'the segmentation model (SAM)';

  @override
  String get freistellenLaeuftSchon => 'A subject is already being cut out.';

  @override
  String get freistellenFertig =>
      'The cut-out subject is in the photo\'s stack.';

  @override
  String get freistellenUnlesbar => 'The photo could not be read.';

  @override
  String get freistellenNichtsGefunden =>
      'No subject could be detected in this photo.';

  @override
  String freistellenFehler(String grund) {
    return 'Cutting out failed: $grund';
  }

  @override
  String get hochskalierenTitel => 'Upscale';

  @override
  String get hochskalierenText =>
      'Real-ESRGAN upscales the photo, as its development is saved, to four times its edge length; for 2× and 3× the result is scaled down afterwards. It is added as a separate variant next to the original, which stays the main image, unchanged. The work runs in the AI restoration queue once the app has been idle for a while and takes several minutes depending on the size.';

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

    return 'Currently $breiteString × $hoeheString px ($megapixelString MP)';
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

    return 'Not available: the longest edge would exceed $kanteString px.';
  }

  @override
  String hochskalierenGesperrtPixel(int megapixel) {
    return 'Not available: the result would have more than $megapixel megapixels.';
  }

  @override
  String get hochskalierenModellFehlt =>
      'Upscaling needs the model “AI restoration – Real-ESRGAN x4”. You can download it under Settings → AI models.';

  @override
  String get hochskalierenEingereiht =>
      'Queued for upscaling. The result will appear as a variant next to the original.';

  @override
  String hochskalierenAuftrag(int faktor) {
    return 'Upscaling ($faktor×)';
  }

  @override
  String hochskalierenAuftragName(String name, int faktor) {
    return '$name – upscale ($faktor×)';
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
      other: '$anzahl photos waiting to be upscaled',
      one: '1 photo waiting to be upscaled',
    );
    return '$_temp0';
  }

  @override
  String restaurGrundZuGross(int kante, int megapixel) {
    final intl.NumberFormat kanteNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String kanteString = kanteNumberFormat.format(kante);

    return 'The result would be too large – at most $kanteString px edge length and $megapixel megapixels.';
  }

  @override
  String get restaurGrundKeinFoto => 'Only photos can be upscaled.';

  @override
  String get restaurGrundUnbekannteArt =>
      'This version of the app doesn\'t know this kind of job.';

  @override
  String get hochskalierenVorlageRestaurierung =>
      'The AI denoising the photo currently shows is what gets upscaled.';

  @override
  String get hochskalierenRestaurierungUebergangen =>
      'The AI restoration of this photo is already enlarged and is not used; the saved development is upscaled.';

  @override
  String get hochskalierenUngespeichert =>
      'Unsaved changes don\'t count – the last saved development is upscaled.';

  @override
  String get schaerfenMenue => 'AI sharpen';

  @override
  String get schaerfenModellFehlt =>
      'AI sharpen needs the model “AI sharpen (NAFNet)”. You can download it under Settings → AI models.';

  @override
  String get schaerfenEingereiht =>
      'Queued for AI sharpening. The result will appear as a variant next to the original.';

  @override
  String get schaerfenAuftrag => 'AI sharpen';

  @override
  String schaerfenAuftragName(String name) {
    return '$name – AI sharpen';
  }

  @override
  String personSchwelleWieAllgemein(String allgemein) {
    return 'still $allgemein';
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
      other: '$bestaetigt confirmations',
      one: 'one confirmation',
    );
    String _temp1 = intl.Intl.pluralLogic(
      abgelehnt,
      locale: localeName,
      other: '$abgelehnt corrections',
      one: 'one correction',
    );
    return 'Recognition: $erklaerung. From $_temp0 and $_temp1.';
  }

  @override
  String get infoKeineUnbenannten =>
      'No unnamed faces found on this photo – if face detection has not run yet, see Tools → Scan for faces.';

  @override
  String get infoTitel => 'Info';

  @override
  String infoHerkunftPartner(String name) {
    return 'From the library of $name';
  }

  @override
  String infoHerkunftAlbum(String album, String name) {
    return 'From the album “$album” by $name';
  }

  @override
  String infoHerkunftAm(String tag) {
    return 'Saved to your library on $tag';
  }

  @override
  String get infoGesperrtNurLesen =>
      'In the locked folder, details can only be viewed. To edit them, take the photo out of the locked folder first.';

  @override
  String get infoVideoStandbild =>
      'The caption is based on a single frame from the first second. For videos of 10 seconds or longer, image search, tags and faces also use up to five more frames from across the whole clip.';

  @override
  String get infoBeschreibungHinzufuegen => 'Add a description';

  @override
  String get infoKiBeschreibung => 'AI caption';

  @override
  String get infoErkannterText => 'Recognised text';

  @override
  String get infoTextKopieren => 'Copy text';

  @override
  String get infoTextKopiert => 'Text copied to the clipboard';

  @override
  String infoTextStellen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl text areas in the photo',
      one: '1 text area in the photo',
    );
    return '$_temp0';
  }

  @override
  String get infoBewertung => 'Rating';

  @override
  String get infoNiemandZugeordnet => 'Nobody assigned yet.';

  @override
  String get infoDetails => 'Details';

  @override
  String get infoStandortBekannt => 'Location known';

  @override
  String get infoOrtOhneKoordinaten => 'without coordinates';

  @override
  String get infoOrtNichtAufgeloest =>
      'Location not resolved yet (Tools → Jobs, “Resolve country/region/city”)';

  @override
  String get infoOrtEntfernen => 'Clear the location';

  @override
  String get infoBearbeitet => 'Edited';

  @override
  String get infoBearbeitetEntwickelt => 'developed';

  @override
  String get infoBearbeitetRestauriert => 'restored';

  @override
  String get infoBearbeitetZugeschnitten => 'trimmed';

  @override
  String infoOriginalUnberuehrt(String arten) {
    return '$arten – the original file is unchanged';
  }

  @override
  String get infoOriginalHerstellen => 'Restore original';

  @override
  String get infoOriginalHerstellenFrage =>
      'Undo every edit on this photo? The derived files are deleted; the original stays as it is.';

  @override
  String get infoOriginalHergestellt => 'Original restored.';

  @override
  String infoSerie(int anzahl) {
    return 'Series: $anzahl photos';
  }

  @override
  String infoFormate(String liste) {
    return 'Formats: $liste – only the cover image is visible in the overview';
  }

  @override
  String infoFassungExportieren(String name) {
    return 'Export $name';
  }

  @override
  String get infoNurTitelbild =>
      'Only the cover image is visible in the overview';

  @override
  String get infoSerieAufloesen => 'Break up the series';

  @override
  String infoVarianten(int anzahl) {
    return 'Versions: $anzahl';
  }

  @override
  String get infoVariantenAufloesen => 'Show versions separately';

  @override
  String get infoTagHinzufuegenPlatzhalter => 'Add a tag …';

  @override
  String get infoTagUmbenennen => 'Rename tag';

  @override
  String get infoTagUmbenennenFeld =>
      'New name – applies to every photo with this tag';

  @override
  String get infoTagUmbenennenHinweis => 'Click to rename';

  @override
  String infoTagVorhanden(String name) {
    return 'A tag named “$name” already exists.';
  }

  @override
  String get stufeBildanalyse => 'Image analysis';

  @override
  String get stufeTexterkennung => 'Text recognition';

  @override
  String get stufeSchlagwoerter => 'Tags';

  @override
  String get stufeTiere => 'Pets';

  @override
  String get stufeBildbeschreibung => 'Captions';

  @override
  String get aktualisierungKeineVeroeffentlichungen => 'No releases found.';

  @override
  String get aktualisierungKeineVersion => 'No version number in the response.';

  @override
  String backupGrenzeErreicht(int anzahl, String menge) {
    return 'Limit reached – $anzahl file(s) ($menge) follow on the next run';
  }

  @override
  String backupUebernommen(int anzahl) {
    return '$anzahl entries taken from the database snapshot (people, family tree, trips, activities …)';
  }

  @override
  String get backupAusschnitteNeu => 'Redrawing face crops …';

  @override
  String get ausschnitteFarbigLauf => 'Redrawing grey face crops in colour';

  @override
  String get ausschnitteFarbigLeer => 'There were no grey face crops.';

  @override
  String ausschnitteFarbigFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl grey face crops were redrawn in colour.',
      one: 'One grey face crop was redrawn in colour.',
    );
    return '$_temp0';
  }

  @override
  String get einstBackupManuellHinweis =>
      'A backup with a passphrase also carries an encrypted snapshot of the database – people, family tree, trips, activities and saved searches come back when you restore. Without a passphrase the backup holds only the originals and the sidecars beside them (description, stars, colour label, location, tags, albums, series and variants, Live Photo pairs, captions written by hand); everything else could not be restored afterwards.';

  @override
  String backupNichtGesichert(int anzahl) {
    return '$anzahl file(s) could not be backed up – they will be retried on the next run';
  }

  @override
  String get backupPassphraseNoetig =>
      'This backup is encrypted – a passphrase is needed.';

  @override
  String get backupOrdnerFehlt =>
      'The selected folder does not contain a backup.';

  @override
  String get backupManifestFehlt =>
      'The folder has no backup file index (metadata.json) – it does not contain a Photo Vault backup.';

  @override
  String get backupManifestUnlesbar =>
      'The backup file index (metadata.json) is damaged or not in a valid format.';

  @override
  String get backupManifestLeer =>
      'The backup contains no files that could be checked.';

  @override
  String get entschluesselnFehlgeschlagen =>
      'An encrypted file could not be decrypted – it is damaged or belongs to a different key.';

  @override
  String downloadPruefsummeFehler(
    String datei,
    String erhalten,
    String erwartet,
  ) {
    return 'The checksum of $datei does not match the expected SHA-256 (got $erhalten, expected $erwartet) – the download was discarded. The file on the server may have changed, or it was altered in transit.';
  }

  @override
  String downloadFehlgeschlagen(String datei, String fehler) {
    return 'Downloading $datei failed: $fehler';
  }

  @override
  String downloadEntpackenFehler(String datei, String fehler) {
    return 'Unpacking $datei failed: $fehler';
  }

  @override
  String downloadZuGross(String datei, int grenze) {
    return '$datei exceeds the permitted size of $grenze bytes.';
  }

  @override
  String downloadNichtImZip(String datei) {
    return '$datei was not found in the zip.';
  }

  @override
  String get regelAusloeserOrt => 'Location (radius)';

  @override
  String get regelAusloeserTag => 'AI tag';

  @override
  String get regelAusloeserDatum => 'Date range';

  @override
  String regelUmkreisUm(String km, String breite, String laenge) {
    return 'Within $km km of $breite, $laenge';
  }

  @override
  String regelTagWert(String begriff) {
    return 'AI tag: $begriff';
  }

  @override
  String regelDatumBereich(String von, String bis) {
    return '$von – $bis';
  }

  @override
  String regelUmkreis(String km) {
    return 'Radius: $km km';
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
    return 'Group $nummer · $anzahl photos';
  }

  @override
  String stapelSerie(int nummer, int anzahl) {
    return 'Series $nummer · $anzahl photos';
  }

  @override
  String clusterGesichterZuordnen(int anzahl) {
    return 'Assign $anzahl faces';
  }

  @override
  String clusterGesichterAnzahl(int anzahl) {
    return '$anzahl faces';
  }

  @override
  String gesichtEmbeddingFehler(String fehler) {
    return 'The recognition embedding failed: $fehler';
  }

  @override
  String bearbSpeichernFehler(String fehler) {
    return 'Saving failed: $fehler';
  }

  @override
  String integFehlendeDateien(int anzahl) {
    return 'Missing files ($anzahl)';
  }

  @override
  String integVerwaisteDateien(int anzahl) {
    return 'Orphaned files ($anzahl)';
  }

  @override
  String get viewerKugelSchwenken => '3D sphere instead of flat panning';

  @override
  String get regelNeuTitel => 'New automation rule';

  @override
  String get regelBearbeitenTitel => 'Edit rule';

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
    return 'Creator: $urheber';
  }

  @override
  String presetZeileRechte(String rechte) {
    return 'Copyright: $rechte';
  }

  @override
  String get presetUrheber => 'Creator (optional)';

  @override
  String get presetRechte => 'Copyright (optional)';

  @override
  String presetUrheberText(String platzhalter) {
    return 'Replaces the template from the settings under “Creator and copyright” for this camera. $platzhalter stands for the year the photo was taken.';
  }

  @override
  String get presetKeineAktion => 'No action configured';

  @override
  String get presetNeuTitel => 'New camera preset';

  @override
  String get presetBearbeitenTitel => 'Edit camera preset';

  @override
  String allgSucheFehlgeschlagen(String fehler) {
    return 'Search failed: $fehler';
  }

  @override
  String get allgUnbekannterFehler => 'Unknown error';

  @override
  String erkundenVorJahren(int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$jahre years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String erkundenImMonatVorJahren(String monat, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: 'In $monat, $jahre years ago',
      one: 'In $monat, 1 year ago',
    );
    return '$_temp0';
  }

  @override
  String get gesichtBenennen => 'Name face';

  @override
  String get gesichtUnbenannt => 'Unnamed';

  @override
  String get gesichtImFoto => 'Show in photo';

  @override
  String get bearbZuschneiden => 'Crop';

  @override
  String get bearbLinksDrehen => 'Rotate left';

  @override
  String get bearbRechtsDrehen => 'Rotate right';

  @override
  String get bearbHorizontalSpiegeln => 'Flip horizontally';

  @override
  String get bearbVertikalSpiegeln => 'Flip vertically';

  @override
  String get integAusDbEntfernenTitel => 'Remove from database?';

  @override
  String get integArtOriginal => 'Original';

  @override
  String get integArtThumbnail => 'Thumbnail';

  @override
  String get integArtVorschau => 'Preview';

  @override
  String get integArtEntwickelt => 'Developed image';

  @override
  String get integArtRestauriert => 'AI-restored image';

  @override
  String get integArtVideoZuschnitt => 'Trimmed video';

  @override
  String get integArtGesichtsCrop => 'Face crop';

  @override
  String get integArtMaske => 'AI mask';

  @override
  String get integAlleVerwaistenLoeschen => 'Delete all';

  @override
  String get integAlleVerwaistenTitel => 'Delete all orphaned files?';

  @override
  String integAlleVerwaistenText(int anzahl, String groesse) {
    return '$anzahl files totalling $groesse will be permanently deleted from disk. No database row refers to them, so the library loses nothing it could have shown.';
  }

  @override
  String integVerwaisteGeloescht(int anzahl) {
    return 'Deleted $anzahl orphaned files.';
  }

  @override
  String integWeitereEintraege(int anzahl, int gezeigt) {
    return '… and $anzahl more. The list shows only the first $gezeigt; “Delete all” clears the rest too.';
  }

  @override
  String get gesperrtTabFotos => 'Photos';

  @override
  String get gesperrtTabPapierkorb => 'Trash';

  @override
  String get karteHell => 'Light';

  @override
  String get karteDunkel => 'Dark';

  @override
  String get karteTopografie => 'Topographic';

  @override
  String get karteGlobus => 'Globe';

  @override
  String zweitVergleichFehlgeschlagen(String fehler) {
    return 'Comparison failed: $fehler';
  }

  @override
  String zweitKeineBibliothek(String ordner) {
    return 'Not a Photo Vault folder: library.sqlite is missing in “$ordner”.';
  }

  @override
  String xmpEinlesenFehlgeschlagen(String fehler) {
    return 'Reading failed: $fehler';
  }

  @override
  String get xmpFeldBewertung => 'Rating';

  @override
  String get darktableGeoeffnet =>
      'Opened in darktable. Export the result as JPEG, then take it over from the context menu.';

  @override
  String get darktableNichtGestartet =>
      'darktable could not be started. The folder with the working copy is open.';

  @override
  String get darktableKeinErgebnis =>
      'No JPEG found yet. Export the photo as JPEG from darktable into the suggested folder.';

  @override
  String get darktableUebernommen =>
      'Taken over. The original stays behind it as a variant.';

  @override
  String darktableFehler(String fehler) {
    return 'darktable: $fehler';
  }

  @override
  String get viewerBearbeitenIn => 'Edit in';

  @override
  String get viewerAnderesProgramm => 'Other app …';

  @override
  String viewerErgebnisAus(String programm) {
    return 'Take result from $programm';
  }

  @override
  String get fremdProgrammWaehlen => 'Choose an app for editing';

  @override
  String fremdGeoeffnet(String programm) {
    return 'Opened in $programm. Save the result as JPEG, TIFF or PNG in the folder of the working copy, then take it over from the context menu.';
  }

  @override
  String get fremdGeoeffnetOn1 =>
      'Opened in ON1 Photo RAW. ON1 keeps the edit in an .on1 file; export the result via “Export” as JPEG or TIFF into the folder of the working copy, then take it over from the context menu.';

  @override
  String fremdNichtGestartet(String programm) {
    return '$programm could not be started. The folder with the working copy is open.';
  }

  @override
  String fremdKeinErgebnis(String programm) {
    return 'No result found yet. Save the image from $programm as JPEG, TIFF or PNG in the opened folder.';
  }

  @override
  String get fremdKeinErgebnisOn1 =>
      'No result found yet. The .on1 file only holds the edit – export the image from ON1 Photo RAW as JPEG or TIFF into the opened folder.';

  @override
  String fremdNurUnlesbar(String datei) {
    return 'Photo Vault cannot read “$datei”. Also save the result as JPEG or TIFF in the opened folder.';
  }

  @override
  String fremdErgebnisUnlesbar(String datei) {
    return '“$datei” could not be read. Save the result as JPEG in the opened folder.';
  }

  @override
  String get fremdUebernommen =>
      'Taken over. The original stays behind it as a variant.';

  @override
  String fremdFehler(String programm, String fehler) {
    return '$programm: $fehler';
  }

  @override
  String viewerArbeitsdateienAus(String programm) {
    return 'Show working files from $programm';
  }

  @override
  String fremdErgebnisUnvollstaendig(String datei) {
    return '“$datei” is incomplete – saving was probably interrupted. Save the result again in the opened folder.';
  }

  @override
  String fremdErgebnisZuGross(String datei, int megapixel, int grenze) {
    return '“$datei” has $megapixel megapixels. Without the system’s image tools, Photo Vault converts at most $grenze megapixels; save the result as JPEG in the opened folder.';
  }

  @override
  String fremdErgebnisNurMitWerkzeug(String datei) {
    return '“$datei” cannot be converted reliably without the system’s image tools (libvips on Linux and Windows): Photo Vault cannot read its compression, bit depth or colour profile correctly on its own. Save the result as JPEG or as an uncompressed TIFF in the opened folder.';
  }

  @override
  String fremdNochNichtFertig(String datei) {
    return '“$datei” is still being written. Take over the result again once the program has finished saving.';
  }

  @override
  String get fremdNeuereArbeitsdateiTitel => 'Newer working file';

  @override
  String fremdNeuereArbeitsdatei(String arbeitsdatei, String ergebnis) {
    return '“$arbeitsdatei” was saved after “$ergebnis”. The latest state is probably only in that file, which Photo Vault cannot read. Also save it as JPEG or TIFF – or take over the older state.';
  }

  @override
  String get fremdAelterenUebernehmen => 'Take over older state';

  @override
  String fremdUebernommenArbeitsdateien(String programm) {
    return 'Taken over. The original remains behind it as a variant. The other files from $programm stay in the working folder; the context menu shows it.';
  }

  @override
  String fremdArbeitsdateienGeblieben(String ordner) {
    return 'Photo Vault removed its working copies. What another program saved from the photo is still in $ordner – delete it there yourself if it should not stay.';
  }

  @override
  String einstBearbeitenInEntfernenTitel(String programm) {
    return 'Remove $programm';
  }

  @override
  String einstBearbeitenInEntfernenText(String ordner, String programm) {
    return '$ordner still contains working copies for $programm. Remove them as well? Whatever the program saved itself stays.';
  }

  @override
  String get einstBearbeitenInNurProgramm => 'Only the program';

  @override
  String get einstBearbeitenInMitKopien => 'The copies too';

  @override
  String get einstAbschnittBearbeitenIn => 'Edit in other apps';

  @override
  String get einstBeschrBearbeitenIn =>
      'Which apps full screen offers under “Edit in” – darktable, Photoshop, GIMP, Affinity, ON1 or one of your own';

  @override
  String get einstAbschnittZuletzt => 'Recently viewed and shared';

  @override
  String get einstBeschrZuletzt =>
      'Whether this computer remembers what you view and share – and clearing that history';

  @override
  String get einstBearbeitenInText =>
      'The app gets a copy of the photo in a folder of its own; the library stays untouched. Take the result over in full screen from the context menu; the original stays behind it as a variant.';

  @override
  String get einstBearbeitenInNichtGefunden => 'Not found';

  @override
  String get einstBearbeitenInHinzufuegen => 'Add app …';

  @override
  String get einstBearbeitenInEntfernen => 'Remove';

  @override
  String get einstBearbeitenInFlatpak =>
      'As a Flatpak, Photo Vault cannot start other apps. It prepares the working copy and opens its folder; open it in the app from there.';

  @override
  String einstBearbeitenInOrdner(String ordner) {
    return 'Working copies are kept in $ordner.';
  }

  @override
  String get xmpOrdnerWaehlen => 'Read from folder';

  @override
  String get xmpFeldAbgelehnt => 'Rejected, moves to trash';

  @override
  String get xmpFeldFarbmarkierung => 'Colour label';

  @override
  String get xmpFeldBeschreibung => 'Description';

  @override
  String get xmpFeldNeueTags => 'New tags';

  @override
  String get xmpFeldStandort => 'Location';

  @override
  String get xmpFeldGesichter => 'Names for recognised faces';

  @override
  String xmpGesichterOhneNamen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl faces without a name',
      one: '1 face without a name',
    );
    return '$_temp0';
  }

  @override
  String get xmpKeineSidecars => 'No XMP sidecars found.';

  @override
  String get liveWiedergabeStoppen => 'Stop playback';

  @override
  String get liveDauerschleife => 'Play on a loop';

  @override
  String get liveEffekte => 'Live effects';

  @override
  String get liveLangzeitbelichtung => 'Long exposure';

  @override
  String get liveAbpraller => 'Bounce';

  @override
  String get liveLaufLangzeit => 'Calculate long exposure';

  @override
  String get liveLaufAbpraller => 'Write bounce';

  @override
  String get liveFertigLangzeit =>
      'The long exposure is in the Live Photo\'s stack.';

  @override
  String get liveFertigAbpraller =>
      'The bounce is in the Live Photo\'s stack as a video.';

  @override
  String get liveLaeuftSchon =>
      'A Live effect is already being calculated. The next one can be started once it has finished.';

  @override
  String get liveFehlerOhneVideo => 'This Live Photo no longer has a video.';

  @override
  String get liveFehlerUnlesbar => 'The Live Photo\'s video could not be read.';

  @override
  String get liveFehlerKeinVideoschreiber =>
      'No video can be written on this computer: ffmpeg is missing.';

  @override
  String liveFehlerAllgemein(String fehler) {
    return 'The Live effect failed: $fehler';
  }

  @override
  String get metaHersteller => 'Camera make';

  @override
  String get metaModell => 'Camera model';

  @override
  String get metaObjektiv => 'Lens';

  @override
  String get metaBrennweite => 'Focal length (mm)';

  @override
  String get metaBlende => 'Aperture (f/…)';

  @override
  String get metaBelichtungszeit => 'Shutter speed';

  @override
  String passphraseZuKurz(int anzahl) {
    return 'The passphrase must be at least $anzahl characters long.';
  }

  @override
  String get exportVorgabenTitel => 'Export presets';

  @override
  String get exportVorgabenLeer =>
      'No presets yet. A preset remembers size, quality and file naming – for everything you export more than once.';

  @override
  String get exportVorgabeNeu => 'New preset';

  @override
  String get exportVorgabeNeuTitel => 'New export preset';

  @override
  String get exportVorgabeBearbeitenTitel => 'Edit preset';

  @override
  String get exportVorgabeName => 'Name';

  @override
  String get exportVorgabeNameNoetig => 'Please give the preset a name.';

  @override
  String get exportVorgabeNachJpeg => 'Render';

  @override
  String get exportVorgabeNachJpegHinweis =>
      'As JPEG or 16-bit TIFF in the chosen size. Without this the file is copied unchanged – the only way that leaves RAW files and videos untouched.';

  @override
  String get exportVorgabeKante => 'Longer edge (pixels)';

  @override
  String get exportVorgabeKanteLeer => 'empty = full resolution';

  @override
  String get exportVorgabeKanteUngueltig =>
      'The edge length must be between 64 and 20000.';

  @override
  String exportVorgabeQualitaet(int prozent) {
    return 'JPEG quality: $prozent%';
  }

  @override
  String get exportVorgabeMuster => 'File name pattern';

  @override
  String get exportVorgabeMusterNoetig =>
      'The file name pattern must not be empty.';

  @override
  String get exportVorgabeMusterHinweis =>
      'The extension is always added automatically. The running number counts within one export run and is padded to four digits.';

  @override
  String get exportVorgabeXmp => 'Write an XMP sidecar';

  @override
  String get exportVorgabeXmpHinweis =>
      'Rating, keywords and named faces for other programs – as a separate file next to the photo. Like the photo itself, it contains the location only when the file is copied unchanged or “Include location” is on.';

  @override
  String get exportVorgabeOrt => 'Include location';

  @override
  String get exportVorgabeOrtHinweis =>
      'Writes the GPS position into the image and the XMP sidecar. When off, no location goes out.';

  @override
  String exportVorgabeJpegVoll(int prozent) {
    return 'JPEG, full resolution, $prozent%';
  }

  @override
  String exportVorgabeJpegKante(int kante, int prozent) {
    return 'JPEG, longer edge $kante px, $prozent%';
  }

  @override
  String get exportVorgabeMitOrt => 'with location';

  @override
  String get exportVorgabeOhneXmp => 'no XMP';

  @override
  String get exportVorgabeMitWasserzeichen => 'with watermark';

  @override
  String get wasserzeichen => 'Watermark';

  @override
  String get wasserzeichenHinweis => 'Burned into every exported photo.';

  @override
  String get wasserzeichenNurGerendert =>
      'Only with “Render”: originals copied unchanged get no watermark.';

  @override
  String get wasserzeichenArtText => 'Text';

  @override
  String get wasserzeichenArtLogo => 'Logo';

  @override
  String get wasserzeichenText => 'Watermark text';

  @override
  String get wasserzeichenTextBeispiel => 'e.g. © 2026 Name';

  @override
  String get wasserzeichenLogoWaehlen => 'Choose logo …';

  @override
  String get wasserzeichenLogoHinweis =>
      'PNG with a transparent background. Large logos are reduced to 1600 pixels.';

  @override
  String get wasserzeichenLogoUngueltig =>
      'This file can’t be used as a logo. Please choose a PNG.';

  @override
  String get wasserzeichenLage => 'Position';

  @override
  String get wasserzeichenLageObenLinks => 'Top left';

  @override
  String get wasserzeichenLageOben => 'Top';

  @override
  String get wasserzeichenLageObenRechts => 'Top right';

  @override
  String get wasserzeichenLageLinks => 'Left';

  @override
  String get wasserzeichenLageMitte => 'Centre';

  @override
  String get wasserzeichenLageRechts => 'Right';

  @override
  String get wasserzeichenLageUntenLinks => 'Bottom left';

  @override
  String get wasserzeichenLageUnten => 'Bottom';

  @override
  String get wasserzeichenLageUntenRechts => 'Bottom right';

  @override
  String wasserzeichenGroesse(int prozent) {
    return 'Size: $prozent% of the image width';
  }

  @override
  String wasserzeichenDeckkraft(int prozent) {
    return 'Opacity: $prozent%';
  }

  @override
  String wasserzeichenRand(int prozent) {
    return 'Margin: $prozent% of the image width';
  }

  @override
  String get wasserzeichenVorschau => 'Preview';

  @override
  String get wasserzeichenFehlt =>
      'The watermark still needs a text or a logo.';

  @override
  String get exportVorgabeLoeschenTitel => 'Delete preset?';

  @override
  String exportVorgabeLoeschenText(String name) {
    return '“$name” will be removed. Files you have already exported are not affected.';
  }

  @override
  String get exportEigeneVorgaben => 'Your presets';

  @override
  String get exportVorgabenVerwalten => 'Manage presets …';

  @override
  String get werkzExportVorgabenTitel => 'Export presets';

  @override
  String get werkzExportVorgabenText =>
      'Named output settings for exporting: size, JPEG quality, file naming and whether an XMP sidecar is written.';

  @override
  String get exportVorgabeNameVergeben => 'That name is already taken.';

  @override
  String get entwObjektivkorrekturKeinRaw =>
      'Not a RAW file – the camera has already corrected distortion and vignetting.';

  @override
  String get entwObjektivkorrekturVerfuegbar =>
      'Camera and lens are known: distortion and vignetting are corrected.';

  @override
  String get entwObjektivkorrekturUnbekanntesObjektiv =>
      'There is no profile for this camera. With ProRAW that is no loss – the correction is already baked into the file.';

  @override
  String get entwObjektivkorrekturAusDerDatei =>
      'The camera wrote its correction data into the file: distortion is corrected from it.';

  @override
  String get entwObjektivkorrekturNichtLesbar =>
      'The RAW data in this file cannot be opened. The other sliders therefore only affect the embedded preview.';

  @override
  String get einstSuche => 'Search settings';

  @override
  String get einstNichtsGefunden => 'No setting matches that search.';

  @override
  String get einstBeschrErscheinungsbild => 'Light, dark, or follow the system';

  @override
  String get einstBeschrSprache =>
      'Language of the interface and of the keywords';

  @override
  String get einstBeschrUeberwacht =>
      'Folders that new photos come in from on their own';

  @override
  String get einstBeschrUrheber =>
      'Who took the photos and who holds the rights – on import and in exports';

  @override
  String get einstBeschrBibliotheken => 'Switch between several libraries';

  @override
  String get einstBeschrSpeicherort =>
      'Where the library lives and how much room it takes';

  @override
  String get einstBeschrModelle =>
      'Download and remove the local models; whether analysis starts automatically after an import';

  @override
  String get einstBeschrHintergrund =>
      'Every analysis with the number of photos still waiting';

  @override
  String get einstBeschrVokabular => 'The terms photos are tagged with';

  @override
  String get einstAbschnittKarte => 'Map';

  @override
  String get einstBeschrKarte => 'Tile source for the dark map';

  @override
  String get einstAbschnittKalender => 'Family calendar';

  @override
  String get einstBeschrKalender =>
      'Events give days, trips and albums their names';

  @override
  String get einstKalenderText =>
      'Events from a calendar (ICS) name the days in the timeline, trip suggestions and memories, suggest albums, and search finds photos by the event title. Only events with photos taken during them count. Only this account sees the events.';

  @override
  String get einstKalenderKeiner => 'No calendar set up yet.';

  @override
  String einstKalenderTermineMitFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl events with photos',
      one: 'One event with photos',
      zero: 'No event with photos yet',
    );
    return '$_temp0';
  }

  @override
  String get einstKalenderDatei => 'Import ICS file …';

  @override
  String get einstKalenderNurDatei =>
      'Without a server you can import an ICS file exported from your calendar. Subscription addresses that update themselves need a Photo Vault server.';

  @override
  String get einstKalenderAboFeld => 'Subscription address';

  @override
  String get einstKalenderAboFeldHinweis => 'https://… or webcal://…';

  @override
  String get einstKalenderAboText =>
      'The address is stored encrypted on the server, is never shown again and is fetched every six hours. Anyone who knows it can read the whole calendar – do not pass it on.';

  @override
  String get einstKalenderAbonnieren => 'Subscribe';

  @override
  String einstKalenderEintraege(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String einstKalenderAbgerufen(String wann) {
    return 'fetched $wann';
  }

  @override
  String get einstKalenderAbrufen => 'Fetch now';

  @override
  String get einstKalenderEntfernen => 'Remove calendar';

  @override
  String einstKalenderEntfernenFrage(String name) {
    return 'Remove “$name”? The titles of its events disappear everywhere.';
  }

  @override
  String einstKalenderHinzugefuegt(String name) {
    return 'Calendar “$name” added';
  }

  @override
  String get einstKalenderAusschlussFeld => 'Excluded words';

  @override
  String get einstKalenderAusschlussHinweis =>
      'Events with one of these words in their title are ignored, separated by commas – e.g. dentist, bin collection';

  @override
  String get einstKalenderAusschlussGespeichert => 'Excluded words saved';

  @override
  String get einstKalenderAnPartner => 'Show events to partners too';

  @override
  String get einstKalenderAnPartnerText =>
      'Anyone who sees your library as a partner also gets the titles of events with photos – not the calendars themselves.';

  @override
  String get kalenderFehlerKeinKalender => 'This is not a calendar file (ICS).';

  @override
  String get kalenderFehlerZuGross =>
      'The calendar is too large (4 MB at most).';

  @override
  String get kalenderFehlerZuViele => 'No more than 20 calendars.';

  @override
  String get kalenderFehlerNurHttps =>
      'Only addresses starting with https:// or webcal:// work.';

  @override
  String get kalenderFehlerAdresse => 'That is not an address.';

  @override
  String get kalenderFehlerAbruf => 'The calendar could not be fetched.';

  @override
  String get kalenderFehlerVerweigert =>
      'The calendar service does not know the address or refuses access.';

  @override
  String kalenderFehlerAllgemein(String kennung) {
    return 'That did not work ($kennung).';
  }

  @override
  String get einstKartenNetzHinweis =>
      'The map fetches its tiles as you look at it – from OpenStreetMap, OpenTopoMap, Esri and, for terrain, AWS Open Data. Those servers learn which section you are viewing, and with it roughly where your photographs were taken. Without the map nothing of this leaves the machine: country, region and town for a GPS position are looked up in the downloaded place directory.';

  @override
  String get einstCartoText =>
      'By default the dark map draws recoloured OpenStreetMap tiles – no sign-up, no key. For CARTO\'s finer cartography, enter a key here.';

  @override
  String get einstCartoAktiv => 'CARTO Dark Matter, up to zoom level 20.';

  @override
  String get einstCartoOhne =>
      'Recoloured OpenStreetMap tiles, up to zoom level 19.';

  @override
  String get einstCartoFeld => 'CARTO key';

  @override
  String get einstCartoFeldHinweis => 'Leave empty for OpenStreetMap';

  @override
  String get einstCartoQuelle =>
      'Free and without an account at carto.com/basemaps/apikey. CARTO states its raster tiles are being retired – without a key the map is unaffected.';

  @override
  String get einstCartoGespeichert => 'CARTO key saved';

  @override
  String get einstCartoEntfernt =>
      'CARTO key removed – the map uses OpenStreetMap again';

  @override
  String get einstBeschrStandortdaten =>
      'Place names for GPS coordinates, offline';

  @override
  String get einstBeschrGesperrt => 'PIN, encryption and what is kept inside';

  @override
  String get einstBeschrBackupSchluessel => 'Passphrase for encrypted backups';

  @override
  String get einstBeschrBackupManuell => 'Start a backup by hand';

  @override
  String get einstBeschrBackupAuto =>
      'Back up regularly without having to think about it';

  @override
  String get einstBeschrPapierkorb =>
      'View deleted photos, restore them, remove them for good';

  @override
  String get einstBeschrGefahr => 'Steps that cannot be undone';

  @override
  String get einstBeschrUeber => 'Version, licences and updates';

  @override
  String get allgRueckgaengig => 'Undo';

  @override
  String get personenIgnoriertTab => 'Ignored';

  @override
  String tabMitZahl(String beschriftung, int anzahl) {
    return '$beschriftung ($anzahl)';
  }

  @override
  String get personenIgnorierenTooltip => 'Ignore selected faces';

  @override
  String personenZugeordnetMeldung(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl faces assigned to “$name”.',
      one: 'One face assigned to “$name”.',
    );
    return '$_temp0';
  }

  @override
  String personenIgnoriertMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl faces ignored.',
      one: 'One face ignored.',
    );
    return '$_temp0';
  }

  @override
  String get personenIgnoriertLeer =>
      'No ignored faces. Whatever you set aside under “Unnamed faces” – posters, reflections, statues – collects here and can be brought back at any time.';

  @override
  String get personenIgnoriertHinweis =>
      'Ignored faces no longer appear in the grid and are left out of grouping. Double-click opens the whole photo.';

  @override
  String personenIgnoriertTeilHinweis(int gezeigt, int gesamt) {
    return '$gezeigt of $gesamt ignored faces. Double-click opens the whole photo.';
  }

  @override
  String personenZurueckholenKnopf(int anzahl) {
    return 'Bring back $anzahl';
  }

  @override
  String get clusterPhaseLaden => 'Loading faces …';

  @override
  String get clusterPhaseVergleichen => 'Comparing faces …';

  @override
  String get clusterPhaseVorschlaege => 'Preparing suggestions …';

  @override
  String get clusterOhneProzent => 'Working …';

  @override
  String clusterFehlgeschlagen(String fehler) {
    return 'Automatic grouping failed: $fehler';
  }

  @override
  String get clusterIgnorierenTooltip => 'Ignore the whole group';

  @override
  String get gesichtIgnorieren => 'Ignore';

  @override
  String get gesichtIgnoriert => 'Ignored';

  @override
  String get gesichtZurueckgeholt => 'This face counts again.';

  @override
  String get gesichtAutomatisch => 'Assigned automatically';

  @override
  String get gesichtAutomatischBestaetigen =>
      'Assigned automatically – tap to confirm';

  @override
  String get gesichtAutomatischBestaetigt => 'Assignment confirmed.';

  @override
  String gesichtPosition(int nummer, int gesamt) {
    return '$nummer of $gesamt';
  }

  @override
  String get gesichtVoriges => 'Previous photo (left arrow)';

  @override
  String get gesichtNaechstes => 'Next photo (right arrow)';

  @override
  String get clusterUnerwartetBeendet =>
      'Automatic grouping ended unexpectedly.';

  @override
  String get aufgAktiv => 'Active';

  @override
  String aufgStufeKurz(int nummer, int gesamt) {
    return 'Step $nummer/$gesamt';
  }

  @override
  String get personenAlleIgnorieren => 'Ignore all unnamed faces';

  @override
  String personenAlleIgnorierenHinweis(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl faces move to “Ignored”',
      one: 'One face moves to “Ignored”',
      zero: 'Nothing left',
    );
    return '$_temp0';
  }

  @override
  String personenAlleIgnoriertMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl faces ignored. Bring individual ones back under “Ignored”.',
      one: 'One face ignored. Bring individual ones back under “Ignored”.',
      zero: 'There was nothing to ignore.',
    );
    return '$_temp0';
  }

  @override
  String get personenAlleErkennungenLoeschen => 'Delete all unnamed detections';

  @override
  String get personenAlleErkennungenLoeschenHinweis =>
      'Frees space, but comes back on the next scan';

  @override
  String get personenErkennungenLoeschenTitel =>
      'Really delete the detections?';

  @override
  String get personenErkennungenLoeschenText =>
      'All unnamed detections and their crops are deleted from disk – including the ones already ignored. Named people are left untouched.\n\nThis is not permanent: the next face scan finds the same spots again. To be rid of them for good, use “Ignore all unnamed faces” instead – that survives another scan.';

  @override
  String personenErkennungenGeloeschtMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl detections deleted.',
      one: 'One detection deleted.',
      zero: 'There were no detections to delete.',
    );
    return '$_temp0';
  }

  @override
  String get gesichtZuordnungLoesen => 'Remove assignment';

  @override
  String get gesichtNichtMehrIgnorieren => 'Stop ignoring';

  @override
  String get gesichtFotoLoeschen => 'Delete photo';

  @override
  String get zeitraumName => 'Name';

  @override
  String get zeitraumArt => 'Kind';

  @override
  String get zeitraumZaehlt => 'Counting photos …';

  @override
  String zeitraumFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos in this period',
      one: '1 photo in this period',
      zero: 'No photo in this period',
    );
    return '$_temp0';
  }

  @override
  String get reisenSelbstAnlegen => 'Add a trip by hand';

  @override
  String reisenSelbstAngelegt(String name) {
    return 'Trip \"$name\" created.';
  }

  @override
  String get aktivitaetenSelbstAnlegen => 'Add an activity by hand';

  @override
  String aktivitaetenSelbstAngelegt(String name) {
    return 'Activity \"$name\" created.';
  }

  @override
  String get infoOrtSuchen => 'Find place';

  @override
  String get infoOrtSuchenBeispiel => 'e.g. Goslar';

  @override
  String get infoOrtKeinVerzeichnis =>
      'The place directory is missing. You can download it under Settings → Location data.';

  @override
  String infoOrtNichtGefunden(String name) {
    return 'No place called \"$name\" in the directory.';
  }

  @override
  String infoOrtGesetzt(String ort) {
    return 'Location set to $ort.';
  }

  @override
  String infoOrtGesetztMehrdeutig(String ort, int weitere) {
    return 'Location set to $ort - there are $weitere more of the same name.';
  }

  @override
  String get gesichtNichtMehrDurchsuchen => 'Stop scanning for faces';

  @override
  String get gesichtWiederDurchsuchen => 'Scan for faces again';

  @override
  String get gesichtNichtMehrDurchsuchtHinweis =>
      'This photo will be skipped when scanning again. Faces already found remain.';

  @override
  String get gesichtWiederDurchsuchtHinweis =>
      'This photo will be scanned again.';

  @override
  String get gesichtInGesperrtemOrdner =>
      'The photo is now in the locked folder.';

  @override
  String get gesichtFavoritGesetzt => 'Marked as favourite.';

  @override
  String get gesichtFavoritEntfernt => 'Favourite removed.';

  @override
  String get gesichtSperrenFehlgeschlagen =>
      'The photo could not be moved to the locked folder.';

  @override
  String get gesichtErkennungLoeschen => 'Delete detection';

  @override
  String gesichtAlleUnbenanntenIgnorieren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Ignore $anzahl unnamed faces',
      one: 'Ignore unnamed face',
      zero: 'No unnamed faces',
    );
    return '$_temp0';
  }

  @override
  String gesichtAlleUnbenanntenLoeschen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Delete $anzahl unnamed detections',
      one: 'Delete unnamed detection',
      zero: 'No unnamed detections',
    );
    return '$_temp0';
  }

  @override
  String gesichtUnbenannteLoeschenFrage(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Delete the $anzahl unnamed detections on this photo? Named faces remain.',
      one: 'Delete the unnamed detection on this photo? Named faces remain.',
    );
    return '$_temp0';
  }

  @override
  String get personWeitereFotosSuchen => 'Find more photos';

  @override
  String vorschlagTitel(String name) {
    return 'Suggestions for $name';
  }

  @override
  String get vorschlagHinweis =>
      'Everything is selected. Take out what is wrong – the recognition learns from that too: a rejection raises this person\'s threshold.';

  @override
  String get vorschlagAlleWaehlen => 'Select all';

  @override
  String get vorschlagKeineWaehlen => 'Select none';

  @override
  String vorschlagUebernehmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Assign $anzahl faces',
      one: 'Assign one face',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String vorschlagUebernommenMeldung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos added.',
      one: 'One photo added.',
      zero: 'Nothing taken over – the feedback was still saved.',
    );
    return '$_temp0';
  }

  @override
  String get vorschlagKeineEmbeddings =>
      'There is no recognition data for this person yet. It is created during the face scan once the SFace model is installed.';

  @override
  String get vorschlagKeineKandidaten =>
      'There are no unnamed faces that could be suggested.';

  @override
  String vorschlagNichtsGefunden(String schwelle) {
    return 'No unnamed face is above this person\'s threshold of $schwelle.';
  }

  @override
  String get gesichtRahmenAusblenden => 'Hide boxes';

  @override
  String get gesichtRahmenEinblenden => 'Show boxes';

  @override
  String get entwKlarheit => 'Clarity';

  @override
  String get entwVignettierung => 'Vignette';

  @override
  String get entwDunst => 'Dehaze';

  @override
  String get entwStruktur => 'Texture';

  @override
  String get entwKoernung => 'Grain';

  @override
  String get entwFarbsaumViolett => 'Purple fringe';

  @override
  String get entwFarbsaumGruen => 'Green fringe';

  @override
  String get entwObjektivVerzeichnung => 'Distortion';

  @override
  String get entwObjektivRandabdunklung => 'Lens vignetting';

  @override
  String get entwObjektivRot => 'Chromatic aberration red';

  @override
  String get entwObjektivBlau => 'Chromatic aberration blue';

  @override
  String get entwObjektivTeilVerzeichnung => 'distortion';

  @override
  String get entwObjektivTeilFarbquerfehler => 'chromatic aberration';

  @override
  String get entwObjektivTeilRandabdunklung => 'vignetting';

  @override
  String get entwObjektivHandHinweis =>
      'The sliders below correct by hand – on top of the profile or without one.';

  @override
  String entwObjektivprofilGefunden(
    String objektiv,
    String kamera,
    String teile,
  ) {
    return 'Lensfun profile: $objektiv on $kamera. Corrects: $teile.';
  }

  @override
  String get entwObjektivprofilOhneVerzeichnung =>
      'Distortion is corrected from the camera\'s data, chromatic aberration and vignetting from the profile.';

  @override
  String get entwObjektivprofilKeineDatenbank =>
      'No lens profile: the lens profiles (Lensfun) are not downloaded – see Settings → AI models.';

  @override
  String get entwObjektivprofilKeineAngaben =>
      'No lens profile: the file does not name the camera.';

  @override
  String entwObjektivprofilKameraUnbekannt(String kamera) {
    return 'No lens profile: Lensfun does not know the camera $kamera.';
  }

  @override
  String entwObjektivprofilObjektivUnbekannt(String objektiv) {
    return 'No lens profile: Lensfun does not know the lens $objektiv on this camera.';
  }

  @override
  String get entwObjektivprofilOhneObjektivname =>
      'No lens profile: the file does not name the lens.';

  @override
  String get entwObjektivprofilKeineBrennweite =>
      'No lens profile: the file does not give the focal length.';

  @override
  String get entwLutKeine => 'No colour table';

  @override
  String get entwLutWaehlen => 'Choose colour table (.cube)';

  @override
  String get entwLutEntfernen => 'Remove colour table';

  @override
  String get entwLutStaerke => 'Strength';

  @override
  String entwLutFehlt(String name) {
    return 'The colour table “$name” is missing on this computer or cannot be read. The photo is shown without it, but it stays assigned.';
  }

  @override
  String entwLutFehltSpeichern(String name) {
    return 'The colour table “$name” is missing on this computer. Without it the photo would lose its look – remove it if you want to save without it.';
  }

  @override
  String get entwLutNichtAbgelegt =>
      'The server did not accept the colour table – it has not been saved.';

  @override
  String entwLutNichtLesbar(String fehler) {
    return 'The file cannot be read: $fehler';
  }

  @override
  String get entwLutEindimensional =>
      'This is a one-dimensional table – it describes a curve, not a colour space. Use the tone curve for that.';

  @override
  String get entwLutOhneGroesse => 'The file is missing the LUT_3D_SIZE entry.';

  @override
  String entwLutGroesse(int zeile) {
    return 'The edge length in line $zeile is outside the allowed range (2 to 256).';
  }

  @override
  String get entwLutZeilenzahl =>
      'The file does not contain as many values as its edge length requires.';

  @override
  String entwLutZeile(int zeile) {
    return 'Line $zeile cannot be read.';
  }

  @override
  String get histogrammWaveform => 'Waveform';

  @override
  String get histogrammParade => 'Parade';

  @override
  String get entwFormRechteck => 'Rectangle';

  @override
  String get entwFormFarbe => 'Colour';

  @override
  String get entwRechteckHinweis =>
      'Drag out a rectangle. Rotation and soft edge are set below.';

  @override
  String get entwFarbauswahlHinweis =>
      'Tap a colour in the photo. Everything close enough to it is selected – lighter and darker too, because colour counts for more than brightness.';

  @override
  String entwFarbeAufgenommen(int rot, int gruen, int blau) {
    return 'R $rot · G $gruen · B $blau';
  }

  @override
  String get entwToleranz => 'Tolerance';

  @override
  String get vergleichTitel => 'Compare two photos';

  @override
  String get vergleichNebeneinander => 'Side by side';

  @override
  String get vergleichUebereinander => 'Stacked';

  @override
  String get vergleichKoppeln => 'Link views';

  @override
  String get vergleichEntkoppeln => 'Unlink views';

  @override
  String get vergleichZuruecksetzen => 'Reset zoom';

  @override
  String get auswVergleichen => 'Compare the two selected photos';

  @override
  String get auswVariantenBilden => 'Stack selection as versions';

  @override
  String get variantenDialogTitel => 'Choose primary version';

  @override
  String get variantenDialogText =>
      'The primary version remains visible in overviews. Every selected version is preserved in full.';

  @override
  String get variantenSchonGestapelt =>
      'At least one photo already belongs to a stack. Break it up first.';

  @override
  String variantenGebildet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl versions stacked',
      two: '2 versions stacked',
    );
    return '$_temp0';
  }

  @override
  String get listeOhneKamera => 'No camera information';

  @override
  String get zeitleisteGroesser => 'Larger tiles';

  @override
  String get zeitleisteKleiner => 'Smaller tiles – more months at once';

  @override
  String get zeitleisteFormReihen =>
      'Justified rows – every photo in its own shape';

  @override
  String get zeitleisteFormQuadrate => 'Square grid';

  @override
  String get listeSpalten => 'Columns';

  @override
  String get listeSpalteDateiname => 'File name';

  @override
  String get listeSpalteDatum => 'Taken';

  @override
  String get listeSpalteKamera => 'Camera';

  @override
  String get listeSpalteObjektiv => 'Lens';

  @override
  String get listeSpalteBelichtung => 'Exposure';

  @override
  String get listeSpalteBewertung => 'Rating';

  @override
  String get listeSpalteFarbe => 'Colour';

  @override
  String get listeSpalteMasse => 'Dimensions';

  @override
  String get listeSpalteGroesse => 'File size';

  @override
  String get listeSpalteArt => 'Kind';

  @override
  String get listeSpalteOrt => 'Place';

  @override
  String get listeSpalteBreiteAendern => 'Change width';

  @override
  String get ansichtRaster => 'Grid';

  @override
  String get ansichtListe => 'List';

  @override
  String get gruppeMonat => 'By month';

  @override
  String get gruppeTag => 'By day';

  @override
  String get zeitleisteNachTagen => 'Group by day – small days side by side';

  @override
  String get zeitleisteNachMonaten => 'Group by month only';

  @override
  String get zeitleisteOhneEmpfangene =>
      'Hide received – screenshots, messenger images and photos without camera data';

  @override
  String get zeitleisteMitEmpfangenen => 'Show received again';

  @override
  String get zeitleisteEmpfangeneFuerSprung =>
      'Showing received items again so the photo can be seen.';

  @override
  String get tagHeute => 'Today';

  @override
  String get tagGestern => 'Yesterday';

  @override
  String get gruppeKamera => 'By camera';

  @override
  String get gruppeKeine => 'No grouping';

  @override
  String get sortReihenfolge => 'Sort order';

  @override
  String get sortAufnahmeNeu => 'Date taken, newest first';

  @override
  String get sortAufnahmeAlt => 'Date taken, oldest first';

  @override
  String get sortImportNeu => 'Recently added';

  @override
  String get sortName => 'File name, A–Z';

  @override
  String get sortBewertung => 'Rating, best first';

  @override
  String get sortGroesse => 'File size, largest first';

  @override
  String get sortFundreihenfolge => 'Match order';

  @override
  String get bearbGeradeziehen => 'Straighten';

  @override
  String get bearbPerspektive => 'Perspective';

  @override
  String get bearbPerspektiveAnwenden => 'Correct';

  @override
  String get modellLamaTitel => 'Object removal (LaMa)';

  @override
  String get modellLamaText =>
      'Fills a marked area from its surroundings – for dust spots, passers-by or the bin at the edge of the frame. At 208 MB the largest model here; one pass takes about a second.';

  @override
  String get modellLamaLizenz =>
      'Apache 2.0 (Samsung Research), ONNX export by Carve';

  @override
  String get bearbRetusche => 'Remove object';

  @override
  String get aufgLamaModell => 'the LaMa model';

  @override
  String get bearbRetuscheNichtsMarkiert =>
      'Nothing marked – paint over whatever should disappear.';

  @override
  String get bearbRetuscheAnwenden => 'Remove';

  @override
  String get bearbRetuscheZurueck => 'Undo last stroke';

  @override
  String get bearbPinselbreite => 'Brush width';

  @override
  String bearbRetuscheFehler(String fehler) {
    return 'Removal failed: $fehler';
  }

  @override
  String get stammbaumTitel => 'Family tree';

  @override
  String stammbaumTitelVon(String name) {
    return 'Family tree: $name';
  }

  @override
  String get stammbaumElternteilHinzufuegen => 'Add parent';

  @override
  String get stammbaumPartnerHinzufuegen => 'Add partner';

  @override
  String get stammbaumKindHinzufuegen => 'Add child';

  @override
  String get stammbaumInDieMitte => 'Move to centre';

  @override
  String get stammbaumLebensdaten => 'Life dates …';

  @override
  String get stammbaumFotosZeigen => 'Photos of this person';

  @override
  String get stammbaumVerbindungEntfernen => 'Remove connection';

  @override
  String stammbaumVerbindungEntfernenFrage(String eine, String andere) {
    return 'The relationship between $eine and $andere will be removed. Both people and their photos stay.';
  }

  @override
  String get stammbaumFehlerSelbst =>
      'A person cannot be related to themselves.';

  @override
  String get stammbaumFehlerKreis =>
      'That would run in a circle: this person already appears further down the same branch.';

  @override
  String get stammbaumFehlerVorhanden =>
      'This relationship is already recorded.';

  @override
  String stammbaumZuVieleHaushalte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl more households do not fit the picture.',
      one: 'One more household does not fit the picture.',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumLeer =>
      'No relatives recorded for this person yet. Use the buttons at the top right to add parents, a partner or children – either from the people you have already named, or as a new name, even without a single photo.';

  @override
  String get stammbaumPersonFehlt => 'This person no longer exists.';

  @override
  String get stammbaumGeboren => 'Born';

  @override
  String get stammbaumGestorben => 'Died';

  @override
  String get stammbaumUnbekannt => 'unknown';

  @override
  String get stammbaumNurJahrHinweis =>
      'If only the year is known, pick any day within it – only the year is shown anyway.';

  @override
  String get gradSelbst => 'this person';

  @override
  String gradEltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Mother',
      'm': 'Father',
      'other': 'Parent',
    });
    return '$_temp0';
  }

  @override
  String gradGrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Grandmother',
      'm': 'Grandfather',
      'other': 'Grandparent',
    });
    return '$_temp0';
  }

  @override
  String gradUrgrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-grandmother',
      'm': 'Great-grandfather',
      'other': 'Great-grandparent',
    });
    return '$_temp0';
  }

  @override
  String gradUrurgrosseltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-great-grandmother',
      'm': 'Great-great-grandfather',
      'other': 'Great-great-grandparent',
    });
    return '$_temp0';
  }

  @override
  String gradVorfahreN(int stufe) {
    return 'Ancestor, $stufe generations up';
  }

  @override
  String gradKind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Daughter',
      'm': 'Son',
      'other': 'Child',
    });
    return '$_temp0';
  }

  @override
  String gradEnkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Granddaughter',
      'm': 'Grandson',
      'other': 'Grandchild',
    });
    return '$_temp0';
  }

  @override
  String gradUrenkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-granddaughter',
      'm': 'Great-grandson',
      'other': 'Great-grandchild',
    });
    return '$_temp0';
  }

  @override
  String gradUrurenkel(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-great-granddaughter',
      'm': 'Great-great-grandson',
      'other': 'Great-great-grandchild',
    });
    return '$_temp0';
  }

  @override
  String gradNachkommeN(int stufe) {
    return 'Descendant, $stufe generations down';
  }

  @override
  String gradGeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Sister',
      'm': 'Brother',
      'other': 'Sibling',
    });
    return '$_temp0';
  }

  @override
  String gradHalbgeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Half-sister',
      'm': 'Half-brother',
      'other': 'Half-sibling',
    });
    return '$_temp0';
  }

  @override
  String gradNeffeNichte(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Niece',
      'm': 'Nephew',
      'other': 'Sibling’s child',
    });
    return '$_temp0';
  }

  @override
  String gradGrossneffeNichte(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-niece',
      'm': 'Great-nephew',
      'other': 'Sibling’s grandchild',
    });
    return '$_temp0';
  }

  @override
  String gradGeschwisterNachkommeN(int stufe) {
    return 'Descendant of a sibling, $stufe steps down';
  }

  @override
  String gradOnkelTante(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Aunt',
      'm': 'Uncle',
      'other': 'Parent’s sibling',
    });
    return '$_temp0';
  }

  @override
  String gradGrossonkelTante(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Great-aunt',
      'm': 'Great-uncle',
      'other': 'Grandparent’s sibling',
    });
    return '$_temp0';
  }

  @override
  String gradVorfahrengeschwisterN(int stufe) {
    return 'Sibling of an ancestor, $stufe generations up';
  }

  @override
  String gradCousin(String geschlecht, int stufe) {
    String _temp0 = intl.Intl.pluralLogic(
      stufe,
      locale: localeName,
      other: 'Degree-$stufe',
      two: 'Second',
      one: 'First',
    );
    String _temp1 = intl.Intl.selectLogic(geschlecht, {
      'other': '$_temp0 cousin',
    });
    return '$_temp1';
  }

  @override
  String gradEntfernt(int stufe, String bezeichnung) {
    return '$bezeichnung, $stufe times removed';
  }

  @override
  String gradPartner(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Partner',
      'm': 'Partner',
      'other': 'Partner',
    });
    return '$_temp0';
  }

  @override
  String gradSchwager(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Sister-in-law',
      'm': 'Brother-in-law',
      'other': 'Sibling-in-law',
    });
    return '$_temp0';
  }

  @override
  String gradSchwiegereltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Mother-in-law',
      'm': 'Father-in-law',
      'other': 'Parent-in-law',
    });
    return '$_temp0';
  }

  @override
  String gradSchwiegerkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Daughter-in-law',
      'm': 'Son-in-law',
      'other': 'Child-in-law',
    });
    return '$_temp0';
  }

  @override
  String gradStiefeltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stepmother',
      'm': 'Stepfather',
      'other': 'Stepparent',
    });
    return '$_temp0';
  }

  @override
  String gradStiefkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stepdaughter',
      'm': 'Stepson',
      'other': 'Stepchild',
    });
    return '$_temp0';
  }

  @override
  String gradStiefgeschwister(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Stepsister',
      'm': 'Stepbrother',
      'other': 'Stepsibling',
    });
    return '$_temp0';
  }

  @override
  String get gradAngeheiratet => 'related by marriage';

  @override
  String gradUeberWeg(String schritt, String bezug, String name) {
    return '$schritt of $bezug $name';
  }

  @override
  String get gradKeine => 'not related';

  @override
  String get navStammbaum => 'Family tree';

  @override
  String get stammbaumAndereWaehlen => 'Put another person at the centre';

  @override
  String get stammbaumAnsichtBaum => 'Tree';

  @override
  String get stammbaumAnsichtListe => 'Relatives';

  @override
  String stammbaumListeKopf(String name, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people are related to $name – closest relatives first.',
      one: 'One person is related to $name.',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumKeinePersonen =>
      'No people yet. Name a few faces under “People”, or add someone here via “Put another person at the centre”.';

  @override
  String get stammbaumGeschlecht => 'Gender';

  @override
  String get stammbaumGeschlechtWeiblich => 'female';

  @override
  String get stammbaumGeschlechtMaennlich => 'male';

  @override
  String get stammbaumGeschlechtDivers => 'non-binary';

  @override
  String get stammbaumGeschlechtOffen => 'not stated';

  @override
  String get stammbaumGeschlechtHinweis =>
      'Used only for the relationship labels – without it you get “sibling” instead of “sister”.';

  @override
  String get stammbaumAngaben => 'Person details';

  @override
  String get stammbaumAnsichtFaecher => 'Fan';

  @override
  String get stammbaumAnsichtNachfahren => 'Descendants';

  @override
  String get stammbaumKeineVorfahren =>
      'No ancestors recorded for this person yet. The fan shows parents, grandparents and great-grandparents – add a parent at the top right and it fills from the inside out.';

  @override
  String get stammbaumKeineNachfahren =>
      'No children recorded for this person yet. The outline shows all descendants, indented by generation.';

  @override
  String get stammbaumFamilienfotos => 'Photos of this family';

  @override
  String stammbaumFamilienfotosVon(String name) {
    return 'Photos of $name’s family';
  }

  @override
  String get stammbaumGedcomImport => 'Import GEDCOM …';

  @override
  String get gedcomImportTitel => 'The file contains';

  @override
  String gedcomImportGefunden(int personen, int kanten, int ereignisse) {
    return '$personen people, $kanten relationships and $ereignisse events.';
  }

  @override
  String get gedcomImportNeuHinweis =>
      'All of them are created anew. Nothing existing is changed or merged.';

  @override
  String get gedcomImportUebernehmen => 'Import';

  @override
  String gedcomImportFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people imported.',
      one: 'One person imported.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomFehlerTitel => 'File cannot be read';

  @override
  String get gedcomFehlerKeinKopf =>
      'The file does not begin with a GEDCOM header. It is probably not a GEDCOM file.';

  @override
  String gedcomFehlerKodierung(String kodierung) {
    return 'The file is written in $kodierung. That encoding cannot be deciphered reliably, and half-deciphered names would be worse than an honest no. Please export it again as UTF-8 from the program it came from.';
  }

  @override
  String get gedcomFehlerKeinePersonen =>
      'The file does not contain a single person.';

  @override
  String get gedcomBerichtTitel => 'What came up while reading';

  @override
  String get gedcomBerichtSauber => 'Nothing to report.';

  @override
  String gedcomBerichtDoppelte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people may already exist.',
      one: 'One person may already exist.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomBerichtDoppelteHinweis =>
      'Nothing was merged. Who really is the same person is yours to decide, on the people screen.';

  @override
  String gedcomBerichtUngenaueDaten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl dates were given only approximately and were left empty.',
      one: 'One date was given only approximately and was left empty.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtUebersprungen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl entries belong to something this app does not keep.',
      one: 'One entry belongs to something this app does not keep.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtKreise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl relationships would have closed a loop and were left out.',
      one: 'One relationship would have closed a loop and was left out.',
    );
    return '$_temp0';
  }

  @override
  String gedcomBerichtOhneNamen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people had no name in the file.',
      one: 'One person had no name in the file.',
    );
    return '$_temp0';
  }

  @override
  String get gedcomOrtGeburt => 'Place of birth';

  @override
  String get gedcomOrtTod => 'Place of death';

  @override
  String get gedcomOrtTaufe => 'Baptism';

  @override
  String get gedcomOrtBestattung => 'Burial';

  @override
  String get gedcomOhneNamen => 'Unnamed';

  @override
  String get stammbaumZeitleisteOhneDaten =>
      'Nothing on the timeline yet: no date is recorded for anyone in this family.';

  @override
  String get stammbaumAnsichtZeitleiste => 'Timeline';

  @override
  String get zeitleisteOhneDatum => 'no date known';

  @override
  String zeitleisteEreignisse(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl events',
      one: 'one event',
    );
    return '$_temp0';
  }

  @override
  String get stammbaumFamilienstatistik => 'Family statistics';

  @override
  String get famstatAufFotos => 'In the photos';

  @override
  String get famstatAusLebensdaten => 'From the life dates';

  @override
  String get famstatAufnahmenGesamt => 'Photos';

  @override
  String get famstatImBild => 'In the picture';

  @override
  String get famstatZeitraum => 'Period';

  @override
  String famstatOhneBild(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people are in no photo',
      one: 'One person is in no photo',
    );
    return '$_temp0';
  }

  @override
  String get famstatAufnahmenJeJahr => 'Photos per year';

  @override
  String get famstatOftZusammen => 'Often pictured together';

  @override
  String famstatVonBis(String von, String bis) {
    return '$von to $bis';
  }

  @override
  String famstatAlterVonBis(int von, int bis) {
    return 'aged $von to $bis';
  }

  @override
  String famstatInJahren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'across $anzahl years',
      one: 'in one year',
    );
    return '$_temp0';
  }

  @override
  String get famstatFehlendeLebensdaten =>
      'Age at death, age at marriage and age per generation appear once death and marriage dates are entered. Photo Vault does not estimate them.';

  @override
  String get famstatKeineFotos =>
      'Nobody from this family has been recognised in a photo yet.';

  @override
  String get famstatLeer => 'No one is recorded for this family.';

  @override
  String get famstatPersonen => 'People';

  @override
  String get famstatLebensalter => 'Age at death';

  @override
  String get famstatHeiratsalter => 'Age at marriage';

  @override
  String get famstatHaeufigsterName => 'Most common surname';

  @override
  String famstatJahre(String jahre) {
    return '$jahre years';
  }

  @override
  String famstatSpanne(int von, int bis) {
    return '$von to $bis years';
  }

  @override
  String get famstatOhneWert => 'not known';

  @override
  String famstatEingerechnet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people counted',
      one: 'one person counted',
    );
    return '$_temp0';
  }

  @override
  String famstatOhneSterbedatum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people without a date of death are not counted.',
      one: 'One person without a date of death is not counted.',
    );
    return '$_temp0';
  }

  @override
  String get famstatWarumOhneSterbedatum =>
      'Anyone still living has no date of death. Counted as “zero years”, the average would look plausible and be badly wrong.';

  @override
  String famstatOhneGeburtsdatum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl marriages have no date of birth to go with them and are not counted.',
      one:
          'One marriage has no date of birth to go with it and is not counted.',
    );
    return '$_temp0';
  }

  @override
  String get famstatAlterJeGeneration => 'Age at death across the generations';

  @override
  String famstatGeneration(int nummer) {
    return 'Generation $nummer';
  }

  @override
  String famstatGenerationKurz(int nummer) {
    return '$nummer';
  }

  @override
  String get famstatGenerationHinweis =>
      'The first is the oldest one in this family. Generations in which no one has died are missing.';

  @override
  String get famstatKinderzahl => 'Children per person';

  @override
  String get famstatKinderHinweis =>
      'A distribution, not an average: the youngest generation sits at zero because its children are still ahead of it. Only children who are part of this family are counted.';

  @override
  String famstatKinderAchse(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl children',
      one: 'one child',
      zero: 'no children',
    );
    return '$_temp0';
  }

  @override
  String get famstatNachnamen => 'Surnames';

  @override
  String get famstatVornamen => 'Given names';

  @override
  String famstatDiagrammGenerationen(String inhalt) {
    return 'Age at death across the generations: $inhalt';
  }

  @override
  String famstatDiagrammKinder(String inhalt) {
    return 'Children per person: $inhalt';
  }

  @override
  String get erkundenReisen => 'Trips';

  @override
  String get erkundenAktivitaeten => 'Activities';

  @override
  String get gelaendeKarte => 'Map on the landscape';

  @override
  String get kalenderGanzesJahr => 'Whole year';

  @override
  String get einstSchwebeVorschauTitel => 'Play videos on hover';

  @override
  String get einstSchwebeVorschauText =>
      'When the mouse rests on a video or a live photo for a moment, it starts playing right in the tile - muted and looping, until the pointer moves on. Only ever one at a time. Locked items stay still: playing them would mean decrypting them in passing. Switched off, the tiles remain stills.';

  @override
  String get gelaendeStimmung => 'Time of day';

  @override
  String get einstKarteScharfTitel => 'Map at double resolution';

  @override
  String get einstKarteScharfText =>
      'On a display with double pixel density the map fetches four tiles of the next deeper level and places them where one would go: four times the pixels, house numbers and shop names become legible. The price is about two and a half times as many tiles per screen - on a slower machine zooming stutters noticeably. Switched off, the map draws as it did before.';

  @override
  String get routeVergroessern => 'Enlarge the map';

  @override
  String get routeVerkleinern => 'Shrink the map';

  @override
  String get reisenTitel => 'Trips';

  @override
  String get reisenLeer =>
      'No trip yet. Photo Vault does not have you type them in, it recognises them: as soon as enough located photos from far away are together, a suggestion appears here for you to confirm.';

  @override
  String get reisenSuchtNoch => 'Looking for trips …';

  @override
  String get reisenVorschlaege => 'Suggestions';

  @override
  String get reisenBestaetigte => 'Your trips';

  @override
  String get reisenIstEineReise => 'That was a trip';

  @override
  String get reisenKeineReise => 'Not a trip';

  @override
  String get reisenBenennen => 'Name the trip';

  @override
  String get reisenName => 'Name';

  @override
  String get reisenNotiz => 'Note';

  @override
  String get reisenTagesnotiz => 'Note for this day';

  @override
  String reisenTagesnotizTitel(String datum) {
    return '$datum';
  }

  @override
  String get reisenTagesnotizSchreiben => 'Write a note for this day';

  @override
  String get reisenTagesnotizAendern => 'Edit the note for this day';

  @override
  String get reisenUmbenennen => 'Rename';

  @override
  String get reisenLoeschen => 'Remove trip';

  @override
  String reisenLoeschenFrage(String name) {
    return 'Remove “$name”? The photos stay where they are.';
  }

  @override
  String get reisenOhneOrt => 'Unknown parts';

  @override
  String reisenSpanne(String von, String bis) {
    return '$von to $bis';
  }

  @override
  String reisenNaechte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl nights',
      one: 'one night',
    );
    return '$_temp0';
  }

  @override
  String reisenAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl trips',
      one: 'one trip',
      zero: 'no trips',
    );
    return '$_temp0';
  }

  @override
  String ortsbezugOrte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl places',
      one: 'one place',
    );
    return '$_temp0';
  }

  @override
  String ortsbezugWeitere(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl more places',
      one: 'one more place',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenAnzahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl activities',
      one: 'one activity',
      zero: 'no activities',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenMitReise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl on trips',
      one: 'one on a trip',
    );
    return '$_temp0';
  }

  @override
  String aktivitaetenOhneReiseZahl(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl standalone',
      one: 'one standalone',
    );
    return '$_temp0';
  }

  @override
  String reisenAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return '$_temp0';
  }

  @override
  String get reisenOrte => 'Places visited';

  @override
  String get reisenAktualisieren => 'Look again';

  @override
  String get reisenRoute => 'Route';

  @override
  String get reisenKeineRoute => 'Without a located photo there is no route.';

  @override
  String get reisenAlsTitelbild => 'Use as cover';

  @override
  String get reisenTitelbildGesetzt => 'Cover set.';

  @override
  String reisenTag(String datum) {
    return '$datum';
  }

  @override
  String fortschrittLaender(int besucht, int gesamt) {
    return '$besucht of $gesamt countries';
  }

  @override
  String fortschrittRegionen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl regions',
      one: 'one region',
    );
    return '$_temp0';
  }

  @override
  String fortschrittOrte(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl places',
      one: 'one place',
    );
    return '$_temp0';
  }

  @override
  String get fortschrittOhneGeodaten =>
      'Without the GeoNames data no photo can be assigned to a country. It is downloaded under “Tools”.';

  @override
  String fortschrittHinweis(int gesamt) {
    return 'Counted against the $gesamt countries and territories in the GeoNames data – overseas territories included, not just the 195 sovereign states. A curated list of our own would be a second truth beside the one the photos are actually sorted by.';
  }

  @override
  String get weltkarteTitel => 'World map';

  @override
  String get weltkarteEbenen => 'Layers';

  @override
  String get weltkarteLaender => 'Countries';

  @override
  String get weltkarteRegionen => 'Regions';

  @override
  String get weltkarteOrte => 'Places';

  @override
  String get weltkarteKeinOrt => 'The data set knows no place at this spot.';

  @override
  String weltkarteMarkeGesetzt(String name) {
    return '“$name” is marked.';
  }

  @override
  String get weltkarteOeffnen => 'World map';

  @override
  String get laenderTitel => 'Countries';

  @override
  String laenderKopf(int gesamt, int besucht, int teilweise) {
    return '$gesamt countries · $besucht visited · $teilweise partial';
  }

  @override
  String get laenderSuchen => 'Search country or capital';

  @override
  String get laenderFilter => 'Filter by';

  @override
  String get laenderAlle => 'All';

  @override
  String get laenderLegende => 'Key';

  @override
  String get laenderAusFotos => 'Backed by photos';

  @override
  String get laenderNurVonHand => 'Marked by hand';

  @override
  String get laenderVollstaendig => 'Complete';

  @override
  String get laenderTeilweise => 'Partial';

  @override
  String get laenderNichtBesucht => 'Not visited';

  @override
  String get laenderBesucht => 'Visited';

  @override
  String get laenderGeplant => 'Planned';

  @override
  String get laenderVerbleibend => 'Remaining';

  @override
  String laenderRegionen(int besucht, int gesamt) {
    return '$besucht of $gesamt regions';
  }

  @override
  String get laenderOhneRegionen => 'No regions on record';

  @override
  String laenderAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
      zero: 'no photos',
    );
    return '$_temp0';
  }

  @override
  String get laenderNichtsGefunden => 'No country matches your search.';

  @override
  String get laenderMarkeBesucht => 'Mark as visited';

  @override
  String get laenderMarkeGeplant => 'Mark as planned';

  @override
  String get laenderMarkeWeg => 'Remove mark';

  @override
  String get laenderVonHand => 'by hand';

  @override
  String get laenderOhneGeodaten =>
      'Without the GeoNames data set there is no country directory. It is downloaded under “Tools”.';

  @override
  String get laenderHinweisMarke =>
      'What your photos prove appears here on its own. Mark by hand what no photo shows – the trip before your first digital camera, or next year\'s destination.';

  @override
  String get erdteilEU => 'Europe';

  @override
  String get erdteilAS => 'Asia';

  @override
  String get erdteilNA => 'North America';

  @override
  String get erdteilSA => 'South America';

  @override
  String get erdteilAF => 'Africa';

  @override
  String get erdteilOC => 'Oceania';

  @override
  String get erdteilAN => 'Antarctica';

  @override
  String get erdteilUnbekannt => 'No continent';

  @override
  String get werkzGpxTitel => 'Locate photos from a GPX track';

  @override
  String get werkzGpxText =>
      'A recording carries timestamps. That gives photos from cameras without GPS a location too.';

  @override
  String get gpxTitel => 'Locate from GPX or Timeline';

  @override
  String get gpxDateiWaehlen => 'Choose a GPX file or Google Timeline …';

  @override
  String get gpxErklaerung =>
      'Choose a recording: a GPX file, your Google Maps Timeline (JSON from Takeout or exported on the phone) or a route recorded in the phone app. Photo Vault lays your photos\' capture times against the track and fills in the coordinates – only for photos that do not have one yet.';

  @override
  String gpxSpur(int punkte, String von, String bis) {
    return '$punkte points · $von to $bis';
  }

  @override
  String get gpxVersatz => 'Time offset';

  @override
  String get gpxVersatzHinweis =>
      'EXIF writes the capture time without a time zone, GPX writes UTC. The suggestion is the offset at which the most photos fall on the track – it also catches a camera clock that runs wrong.';

  @override
  String gpxTreffer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos get a location.',
      one: 'One photo gets a location.',
      zero: 'No photo falls on the track.',
    );
    return '$_temp0';
  }

  @override
  String get gpxVerorten => 'Locate';

  @override
  String gpxFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos located.',
      one: 'One photo located.',
    );
    return '$_temp0';
  }

  @override
  String get gpxKeineKandidaten =>
      'Every photo within this track\'s time span already has a location.';

  @override
  String get gpxFehlerKeinGpx => 'This is not a GPX file.';

  @override
  String get gpxFehlerOhneZeit =>
      'Not a single point in this track has a timestamp. Without a time nothing can be matched.';

  @override
  String get gpxFehlerLeer => 'The file contains no points at all.';

  @override
  String get gpxFehlerUnlesbar =>
      'The file cannot be read. A GPX file is a text file (UTF-8).';

  @override
  String get stammbaumKeineFamilienfotos =>
      'Nobody from this family has been recognised in a photo yet.';

  @override
  String get stammbaumGedcomExport => 'Export as GEDCOM …';

  @override
  String stammbaumGedcomFertig(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl people exported.',
      one: 'One person exported.',
    );
    return '$_temp0';
  }

  @override
  String gradAdoptiveltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Adoptive mother',
      'm': 'Adoptive father',
      'other': 'Adoptive parent',
    });
    return '$_temp0';
  }

  @override
  String gradPflegeeltern(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Foster mother',
      'm': 'Foster father',
      'other': 'Foster parent',
    });
    return '$_temp0';
  }

  @override
  String gradAdoptivkind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Adopted daughter',
      'm': 'Adopted son',
      'other': 'Adopted child',
    });
    return '$_temp0';
  }

  @override
  String gradPflegekind(String geschlecht) {
    String _temp0 = intl.Intl.selectLogic(geschlecht, {
      'w': 'Foster daughter',
      'm': 'Foster son',
      'other': 'Foster child',
    });
    return '$_temp0';
  }

  @override
  String get stammbaumLeiblich => 'Biological';

  @override
  String get stammbaumAdoptiv => 'Adoptive';

  @override
  String get stammbaumPflege => 'Foster';

  @override
  String get stammbaumAnsichtSanduhr => 'Hourglass';

  @override
  String get stammbaumSeitenlinien => 'Collateral line';

  @override
  String get stammbaumSeitenlinienHinweis =>
      'Siblings beside the person, their children below – this is what makes nephews, nieces and in-laws visible.';

  @override
  String lebenslaufVon(String name) {
    return 'Life story: $name';
  }

  @override
  String get lebenslaufHinzufuegen => 'Add event';

  @override
  String get lebenslaufLeer =>
      'Nothing recorded for this person yet. Birth and death live with the person details; weddings, moves, jobs and everything else go here.';

  @override
  String get lebenslaufGeburt => 'Born';

  @override
  String get lebenslaufTod => 'Died';

  @override
  String get lebenslaufHochzeit => 'Marriage';

  @override
  String get lebenslaufUmzug => 'Move';

  @override
  String get lebenslaufBeruf => 'Work';

  @override
  String get lebenslaufAusbildung => 'Education';

  @override
  String get lebenslaufSonstiges => 'Other';

  @override
  String get lebenslaufOhneDatum => 'no date';

  @override
  String get lebenslaufOrt => 'Place';

  @override
  String get lebenslaufOrtAufKarte => 'Place on the map';

  @override
  String get lebenslaufOrtErkannt =>
      'Found on the map – tap to correct the point.';

  @override
  String get lebenslaufOrtUnbekannt =>
      'This place is not in the gazetteer. Tap the map to set it yourself.';

  @override
  String get lebenslaufOrtEntfernen => 'Remove location';

  @override
  String get lebenslaufOrtOhneVerzeichnis =>
      'Without the gazetteer, places cannot be found automatically. A point can still be set by hand.';

  @override
  String get lebenslaufNotiz => 'Note';

  @override
  String get stammbaumLebenslauf => 'Life story …';

  @override
  String get orteIch => 'This person';

  @override
  String get orteVorfahren => 'Ancestors';

  @override
  String get orteNachkommen => 'Descendants';

  @override
  String get orteSeitenlinie => 'Collateral line';

  @override
  String get orteAngeheiratet => 'By marriage';

  @override
  String get orteEreignisse => 'Life events';

  @override
  String get orteNichtsGewaehlt => 'No group selected.';

  @override
  String get stammbaumFamilienorte => 'Places of this family';

  @override
  String get stammbaumMenue => 'More about this person';

  @override
  String get stammbaumVerbindungsart => 'Kind of connection …';

  @override
  String stammbaumVerbindungsartTitel(String kind, String elternteil) {
    return 'How is $kind connected to $elternteil?';
  }

  @override
  String get stammbaumVerbindungsartHinweis =>
      'Adoptive and foster parents count as parents everywhere – only the term and the dashed line tell them apart.';

  @override
  String get stammbaumNichtsEntfernt => 'That connection was already removed.';

  @override
  String get stammbaumWeitereVerwandte => 'More relatives';

  @override
  String get stammbaumVerwandtenHinzufuegen => 'Add a relative …';

  @override
  String get stammbaumGruppeVorfahren => 'Ancestors';

  @override
  String get stammbaumGruppeNachkommen => 'Descendants';

  @override
  String get stammbaumGruppeSeitenlinie => 'Collateral line';

  @override
  String get stammbaumGruppeAngeheiratet => 'By marriage';

  @override
  String get stammbaumGradGrosselternteil => 'Grandparent';

  @override
  String get stammbaumGradUrgrosselternteil => 'Great-grandparent';

  @override
  String get stammbaumGradEnkelkind => 'Grandchild';

  @override
  String get stammbaumGradUrenkelkind => 'Great-grandchild';

  @override
  String get stammbaumGradGeschwisterkind => 'Sibling';

  @override
  String get stammbaumGradHalbgeschwisterkind => 'Half-sibling';

  @override
  String get stammbaumGradOnkelTante => 'Uncle or aunt';

  @override
  String get stammbaumGradNeffeNichte => 'Nephew or niece';

  @override
  String get stammbaumGradCousin => 'Cousin';

  @override
  String get stammbaumGradSchwiegerelternteil => 'Parent-in-law';

  @override
  String get stammbaumGradSchwiegerkind => 'Child-in-law';

  @override
  String get stammbaumGradSchwager => 'Brother- or sister-in-law';

  @override
  String get stammbaumGradStiefelternteil => 'Step-parent';

  @override
  String get stammbaumGradStiefkind => 'Stepchild';

  @override
  String stammbaumFehltElternteil(String name) {
    return '$name needs a parent first.';
  }

  @override
  String stammbaumFehltGrosselternteil(String name) {
    return '$name needs grandparents first.';
  }

  @override
  String stammbaumFehltKind(String name) {
    return '$name needs a child first.';
  }

  @override
  String stammbaumFehltEnkelkind(String name) {
    return '$name needs a grandchild first.';
  }

  @override
  String stammbaumFehltGeschwister(String name) {
    return '$name needs a sibling first.';
  }

  @override
  String stammbaumFehltOnkelTante(String name) {
    return '$name needs an uncle or aunt first.';
  }

  @override
  String stammbaumFehltPartner(String name) {
    return '$name needs a partner first.';
  }

  @override
  String stammbaumFehltGeschwisterOderPartner(String name) {
    return '$name needs a sibling or a partner first.';
  }

  @override
  String stammbaumUeberWen(String grad) {
    return '$grad – through whom?';
  }

  @override
  String stammbaumErstElternVon(String name) {
    return 'Enter the parents of $name first';
  }

  @override
  String stammbaumVerbindungenVon(String name) {
    return 'Connections of $name …';
  }

  @override
  String stammbaumVerbindungenVonTitel(String name) {
    return 'Connections of $name';
  }

  @override
  String get stammbaumVerbindungenHinweis =>
      'Which connection should be removed? Both people and their photos stay.';

  @override
  String stammbaumKanteElternteil(String art) {
    return 'Parent · $art';
  }

  @override
  String get stammbaumKanteKind => 'Child';

  @override
  String get stammbaumKantePartner => 'Partner';

  @override
  String stammbaumVerwandterEingetragen(String name, String bezeichnung) {
    return '$name has been added – $bezeichnung.';
  }

  @override
  String stammbaumNurEintragbares(String name) {
    return 'Shown is what can be added for $name. Greyed out means an intermediate person is still missing.';
  }

  @override
  String stammbaumFamilienorteVon(String name) {
    return 'Places of $name’s family';
  }

  @override
  String get stammbaumKeineFamilienorte =>
      'No photo from this family has a location.';

  @override
  String get stammbaumZierbaumDrucken => 'Ornamental tree as PDF …';

  @override
  String get stammbaumTafelDrucken => 'Chart as PDF …';

  @override
  String get stammbaumTafelFertig => 'The chart has been written.';

  @override
  String get stammbaumNichtGeschrieben =>
      'The file could not be written there. Choose a different location.';

  @override
  String get aufgWirdErmittelt => 'Working out what is left …';

  @override
  String aufgAbgebrochenBei(int erledigt, int gesamt) {
    return 'Cancelled at $erledigt of $gesamt';
  }

  @override
  String aufgFertigMit(int gesamt) {
    return 'Done – $gesamt processed';
  }

  @override
  String get beendenTitel => 'Still analysing';

  @override
  String get beendenText =>
      'Quitting loses the file currently being worked on; everything already analysed stays. Still running:';

  @override
  String get beendenTrotzdem => 'Quit anyway';

  @override
  String get beendenWeiterlaufen => 'Keep running';

  @override
  String get aufgUebersetzenTitel => 'Translate captions';

  @override
  String get aufgUebersetzenText =>
      'Turns the existing English AI captions into German – without running the captioning model again.';

  @override
  String get aufgUebersetzungsmodell =>
      'the English → German translation model';

  @override
  String get werkzUebersetzeBeschreibungen => 'Translating captions …';

  @override
  String get werkzAlleUebersetzt => 'Every caption has been translated.';

  @override
  String get aufgLaeuftSchon => 'This analysis is already running.';

  @override
  String get infoKiBeschreibungVonHand => 'AI caption, edited by hand';

  @override
  String get infoKiVonHandHinweis =>
      'Survives “All”. Clear the field to have it computed again.';

  @override
  String get infoSpracheDe => 'DE';

  @override
  String get infoSpracheEn => 'EN';

  @override
  String get infoKiPlatzhalterDe => 'Write the German version';

  @override
  String get infoKiPlatzhalterEn => 'Write the English version';

  @override
  String get infoKiAlsBeschreibung => 'Use as description';

  @override
  String get infoKiAlsBeschreibungHinweis =>
      'Copies this version into your own description – only that goes into XMP, export, photo book and backup.';

  @override
  String get infoKiErsetzenTitel => 'Replace your description?';

  @override
  String get infoKiErsetzenText =>
      'This photo already has a description of its own. It will be replaced by the AI description.';

  @override
  String get infoKiErsetzen => 'Replace';

  @override
  String get infoKiBearbeitbar => 'Editable – click in and change it';

  @override
  String duplGefunden(int gruppen, int fotos) {
    return '$gruppen groups with $fotos photos';
  }

  @override
  String get duplNichtsGefunden => 'No groups found';

  @override
  String get duplGruppeIgnorieren => 'Not duplicates';

  @override
  String duplGruppeIgnoriert(int anzahl) {
    return '$anzahl photos will be skipped by the duplicate search from now on.';
  }

  @override
  String duplAusnahmenZahl(int anzahl) {
    return '$anzahl skipped';
  }

  @override
  String get duplAusnahmenTitel => 'Show skipped ones again';

  @override
  String duplAusnahmenFrage(int anzahl) {
    return '$anzahl pairs are excluded from the search. Should all of them be considered again?';
  }

  @override
  String get duplAusnahmenLoeschen => 'Show all again';

  @override
  String get entwNurMitCoreImage =>
      'Sharpening, noise reduction, clarity and vignetting need processing steps that only exist on macOS. Every other slider works fully here.';

  @override
  String get modellOcrTitel => 'Text recognition (PaddleOCR)';

  @override
  String get modellOcrText =>
      'Finds text in photos and reads it – two models, 12.8 MB together. Covers the Latin alphabet including umlauts and ß. Not needed on macOS: Apple\'s Vision framework does it there without a download.';

  @override
  String get modellOcrLizenz => 'Apache 2.0 (PaddleOCR)';

  @override
  String get modellLensfunTitel => 'Lens profiles (Lensfun)';

  @override
  String get modellLensfunText =>
      'Distortion, lateral chromatic aberration and vignetting of more than 1,500 lenses on over 1,000 cameras, for RAW photos in Develop – mainly on Linux and Windows; on the Mac only where Core Image does not know the lens itself. 56 files, 5.2 MB in total. A fixed state of the Lensfun database that is updated together with Photo Vault.';

  @override
  String get modellLensfunLizenz => 'CC BY-SA 3.0 (Lensfun project)';

  @override
  String get aufgOcrModell => 'the text recognition model';

  @override
  String get werkzDatumTitel => 'Read capture date from RAW photos and videos';

  @override
  String get werkzDatumFrageTitel => 'Correct the capture date?';

  @override
  String get werkzDatumFrage =>
      'Photos whose capture date came from the file timestamp will get the real date from the RAW file. They move to the right place in the timeline and calendar, and on disk into the matching month folder.\n\nThe photos themselves are not modified. The run cannot be undone.';

  @override
  String get werkzDatumStarten => 'Correct';

  @override
  String get werkzKorrigiereDatum =>
      'Reading capture data from RAW photos and videos ...';

  @override
  String get werkzKeineRawFotos =>
      'No RAW photographs and no videos in the library.';

  @override
  String get karteGlobusZoomHinweis =>
      'Zooming in further shows no extra detail – the Earth texture is a single image. Tap a pin to switch to the map at that spot.';

  @override
  String get karteHineinzoomen => 'Zoom in';

  @override
  String get karteHerauszoomen => 'Zoom out';

  @override
  String get zoomEinpassen => 'Fit to window';

  @override
  String get karteEreignisseEinblenden => 'Show life events';

  @override
  String get karteEreignisseAusblenden => 'Hide life events';

  @override
  String get karteStandortZeigen => 'My location';

  @override
  String get karteStandortNichtErmittelbar =>
      'Could not determine your location. Check System Settings → Privacy & Security → Location Services to see whether Photo Vault may ask.';

  @override
  String get karteStandortSuche => 'Determining location …';

  @override
  String get karteNurUeberServer =>
      'Map tiles come from your server, which isn\'t providing any right now.';

  @override
  String get gelaendeWanderobjekteNurUeberServer =>
      'Peaks, huts and springs come from your server, which isn\'t providing any right now.';

  @override
  String get weltkarteKlickMarkiert => 'A click marks';

  @override
  String weltkarteMarkeWeggenommen(String name) {
    return '“$name” is no longer marked.';
  }

  @override
  String weltkarteSchonBelegt(String name) {
    return '“$name” is already covered by your photos.';
  }

  @override
  String get weltkarteLegende => 'Where a mark comes from';

  @override
  String get weltkarteLegendeFotos =>
      'Filled, solid outline: evidenced by located photos.';

  @override
  String get weltkarteLegendeHand =>
      'Pale, dotted outline: marked by hand, without a photo.';

  @override
  String get weltkarteLegendeGeplant =>
      'Nearly empty, dashed outline: planned – does not count as visited.';

  @override
  String get weltkarteOhneUmriss =>
      'Small territories such as the Vatican have no outline; they stay a dot.';

  @override
  String ortRegionen(int besucht, int gesamt) {
    return 'Regions · $besucht of $gesamt';
  }

  @override
  String ortOrte(int besucht, int gesamt) {
    return 'Places · $besucht of $gesamt';
  }

  @override
  String ortFotos(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'One photo',
    );
    return '$_temp0';
  }

  @override
  String get ortNichtsHier =>
      'Nothing from here yet – no photo, and the dataset knows no further level below.';

  @override
  String get meldungenTitel => 'Notifications';

  @override
  String get meldungenKeine => 'Nothing to report yet.';

  @override
  String get meldungenGlocke => 'Show notifications';

  @override
  String get meldungSchliessen => 'Dismiss notification';

  @override
  String get meldungenAlleSchliessen => 'Hide all';

  @override
  String get meldungenVerlaufLeeren => 'Clear history';

  @override
  String meldungWiederholt(int anzahl) {
    return '$anzahl×';
  }

  @override
  String get meldungArtHinweis => 'Note';

  @override
  String get meldungArtErfolg => 'Done';

  @override
  String get meldungArtWarnung => 'Warning';

  @override
  String get meldungArtFehler => 'Error';

  @override
  String get aktivitaetenTitel => 'Activities';

  @override
  String get aktivitaetenOeffnen => 'Show activities';

  @override
  String get aktivitaetenVorschlaege => 'Suggestions';

  @override
  String get aktivitaetenBestaetigte => 'On trips';

  @override
  String get aktivitaetenOhneReise => 'On their own';

  @override
  String get aktivitaetenLeer =>
      'No activity yet. Hikes, bike rides and outings are detected from a day\'s photos – a handful of located pictures spanning at least three quarters of an hour are needed.';

  @override
  String get aktivitaetenSuchtNoch => 'Looking for outings …';

  @override
  String get aktivitaetenBenennen => 'Name activity';

  @override
  String get aktivitaetenUmbenennen => 'Rename';

  @override
  String get aktivitaetenName => 'Name';

  @override
  String get aktivitaetenLoeschen => 'Delete activity';

  @override
  String aktivitaetenLoeschenFrage(String name) {
    return 'Remove “$name” from the list? The photos stay where they are.';
  }

  @override
  String get aktivitaetenNotiz => 'Note';

  @override
  String get aktivitaetenArtAendern => 'Change type';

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
      other: '$anzahl photos',
      one: 'One photo',
    );
    return '$_temp0';
  }

  @override
  String get aktivitaetenOhneOrt => 'Out and about';

  @override
  String aktivitaetenZuReise(String reise) {
    return 'Part of: $reise';
  }

  @override
  String get aktivitaetenKeineRoute => 'Too few located photos for a route.';

  @override
  String get aktivitaetenInDieserReise => 'Outings';

  @override
  String get reiseartReise => 'Trip';

  @override
  String get reisenZusammenfuehren => 'Merge';

  @override
  String get reisenZusammenfuehrenAllein =>
      'There is no second trip to merge this one with.';

  @override
  String reisenZusammenfuehrenTitel(String name) {
    return 'Add to “$name”';
  }

  @override
  String reisenZusammenfuehrenHinweis(String name) {
    return 'The selected trips are absorbed into “$name”: photos, outings, tracks and daily notes come along, and the selected names disappear.';
  }

  @override
  String reisenZusammengefuehrt(String name, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl trips were',
      one: 'One trip was',
    );
    return '$_temp0 merged into “$name”.';
  }

  @override
  String get reiseartUnternehmung => 'Deployment';

  @override
  String get reiseartGeschaeftlich => 'Business';

  @override
  String get reiseartBesuch => 'Visit';

  @override
  String get reiseartSonstiges => 'Other';

  @override
  String get reisenArtAendern => 'Kind of trip';

  @override
  String get reisenAktivitaetAnlegen => 'Add outing';

  @override
  String get reisenOhneAktivitaeten =>
      'None yet – “Add outing” turns the whole trip, or a stretch of it, into one.';

  @override
  String get reisenAktivitaetLeer =>
      'No photo of this trip falls in that period.';

  @override
  String reisenAktivitaetAngelegt(String name, int anzahl) {
    return 'Outing “$name” created with $anzahl photos.';
  }

  @override
  String aktivitaetenAngelegt(String name) {
    return '“$name” recorded.';
  }

  @override
  String aktivitaetenEntfernt(String name) {
    return '“$name” removed.';
  }

  @override
  String get aufnahmenWahlTitelAktivitaet => 'Photos of this activity';

  @override
  String get aufnahmenWahlTitelReise => 'Photos of this journey';

  @override
  String aufnahmenWahlZeitraum(String von, String bis) {
    return 'Period ($von – $bis)';
  }

  @override
  String get aufnahmenWahlAlle => 'All photos';

  @override
  String aufnahmenWahlGewaehlt(num anzahl) {
    final intl.NumberFormat anzahlNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString photos selected',
      one: '1 photo selected',
      zero: 'nothing selected',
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
      other: '$anzahlString of them outside this view',
      one: '1 of them outside this view',
    );
    return '$_temp0';
  }

  @override
  String get aufnahmenWahlLeer =>
      'There is no photo in this period. Use “All photos” to pick one from outside it.';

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
      other: '$dazuString photos added',
      one: '1 photo added',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      weg,
      locale: localeName,
      other: ', $wegString removed',
      one: ', 1 removed',
      zero: '',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get aufnahmenWahlUnveraendert => 'Nothing changed.';

  @override
  String get aktivitaetenArtNeu => 'New type …';

  @override
  String get aktivitaetenArtNeuFrage => 'What should the type be called?';

  @override
  String get aktArtSpaziergang => 'Walk';

  @override
  String get aktArtWanderung => 'Hike';

  @override
  String get aktArtRadtour => 'Bike ride';

  @override
  String get aktArtAusflug => 'Outing';

  @override
  String get aktArtBesichtigung => 'Sightseeing';

  @override
  String get aktArtBootsfahrt => 'Boat trip';

  @override
  String get aktArtSonstiges => 'Other';

  @override
  String get aktivitaetenIstEine => 'Yes, an outing';

  @override
  String get aktivitaetenKeine => 'Not an outing';

  @override
  String get spurHinzufuegen => 'Add GPX track';

  @override
  String get spurEntfernen => 'Remove track';

  @override
  String get spurEntferntMeldung => 'Track removed.';

  @override
  String spurHinzugefuegtMeldung(String name, String km) {
    return 'Track “$name” added: $km km.';
  }

  @override
  String get spurTitel => 'Recorded track';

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
    return '$km km · no elevation data';
  }

  @override
  String spurPunkte(int anzahl) {
    return '$anzahl points';
  }

  @override
  String get spurHoehenprofil => 'Elevation profile';

  @override
  String get spurOhneHoehen =>
      'This file carries no elevations – without them there is no profile.';

  @override
  String spurProfilBeschreibung(String km, int tief, int hoch, int auf) {
    return 'Elevation profile over $km km, from $tief to $hoch metres, $auf metres of ascent.';
  }

  @override
  String get spurSchonDa => 'This activity already has a track.';

  @override
  String get flugVideo => 'Export as video';

  @override
  String flugVideoFertig(String datei) {
    return 'Video saved: $datei';
  }

  @override
  String get flugVideoAbgebrochen => 'Export cancelled';

  @override
  String get flugVideoKeinWerkzeug =>
      'Video export is unavailable – the video encoder is missing. macOS provides it, Linux and Windows ship it in the package; if you see this, the installation is incomplete.';

  @override
  String flugVideoFehler(String grund) {
    return 'Video export failed: $grund';
  }

  @override
  String get gelaendeOeffnen => 'Show terrain';

  @override
  String get karteLuftbild => 'Aerial imagery';

  @override
  String get einstKiTagsZurueck => 'Take back AI tags';

  @override
  String get einstKiTagsZurueckText => 'Counting …';

  @override
  String einstKiTagsZurueckAnzahl(int anzahl) {
    return '$anzahl assigned by image recognition – hand-made ones stay';
  }

  @override
  String einstKiTagsZurueckFrage(int anzahl) {
    return '$anzahl tags from image recognition will be removed. Tags you set yourself stay untouched. Image recognition will then assign them again under the new rule.';
  }

  @override
  String get einstKiTagsZurueckJetzt => 'Take back';

  @override
  String einstKiTagsZurueckFertig(int anzahl) {
    return '$anzahl tags taken back.';
  }

  @override
  String papierkorbAusgewaehlt(int anzahl) {
    return '$anzahl selected';
  }

  @override
  String get papierkorbHinweis =>
      'Tap the arrow on a photo to restore it. Press and hold to select several.';

  @override
  String aktivitaetenWeitere(int anzahl) {
    return '+$anzahl more';
  }

  @override
  String get einstVorladenTitel => 'Preload map areas';

  @override
  String get einstVorladenText =>
      'Fetches the tiles for your own photo areas to disk – the map then needs no network there';

  @override
  String get einstVorladenKeineOrte => 'There are no located photos yet.';

  @override
  String get einstVorladenBegrenzt =>
      'The finest zoom levels are left out – they would be too many tiles for the donated map servers. They load from the network when viewed.';

  @override
  String einstVorladenFrage(int gebiete, int kacheln, int mb) {
    return '$gebiete areas, $kacheln tiles, about $mb MB. This takes a while and keeps running as long as settings stay open.';
  }

  @override
  String get einstVorladenStarten => 'Preload';

  @override
  String einstVorladenStand(int fertig, int gesamt) {
    return '$fertig of $gesamt';
  }

  @override
  String einstVorladenFertig(int geladen, int fehler) {
    return '$geladen tiles loaded, $fehler unreachable.';
  }

  @override
  String get mitschnittTitel => 'Tile log';

  @override
  String get mitschnittErklaerung =>
      'Records what the network really returns for every map tile: status code, exception, duration, and whether the server keeps the connection open. Tiles served from the map cache never appear here – they never reach the network.';

  @override
  String get mitschnittStarten => 'Start recording';

  @override
  String get mitschnittAnhalten => 'Stop';

  @override
  String get mitschnittLeeren => 'Clear';

  @override
  String get mitschnittLaeuft =>
      'Recording. Open the map now and keep zooming until the grey tiles show up.';

  @override
  String get mitschnittAus => 'Stopped.';

  @override
  String get mitschnittNochNichts => 'Nothing recorded yet.';

  @override
  String get mitschnittVerbJeAbruf => 'Connections per request';

  @override
  String get mitschnittAbrufeJeKachel => 'Requests per tile';

  @override
  String get mitschnittAbrufe => 'Requests';

  @override
  String get mitschnittVerbindungen => 'Connections';

  @override
  String get mitschnittKacheln => 'distinct tiles';

  @override
  String get mitschnittGeglueckt => 'succeeded';

  @override
  String get mitschnittFehlgeschlagen => 'failed';

  @override
  String get mitschnittAbgebrochen => 'cancelled';

  @override
  String get mitschnittWiederholte => 'fetched more than once';

  @override
  String get mitschnittOhneDauer => 'server closed the connection';

  @override
  String get mitschnittStatusTitel => 'Status codes';

  @override
  String get mitschnittFehlerTitel => 'Errors';

  @override
  String get mitschnittLetzteTitel => 'Most recent requests';

  @override
  String get mitschnittKopieren => 'Copy report';

  @override
  String get mitschnittKopiert => 'The report is on the clipboard.';

  @override
  String get einstMitschnittTitel => 'Tile log';

  @override
  String get einstMitschnittText =>
      'Record what actually happens while the map loads.';

  @override
  String mitschnittDauer(int ms, int max) {
    return 'Average $ms ms, longest $max ms';
  }

  @override
  String mitschnittDaten(String mb) {
    return '$mb MB downloaded';
  }

  @override
  String mitschnittVerworfen(int anzahl) {
    return '$anzahl older entries were dropped at the limit.';
  }

  @override
  String mitschnittMalGeholt(int anzahl) {
    return '${anzahl}x';
  }

  @override
  String get aufgTitel => 'Jobs';

  @override
  String get aufgModusAlle => 'All';

  @override
  String get aufgErstellen => 'Create job';

  @override
  String get aufgErstellenText =>
      'Queue several jobs at once. They run one after another - how many run side by side is set under \"Manage concurrency\".';

  @override
  String get aufgEinreihen => 'Queue';

  @override
  String get aufgGleichzeitigTitel => 'Manage concurrency';

  @override
  String get aufgGleichzeitigText =>
      'How many compute-heavy jobs may run side by side. Each keeps an AI model in memory and reads the same photographs off the disk again - more is not always faster. Jobs without a model start straight away regardless.';

  @override
  String get aufgDatumText =>
      'Reads the capture date back out of RAW files and videos and moves them to the right place on the timeline. Rewrites data and moves files - hence the confirmation.';

  @override
  String get aufgAblageTitel => 'Sort storage by date';

  @override
  String get aufgAblageText =>
      'Moves photos into the folder of the month they were taken if they are not there, and puts stray .xmp sidecars back next to their photo. Changes no date – only the location on disk. Moves files, hence the confirmation.';

  @override
  String get werkzOrdneAblage => 'Sorting the storage ...';

  @override
  String get werkzAblageStimmt => 'Every item sits in the folder of its date.';

  @override
  String werkzAblageBilanz(int verschoben, int gesamt) {
    return '$verschoben of $gesamt moved';
  }

  @override
  String get werkzAblageFrageTitel => 'Sort the storage?';

  @override
  String get werkzAblageFrage =>
      'Items whose folder does not match their capture date are moved into the right month folder. The capture dates themselves stay untouched. Nothing visible changes inside the app - but the library\'s folder structure on disk does.';

  @override
  String get werkzAblageStarten => 'Sort storage';

  @override
  String aufgOffeneFotos(int anzahl) {
    return '$anzahl photographs outstanding';
  }

  @override
  String aufgEingereiht(int anzahl) {
    return '$anzahl jobs queued.';
  }

  @override
  String get werkzZuAufgabenText =>
      'Faces, thumbnails, text recognition, places, keywords and everything else that starts a pass over the library. They live there and nowhere else.';

  @override
  String get aufgVorschauTitel => 'Generate thumbnails';

  @override
  String get sperreTitel => 'This library is already open';

  @override
  String get sperreText =>
      'Another Photo Vault window is working with the same data right now. Two windows on one library show different states and run background tasks twice.\n\nNothing is broken – this library simply will not be opened a second time.';

  @override
  String get sperreOrt => 'Location';

  @override
  String get sperreErneut => 'Try again';

  @override
  String get sperreNochBelegt => 'It is still open.';

  @override
  String get sperreAndere => 'Open another library';

  @override
  String get sperreBeenden => 'Quit Photo Vault';

  @override
  String get sperreAuswahlTitel => 'Open another library';

  @override
  String get sperreAuswahlLeer => 'No other library is listed.';

  @override
  String get personVorschlag => 'Suggested by recognition';

  @override
  String get personSuchenOderAnlegen => 'Search for a person or add a new one';

  @override
  String get allgLeeren => 'Clear';

  @override
  String get personNochKeine =>
      'There is no person yet. Type a name to add the first one.';

  @override
  String personKeinTreffer(String suche) {
    return 'No person is called “$suche”. The button adds them.';
  }

  @override
  String personAnlegenAktion(String name) {
    return 'Add “$name”';
  }

  @override
  String get viewerGesichtAufziehen => 'Add a missing face – drag a frame';

  @override
  String get viewerGesichtAufziehenEnde => 'Stop adding';

  @override
  String viewerBeiseitegelegteZeigen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Show $anzahl ignored faces',
      one: 'Show ignored face',
    );
    return '$_temp0';
  }

  @override
  String get viewerBeiseitegelegteVerbergen => 'Hide ignored faces';

  @override
  String get viewerGesichtNachtragen => 'Name the added face';

  @override
  String get viewerRahmenZuKlein =>
      'That frame is too small. Drag a box around the face.';

  @override
  String get viewerRahmenNichtLesbar =>
      'The photograph could not be read – no face was added.';

  @override
  String get viewerAufziehenHinweis => 'Drag a frame around the missing face.';

  @override
  String get karteEigene => 'Custom map';

  @override
  String get eigeneOrte => 'Your places';

  @override
  String get eigeneOrteLeer =>
      'No places yet. Right-click or long-press the map to add one.';

  @override
  String get eigenerOrtNeu => 'Add a place here';

  @override
  String get eigenerOrtBearbeiten => 'Edit place';

  @override
  String get eigenerOrtName => 'Name, such as “Home” or “Daycare”';

  @override
  String eigenerOrtRadius(String radius) {
    return 'Radius: $radius';
  }

  @override
  String get eigenerOrtPrivatzone => 'Private zone';

  @override
  String get eigenerOrtPrivatzoneHinweis =>
      'Anyone who receives photos from inside this circle – export, sharing, share link, shared album, partner – gets them without location, even with “Include location” on.';

  @override
  String get eigenerOrtZuhause => 'My home';

  @override
  String get eigenerOrtZuhauseHinweis =>
      'Trip detection measures from here instead of guessing your home from the photos.';

  @override
  String get eigenerOrtLoeschen => 'Delete place';

  @override
  String eigenerOrtGeloescht(String name) {
    return 'Deleted “$name”';
  }

  @override
  String get eigenerOrtFotos => 'Show photos inside';

  @override
  String get eigenerOrtImInfo => 'Your place';

  @override
  String get einstEigeneKarteTitel => 'Custom map source';

  @override
  String get einstEigeneKarteText =>
      'The bundled maps stop early: OpenStreetMap serves real tiles up to level 19, OpenTopoMap up to 17. If you need house numbers, building outlines or aerial imagery, enter your own source here. It then appears as a fourth entry in the map menu.';

  @override
  String einstEigeneKarteAktiv(String name) {
    return '$name is set up';
  }

  @override
  String get einstEigeneKarteOhne => 'No custom source set up';

  @override
  String get einstEigeneKarteVorlage => 'Use a template';

  @override
  String einstEigeneKarteVorlageGemessen(String stufe) {
    return 'up to level $stufe, measured';
  }

  @override
  String einstEigeneKarteVorlageLautAnbieter(String stufe) {
    return 'up to level $stufe, per the provider';
  }

  @override
  String get einstEigeneKarteName => 'Name';

  @override
  String get einstEigeneKarteAdresse => 'Tile URL';

  @override
  String einstEigeneKarteAdresseHinweis(String muster) {
    return 'https://…/$muster.png';
  }

  @override
  String get einstEigeneKarteNennung => 'Attribution';

  @override
  String get einstEigeneKarteNennungHinweis =>
      '© provider, © OpenStreetMap contributors';

  @override
  String get einstEigeneKarteStufe => 'Highest zoom level';

  @override
  String einstEigeneKarteSchluesselHinweis(String marke) {
    return 'The key belongs in the URL – replace $marke with your own.';
  }

  @override
  String einstEigeneKarteWoher(String quelle) {
    return 'Keys are available at $quelle';
  }

  @override
  String get einstEigeneKarteSitzung => 'Get Google session';

  @override
  String get einstEigeneKarteSitzungText =>
      'Google only serves tiles once a session token exists. Put your key into the URL and fetch one here; it lasts about two weeks.';

  @override
  String get einstEigeneKarteSitzungOk =>
      'Session fetched and inserted into the URL';

  @override
  String einstEigeneKarteSitzungFehler(String fehler) {
    return 'Google returned no session: $fehler';
  }

  @override
  String get einstEigeneKarteSitzungOhneSchluessel =>
      'The URL still has no key in it';

  @override
  String get einstEigeneKarteEntfernen => 'Remove source';

  @override
  String get einstEigeneKarteGespeichert => 'Custom map source saved';

  @override
  String get einstEigeneKarteEntfernt => 'Custom map source removed';

  @override
  String get einstEigeneKarteFehlerLeer => 'A URL is required';

  @override
  String get einstEigeneKarteFehlerHttp =>
      'The URL must start with http:// or https://';

  @override
  String einstEigeneKarteFehlerPlatzhalter(String teile) {
    return 'The URL is missing $teile';
  }

  @override
  String einstEigeneKarteFehlerUnbekannt(String teile) {
    return 'The URL contains a placeholder in braces that the map does not know – only $teile are allowed';
  }

  @override
  String get einstEigeneKarteFehlerNennung =>
      'Attribution is a licence requirement and must not be empty';

  @override
  String get einstEigeneKarteWarnungTitel =>
      'Before you switch on a third-party map source';

  @override
  String get einstEigeneKarteWarnungUebermittlung =>
      'Every tile is a request to that provider. It reveals which part of the world you are looking at, how far you zoom in and how long you stay. With the bundled maps the other end is a donated server without an account – here it is a key issued to you.';

  @override
  String get einstEigeneKarteWarnungOffline =>
      'Tiles you have looked at stay on disk and remain available without a network; pre-loading whole areas works for this source too. Without pre-loading, anything you have never looked at stays grey when offline.';

  @override
  String get einstEigeneKarteWarnungBedingungen =>
      'How far a provider permits caching is set out in its terms – some allow it for a limited time, some not at all, and Google explicitly forbids offline use. That is exactly what this app does: keep tiles and show them again without a network. Whether that is permitted for your provider is not something the app can decide for you.';

  @override
  String get einstEigeneKarteWarnungAnnehmen => 'Understood, switch on';

  @override
  String get einstEigeneKarteFehlerSchluessel =>
      'The URL still contains the template\'s placeholder – put your own key there';

  @override
  String get aufnahmenHinzufuegen => 'Add photos';

  @override
  String get aufnahmenAusAktivitaetEntfernen => 'Remove from activity';

  @override
  String get aufnahmenAusReiseEntfernen => 'Remove from trip';

  @override
  String aufnahmenEntferntAktivitaet(int anzahl) {
    return 'Removed $anzahl photo(s) from the activity';
  }

  @override
  String aufnahmenEntferntReise(int anzahl) {
    return 'Removed $anzahl photo(s) from the trip';
  }

  @override
  String get auswAuswaehlen => 'Select';

  @override
  String get einstKartenquellenTitel => 'Available map sources';

  @override
  String get einstKartenquellenText =>
      'How deep a map goes is up to the provider - beyond that the app only enlarges. The figure in metres is the width of a hundred screen points at mid latitudes; at 300 m you make out streets, at 20 m individual houses.';

  @override
  String get einstKartenquellenMitgeliefert => 'bundled';

  @override
  String get einstKartenquellenVorlage => 'template';

  @override
  String einstKartenquellenTiefe(String stufe, String meter) {
    return 'to level $stufe · about $meter';
  }

  @override
  String get einstKartenquellenGemessen => 'measured';

  @override
  String get einstKartenquellenLautAnbieter => 'per the provider';

  @override
  String get einstKartenquellenSchluessel => 'key required';

  @override
  String get einstKartenquellenHochaufloesend => 'serves double resolution';

  @override
  String get einstKartenquellenSimuliert => 'double resolution is simulated';

  @override
  String get einstKartenquellenKnoepfe =>
      'The button on the right makes a map the default view - for a template without a key it also switches it on. The preload further down then fills the cache for exactly that map.';

  @override
  String get einstKartenquellenSeite => 'Open the provider\'s page';

  @override
  String einstKartenquellenSeiteFehler(String adresse) {
    return 'The page could not be opened: $adresse';
  }

  @override
  String get einstKartenquellenStandard => 'default';

  @override
  String get einstKartenquellenAlsStandard => 'Make default';

  @override
  String get einstKartenquellenAlsStandardHinweis =>
      'Show this map the next time the map view is opened';

  @override
  String einstKartenquellenStandardGesetzt(String name) {
    return '$name will be the default view from the next time the map is opened.';
  }

  @override
  String get einstKartenquellenUebernehmen => 'Use this';

  @override
  String get einstKartenquellenUebernehmenHinweis =>
      'Turn this source on as your own map and make it the default';

  @override
  String einstKartenquellenUebernommen(String name) {
    return '$name is switched on and will be the default view from the next time the map is opened.';
  }

  @override
  String get einstKartenquellenEintragen => 'Fill in';

  @override
  String get einstKartenquellenEintragenHinweis =>
      'Write this template into the form below - the key will still be missing';

  @override
  String einstKartenquellenEingetragen(String name) {
    return '$name is in the form below. Enter your key and save.';
  }

  @override
  String get aufgDatumsherkunftTitel => 'Where capture dates come from';

  @override
  String get aufgDatumsherkunftText =>
      'Looks inside every file for an actual capture date. Where there is none, the date comes from the file system – from the last copy, not from the shutter. Those photos are marked and kept out of memories and bursts. The same pass reads the time-zone offset that every fourth file carries.';

  @override
  String get werkzPruefeDatumsherkunft =>
      'Checking where capture dates come from …';

  @override
  String get werkzAlleDatumGeprueft => 'Every photo has already been checked.';

  @override
  String get infoDatumGeschaetzt => 'Date is a guess – the file carries none';

  @override
  String get infoDatumGeschaetztKurz => 'estimated';

  @override
  String get sucheDatumGeschaetzt => 'Only with an estimated date';

  @override
  String get ortVorschlagTitel => 'Places from neighbours';

  @override
  String get ortVorschlagErklaerung =>
      'These photos carry no place – but the ones taken just before and after do, and they agree. Places taken over are marked as inherited: they are a reasoned guess, not a measurement.';

  @override
  String get ortVorschlagKeine => 'No photo can be placed from its neighbours.';

  @override
  String ortVorschlagAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String ortVorschlagBegruendung(int nachbarn, int minuten) {
    String _temp0 = intl.Intl.pluralLogic(
      nachbarn,
      locale: localeName,
      other: '$nachbarn placed neighbours',
      one: '1 placed neighbour',
    );
    return '$_temp0, at most $minuten minutes away';
  }

  @override
  String ortVorschlagAlleUebernehmen(int n) {
    return 'Take all $n';
  }

  @override
  String get ortVorschlagAlleFrageTitel => 'Take all suggestions?';

  @override
  String ortVorschlagAlleFrage(int gruppen, int aufnahmen) {
    return '$gruppen groups with $aufnahmen photos in total will get the place of their neighbours. The place stays marked as inherited and can be removed individually.';
  }

  @override
  String get ortVorschlagWerkzTitel => 'Inherit places from neighbours';

  @override
  String get ortVorschlagWerkzText =>
      'Photos without a place whose neighbours in time were all at the same spot.';

  @override
  String get infoOrtGeerbt => 'Inherited from neighbouring photos';

  @override
  String get aufgVideobilderTitel => 'Videos: more than one still';

  @override
  String get aufgVideobilderText =>
      'A video used to be analysed from a single still frame. From ten seconds of runtime, up to five frames spread over its length are analysed – for search, tags and faces. The frames are not kept.';

  @override
  String get werkzVideobilder => 'Analysing further stills …';

  @override
  String get werkzAlleVideobilder => 'Every video has already been checked.';

  @override
  String get suchoptIso => 'ISO';

  @override
  String get startFehlerTitel => 'The library could not be opened';

  @override
  String get startFehlerText =>
      'Photo Vault encountered an error during startup. The technical details can help diagnose it.';

  @override
  String get startFehlerErneut => 'Try again';

  @override
  String get befehlspaletteTitel => 'Search and jump';

  @override
  String get befehlspaletteHinweis =>
      'Section, person, album, place, trip or tag';

  @override
  String get befehlspaletteLeer => 'Nothing matching found';

  @override
  String get befehlspalettePraefixe =>
      '@ people · # tags · / albums · > commands';

  @override
  String get befehlspaletteBefehle => 'Commands';

  @override
  String get befehlspaletteSchlagwoerter => 'Tags';

  @override
  String get befehlspaletteLand => 'Country';

  @override
  String get befehlspaletteIntelligent => 'Smart album';

  @override
  String befehlspaletteGeteilt(String name) {
    return 'Shared by $name';
  }

  @override
  String befehlspaletteSatz(String text) {
    return 'Search for “$text” as a sentence';
  }

  @override
  String get kuerzelBefehlspalette =>
      'Search and jump: sections, people, albums, places';

  @override
  String get gesundheitTitel => 'Library health';

  @override
  String get gesundheitWerkzeugText =>
      'Check backups, database, storage and local models together.';

  @override
  String get gesundheitEinleitung =>
      'These checks show whether the library is complete, backed up and ready to work.';

  @override
  String get gesundheitAktualisieren => 'Refresh health';

  @override
  String get gesundheitDatenbank => 'Database';

  @override
  String get gesundheitDatenbankOk => 'SQLite reports no structural errors.';

  @override
  String get gesundheitDatenbankFehler => 'SQLite reported a structural error.';

  @override
  String get gesundheitIntegritaetOeffnen => 'Check all files';

  @override
  String get gesundheitSicherung => 'Automatic backup';

  @override
  String get gesundheitSicherungAus => 'Automatic backup is turned off.';

  @override
  String get gesundheitSicherungNie =>
      'Automatic backup is configured but has never completed successfully.';

  @override
  String gesundheitLetzteSicherung(String datum) {
    return 'Last successful run: $datum';
  }

  @override
  String gesundheitSicherungOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos are waiting for backup.',
      one: '1 photo is waiting for backup.',
      zero: 'All current photos are backed up.',
    );
    return '$_temp0';
  }

  @override
  String get gesundheitSpeicher => 'Storage use';

  @override
  String get gesundheitSpeicherWirdGezaehlt => 'counting …';

  @override
  String gesundheitMedien(int fotos, int videos) {
    return '$fotos photos, $videos videos';
  }

  @override
  String get gesundheitModelle => 'Local features';

  @override
  String gesundheitModelleStand(int bereit, int gesamt) {
    return '$bereit of $gesamt local data and AI features are ready.';
  }

  @override
  String get gesundheitOrteTitel => 'Places to inherit';

  @override
  String gesundheitOrteOffen(int anzahl) {
    return '$anzahl item(s) without a place have a located neighbour close in time.';
  }

  @override
  String get gesundheitOrteAnsehen => 'Review suggestions';

  @override
  String get gesundheitGesichterTitel => 'Faces without a person';

  @override
  String gesundheitGesichterOffen(int anzahl) {
    return '$anzahl detected face(s) belong to nobody yet. Under People they can be assigned in groups.';
  }

  @override
  String get gesundheitGesichterZuordnen => 'Go to People';

  @override
  String get gesundheitDatumTitel => 'Questionable capture dates';

  @override
  String gesundheitDatumOffen(int anzahl) {
    return '$anzahl item(s) carry a timestamp on the full hour – with a real shutter time about two would. The run looks into the file for what is actually there.';
  }

  @override
  String get gesundheitDatumPruefen => 'Check date origin';

  @override
  String get gesundheitVideobilderTitel => 'Videos judged from one frame';

  @override
  String gesundheitVideobilderOffen(int anzahl) {
    return '$anzahl video(s) run longer than ten seconds and are still searched by their first frame alone.';
  }

  @override
  String get gesundheitVideobilderHolen => 'Fetch more frames';

  @override
  String get stufeWiedererkennung => 'Recognition';

  @override
  String get aufgWiedererkennungTitel => 'Who might this be?';

  @override
  String get aufgWiedererkennungText =>
      'Compares unnamed faces with the named people and suggests who might be shown. Nothing is assigned – that stays your decision.';

  @override
  String get werkzWiedererkennung => 'Compare faces';

  @override
  String get werkzAlleVerglichen => 'All faces have already been compared.';

  @override
  String get gesundheitVorschlaegeTitel => 'Recognised faces are waiting';

  @override
  String gesundheitVorschlaegeOffen(int anzahl) {
    return '$anzahl unnamed face(s) resemble a named person closely enough for a suggestion.';
  }

  @override
  String get gesundheitVorschlaegeAnsehen => 'Review suggestions';

  @override
  String get vorschlaegeTitel => 'Who might this be?';

  @override
  String get vorschlaegeEinleitung =>
      'Suggested, not assigned. You see per person what recognition found, and you decide.';

  @override
  String vorschlaegeAnzahl(int anzahl) {
    return '$anzahl suggestion(s)';
  }

  @override
  String get vorschlaegeKeine => 'There are no suggestions at the moment.';

  @override
  String get vorschlaegeBeiseite => 'Include set-aside faces';

  @override
  String get vorschlaegeBeiseiteHinweis =>
      'You set these faces aside once – back then some of today\'s people did not exist yet. This is what recognition finds among them now.';

  @override
  String get vorschlaegeBeiseiteLeer =>
      'Recognition finds nothing among the set-aside faces.';

  @override
  String get vorschlaegeLaufHinweis =>
      'Nothing compared yet. The run \\u201cWho might this be?\\u201d fills this list.';

  @override
  String get gesundheitBeiseiteTitel => 'Set-aside faces, never compared';

  @override
  String gesundheitBeiseiteOffen(int anzahl) {
    return '$anzahl set-aside face(s) have never been compared with your named people – they were set aside before those people existed.';
  }

  @override
  String get gesundheitBeiseiteAnsehen => 'Take a look';

  @override
  String get vorschlaegeJetztVergleichen => 'Compare now';

  @override
  String vorschlaegeBeiseiteNieVerglichen(int anzahl) {
    return '$anzahl set-aside face(s) have never been compared. The pass changes nothing – it only says which of them might belong to a named person.';
  }

  @override
  String get vorschlaegeLaeuft => 'The pass is running …';

  @override
  String get vorschlaegeTermineTitel => 'Events as albums';

  @override
  String get vorschlaegeTermineText =>
      'From the family calendar: events with several photos that have no album yet.';

  @override
  String vorschlaegeTerminFotos(String zeitraum, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$zeitraum · $_temp0';
  }

  @override
  String get vorschlaegeTerminAnlegen => 'Create album';

  @override
  String vorschlaegeTerminAngelegt(String name) {
    return 'Album “$name” created';
  }

  @override
  String get datenschutzExportTitel => 'Privacy export';

  @override
  String get datenschutzExportText =>
      'JPEG up to 2048 pixels without EXIF, GPS or XMP; known faces and detected license plates are obscured locally.';

  @override
  String datenschutzAusgelassen(int anzahl) {
    return '$anzahl item(s) left out: videos and images that cannot be re-rendered cannot be stripped of their metadata.';
  }

  @override
  String wasserzeichenAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items left out',
      one: '1 item left out',
    );
    return '$_temp0: videos and images that cannot be rendered cannot get a watermark.';
  }

  @override
  String privatzoneAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items from a private zone left out',
      one: '1 item from a private zone left out',
    );
    return '$_temp0: the location cannot be removed from videos and images that cannot be rendered.';
  }

  @override
  String exportNurGespeicherteFassung(int anzahl, int kante) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl developed photos were exported in their saved version',
      one: '1 developed photo was exported in its saved version',
    );
    return '$_temp0 (at most $kante px): the development could not be rendered from the original, for example because the original, a mask or the colour table is missing.';
  }

  @override
  String get heikelTitel => 'Look before sharing';

  @override
  String heikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n photos may be sensitive – for example without clothes or children in swimwear. Whoever receives them can pass them on.',
      one:
          '1 photo may be sensitive – for example without clothes or a child in swimwear. Whoever receives it can pass it on.',
    );
    return '$_temp0';
  }

  @override
  String get heikelHinweis =>
      'The check is only a hint and can be wrong. Only “Share anyway” is remembered – you will not be asked about these photos again, in the browser and on the phone either.';

  @override
  String get heikelTrotzdem => 'Share anyway';

  @override
  String get heikelWeglassen => 'Leave out';

  @override
  String get heikelNichtsUebrig =>
      'Without the sensitive photos there is nothing left to share.';

  @override
  String get sicherTeilenTitel => 'Encrypted sharing package';

  @override
  String get sicherTeilenText =>
      'Share originals and file names in one password-protected .pvshare file.';

  @override
  String get sicherTeilenZiel => 'Save sharing package';

  @override
  String get sicherTeilenPassphraseTitel => 'Sharing package passphrase';

  @override
  String get sicherTeilenPassphraseWarnung =>
      'Whoever opens the package needs this passphrase – without it, it cannot be decrypted. Pass it on separately from the package itself.';

  @override
  String get sicherTeilenDateiname => 'PhotoVault-Share.pvshare';

  @override
  String sicherTeilenFertig(String pfad) {
    return 'Encrypted sharing package saved: $pfad';
  }

  @override
  String sicherTeilenFehler(String fehler) {
    return 'Could not create the sharing package: $fehler';
  }

  @override
  String get einstPrivateMetadatenTitel => 'Protect private metadata';

  @override
  String get einstPrivateMetadatenText =>
      'Removes file names, dates, locations, descriptions, tags, and album assignments for newly locked items from the readable database. The values are encrypted with the vault key and restored when the item is permanently unlocked.';

  @override
  String get gesundheitBereinigen => 'Clean temporary files';

  @override
  String gesundheitBereinigt(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Removed $anzahl temporary files ($groesse).',
      one: 'Removed 1 temporary file ($groesse).',
      zero: 'No temporary leftovers found.',
    );
    return '$_temp0';
  }

  @override
  String get sicherTeilenImportTitel => 'Open sharing package';

  @override
  String get sicherTeilenImportText =>
      'Verify, decrypt, and import a password-protected .pvshare file into this library.';

  @override
  String get sicherTeilenImportPassphrase => 'Sharing package passphrase';

  @override
  String sicherTeilenImportFertig(int importiert, int duplikate) {
    return 'Imported $importiert items and skipped $duplikate duplicates.';
  }

  @override
  String sicherTeilenImportFehler(String fehler) {
    return 'Could not open sharing package: $fehler';
  }

  @override
  String get gesundheitModellwechselTitel => 'Update AI results';

  @override
  String gesundheitModellwechselText(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl processing results come from older versions of the models or the analysis.',
      one:
          'One processing result comes from an older version of the model or the analysis.',
    );
    return '$_temp0 Existing results remain visible until you run the corresponding task completely again.';
  }

  @override
  String get gesundheitModellwechselAufgaben => 'Open tasks';

  @override
  String get einstBackupGenerationenTitel => 'Recovery points';

  @override
  String get einstBackupGenerationenText =>
      'Automatic backup retains the seven latest encrypted database states. Originals remain stored only once in the shared encrypted data store.';

  @override
  String get einstBackupWiederherstellungspunktTitel => 'Choose recovery point';

  @override
  String get einstBackupAktuellerStand => 'Current state';

  @override
  String get einstBackupAktuellerStandText =>
      'Restore the latest database state from this backup.';

  @override
  String einstBackupGenerationZeit(String datum) {
    return 'Saved on $datum';
  }

  @override
  String get einstBackupGenerationText =>
      'Database state; encrypted originals are shared between recovery points.';

  @override
  String get sicherTeilenAblaufTitel => 'Limit this share?';

  @override
  String get sicherTeilenAblaufText =>
      'Optionally, Photo Vault refuses this sharing package after a chosen date. The deadline is stored encrypted inside the package; it keeps an honest recipient from importing it later - it does not protect against someone who keeps the package and passphrase and sets their clock back.';

  @override
  String get sicherTeilenAblaufSetzen => 'Choose date';

  @override
  String get sicherTeilenOhneAblauf => 'No expiry';

  @override
  String get sicherTeilenAblaufDatum => 'Choose expiry date';

  @override
  String get sicherTeilenImportAbgelaufen =>
      'This sharing package has expired and was not imported.';

  @override
  String get kontaktblattTitel => 'PDF contact sheet';

  @override
  String get kontaktblattText =>
      'Create a printable overview with thumbnails and capture dates.';

  @override
  String get kontaktblattZiel => 'Save contact sheet';

  @override
  String get kontaktblattDateiname => 'PhotoVault-Contact-Sheet.pdf';

  @override
  String get kontaktblattLeer =>
      'None of the selected items can be rendered for a contact sheet.';

  @override
  String kontaktblattFertig(int enthalten, int ausgelassen) {
    return 'Contact sheet saved: $enthalten items, $ausgelassen skipped.';
  }

  @override
  String kontaktblattFehler(String fehler) {
    return 'Could not create contact sheet: $fehler';
  }

  @override
  String get unerreichbarTitel => 'Library not available';

  @override
  String unerreichbarText(String name) {
    return 'Photo Vault cannot open the library “$name” right now. Is the drive connected?\n\nOn macOS, the folder also has to be granted access once after the switch to the new app identifier. Nothing is changed by this – only the access is renewed.';
  }

  @override
  String get unerreichbarFreigeben => 'Grant access to folder …';

  @override
  String unerreichbarDialog(String name) {
    return 'Choose the folder of the library “$name”';
  }

  @override
  String get unerreichbarStandard => 'Open default library';

  @override
  String get unerreichbarNochImmer => 'The library is still not available.';

  @override
  String get unerreichbarKeineBibliothek =>
      'This folder holds no library (no library.sqlite). Please choose the folder the library is in – not the one above or below it.';

  @override
  String get fruehereTitel => 'Grant access to your previous data';

  @override
  String get fruehereText =>
      'This version of Photo Vault has a new app identifier. Your library, settings and models are still in the folder of the previous version, and the system only grants access to it once you select it.\n\nThe next dialog already shows that folder. Do not click anything in it, just confirm with “Open”. Photo Vault then only renames the folder: nothing is copied and nothing is deleted.';

  @override
  String get fruehereTextAndere =>
      'The data of the previous version is still in the folder below, but Photo Vault is not allowed to read it. Check the access rights of the folder and then try again.';

  @override
  String fruehereFehler(String fehler) {
    return 'That did not work: $fehler';
  }

  @override
  String get fruehereFreigeben => 'Grant access to folder …';

  @override
  String get fruehereDialog => 'Confirm the folder shown with “Open”';

  @override
  String get fruehereAndererOrdner =>
      'That was a different folder. Please do not click anything in the dialog and confirm the folder shown directly with “Open”.';

  @override
  String get fruehereGescheitert =>
      'Access to the folder was granted, but it could not be taken over. The data is unchanged in its previous location.';

  @override
  String get fruehereNeuBeginnen => 'Start without the previous data';

  @override
  String get fruehereNeuFrage => 'Start without the previous data?';

  @override
  String get fruehereNeuText =>
      'Photo Vault then starts with an empty library and will not ask again. The previous data stays unchanged in its old location. You can open a library in it later in the settings under “Libraries” with “Add library…”.';

  @override
  String get fruehereNeuBestaetigen => 'Start over';

  @override
  String get stammbaumAnsichtLebensbaum => 'Tree of life';

  @override
  String get lebensbaumVorfahren => 'Ancestors';

  @override
  String get lebensbaumNachkommen => 'Descendants';

  @override
  String get lebensbaumPaar => 'Couple';

  @override
  String get lebensbaumFamilie => 'Family';

  @override
  String get lebensbaumKeineFamilie =>
      'No relatives have been entered for this person yet. Add parents, siblings, a partner or children at the top right.';

  @override
  String lebensbaumUntertitelFamilie(String name) {
    return 'The family of $name';
  }

  @override
  String get lebensbaumStilPergament => 'Parchment';

  @override
  String get lebensbaumStilLandschaft => 'Landscape';

  @override
  String get lebensbaumStilWappen => 'Heraldic';

  @override
  String get lebensbaumStilGold => 'Gold';

  @override
  String lebensbaumGenerationen(int anzahl) {
    return '$anzahl generations';
  }

  @override
  String lebensbaumFamilieOben(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl generations above',
      one: '1 generation above',
      zero: 'No generation above',
    );
    return '$_temp0';
  }

  @override
  String lebensbaumFamilieUnten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl generations below',
      one: '1 generation below',
      zero: 'No generation below',
    );
    return '$_temp0';
  }

  @override
  String get lebensbaumKreisLinie => 'Direct line only';

  @override
  String get lebensbaumKreisGeschwister => 'With siblings';

  @override
  String get lebensbaumKreisAlle => 'With in-law families';

  @override
  String get stammbaumKreisCousins => 'With cousins';

  @override
  String get stammbaumKreisCousinsZweitenGrades => 'With second cousins';

  @override
  String get stammbaumNachOben => 'Upwards';

  @override
  String get stammbaumNachUnten => 'Downwards';

  @override
  String get stammbaumKreis => 'Circle';

  @override
  String get lebensbaumFamilieNichtsImAusschnitt =>
      'This selection shows no one but the person in the middle. Choose more generations or a wider circle.';

  @override
  String get fotobuchTitel => 'Photo book (PDF)';

  @override
  String get fotobuchText =>
      'Print-ready at 300 dpi, with 1, 2 or 4 photos per page and captions';

  @override
  String get fotobuchAlsPdf => 'As a photo book (PDF)';

  @override
  String get fotobuchDateiname => 'Photo book.pdf';

  @override
  String get fotobuchGestalten => 'Design photo book';

  @override
  String get fotobuchTitelseite => 'Title';

  @override
  String get fotobuchTitelseiteHinweis =>
      'Leave empty for a book without a title page';

  @override
  String get fotobuchFormat => 'Format';

  @override
  String get fotobuchA4Hoch => 'A4 portrait';

  @override
  String get fotobuchA4Quer => 'A4 landscape';

  @override
  String get fotobuchQuadrat => '21 × 21 cm';

  @override
  String get fotobuchJeSeite => 'Photos per page';

  @override
  String get fotobuchUnterschrift => 'Caption';

  @override
  String get fotobuchMitDatum => 'Date';

  @override
  String get fotobuchMitOrt => 'Place';

  @override
  String get fotobuchMitPersonen => 'People';

  @override
  String get fotobuchMitBeschreibung => 'Description';

  @override
  String get fotobuchErstellen => 'Create PDF';

  @override
  String get fotobuchSpeichern => 'Save photo book';

  @override
  String get fotobuchWirdErstellt => 'Creating photo book …';

  @override
  String fotobuchUmfang(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String fotobuchUmJahr(int jahr) {
    final intl.NumberFormat jahrNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String jahrString = jahrNumberFormat.format(jahr);

    return 'around $jahrString';
  }

  @override
  String fotobuchFertig(String datei, int seiten) {
    String _temp0 = intl.Intl.pluralLogic(
      seiten,
      locale: localeName,
      other: '$seiten pages',
      one: '1 page',
    );
    return 'Photo book saved: $datei, $_temp0.';
  }

  @override
  String fotobuchGekuerzt(int anzahl) {
    return 'A photo book holds at most $anzahl photos; the first $anzahl are included.';
  }

  @override
  String fotobuchUebersprungen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items were left out',
      one: '1 item was left out',
    );
    return '$_temp0 (videos, locked or unreadable files).';
  }

  @override
  String get fotobuchKeineFotos =>
      'No photos for a photo book – videos and locked items are left out.';

  @override
  String get fotobuchAbgebrochen => 'Photo book cancelled.';

  @override
  String fotobuchFehler(String fehler) {
    return 'The photo book could not be created: $fehler';
  }

  @override
  String get fotobuchWasserzeichenOhne => 'None';

  @override
  String fotobuchWasserzeichenAusVorgabe(String name) {
    return 'From the preset “$name”';
  }

  @override
  String get fotobuchWasserzeichenEigenes => 'Custom';

  @override
  String get fotobuchWasserzeichenHinweis =>
      'Burned into every photo of the book.';

  @override
  String get suchePlatzhalterTranskript => 'e.g. “birthday”, “Hamburg” …';

  @override
  String get suchoptTypTranskript => 'Spoken words (videos)';

  @override
  String get suchoptNachTranskript => 'Search spoken words in videos';

  @override
  String get suchoptHintTranskript => 'e.g. \"birthday\", \"cake\" …';

  @override
  String get suchePlatzhalterUeberall => 'Name, place, person, tag …';

  @override
  String get suchoptTypUeberall => 'Everywhere';

  @override
  String get suchoptNachUeberall =>
      'Search everywhere – names, descriptions, text in the photo, tags, places and people';

  @override
  String get suchoptHintUeberall => 'e.g. “Anna Rome” …';

  @override
  String get suchoptTranskriptFehlt =>
      'Speech recognition is unavailable – the model is missing (see Settings → AI models).';

  @override
  String get stufeSpracherkennung => 'Speech recognition';

  @override
  String get aufgTranskripteTitel => 'Spoken words in videos';

  @override
  String get aufgTranskripteText =>
      'Listens to what is said in videos and makes it searchable. For long videos, the first half hour.';

  @override
  String get aufgSprachmodell => 'the speech recognition model';

  @override
  String get werkzHoereVideos => 'Listening to videos …';

  @override
  String get werkzKeineVideos => 'No videos found.';

  @override
  String get werkzAlleVideosGehoert =>
      'All videos have already been listened to.';

  @override
  String get modellWhisperTitel => 'Speech recognition – Whisper small';

  @override
  String get modellWhisperText =>
      'Listens to what is spoken in videos and makes it findable through search – in English, German and about 100 other languages. Runs entirely on this computer.';

  @override
  String get modellWhisperLizenz =>
      'Apache-2.0 (base: openai/whisper-small, ONNX port: onnx-community)';

  @override
  String get infoGesprochen => 'Spoken';

  @override
  String get lebensbaumDrucken => 'Tree of life as PDF';

  @override
  String get lebensbaumPortraitsAn => 'Show portraits';

  @override
  String get lebensbaumPortraitsAus => 'Hide portraits';

  @override
  String lebensbaumTitel(String name) {
    return 'The $name family tree';
  }

  @override
  String get lebensbaumTitelOhneName => 'Family tree';

  @override
  String lebensbaumTitelKurz(String name) {
    return 'The $name family';
  }

  @override
  String lebensbaumUntertitelVorfahren(String name) {
    return 'The ancestors of $name';
  }

  @override
  String lebensbaumUntertitelNachkommen(String name) {
    return 'The descendants of $name';
  }

  @override
  String get lebensbaumKeineVorfahren =>
      'No ancestors have been entered for this person yet. The tree of life grows upwards from them – add a parent at the top right.';

  @override
  String get lebensbaumKeineNachkommen =>
      'No children have been entered for this person yet. The tree of life grows upwards from them – add a child at the top right.';

  @override
  String lebensbaumAusgelassen(int anzahl) {
    return '$anzahl more people do not fit in the picture. Show fewer generations, or tap a person further up to move them to the trunk.';
  }

  @override
  String get familientageTitel => 'Family days';

  @override
  String get familientagHeute => 'Today';

  @override
  String get familientagMorgen => 'Tomorrow';

  @override
  String familientagInTagen(int tage) {
    return 'In $tage days';
  }

  @override
  String familientagGeburtstag(String name, int jahre) {
    return '$name turns $jahre';
  }

  @override
  String familientagGeburtstagVerstorben(String name, int jahre) {
    return '$name would have turned $jahre';
  }

  @override
  String familientagTodestag(String name, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$name died $jahre years ago',
      one: '$name died a year ago',
    );
    return '$_temp0';
  }

  @override
  String familientagHochzeitstag(String namen, int jahre) {
    return '$jahre years since $namen married';
  }

  @override
  String get entwLupe => 'Loupe (3×)';

  @override
  String get entwAnsicht => 'View: fit, 100 % or 200 % of the saved image';

  @override
  String get entwAnsichtEinpassen => 'Fit';

  @override
  String get entwAnsicht100 => '100 %';

  @override
  String get entwAnsicht200 => '200 %';

  @override
  String get entwAnsichtHinweis =>
      'Drag to move the detail · Double-click to fit';

  @override
  String get entwAnsichtOhneMasse =>
      'Pixel view unavailable: the image size is unknown';

  @override
  String get diashowAlsVideo => 'Save as video';

  @override
  String get diashowSpeichern => 'Save slideshow as video';

  @override
  String get diashowWirdErstellt => 'Creating video …';

  @override
  String diashowUmfang(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get diashowKeineFotos =>
      'There are no photos here to make a slideshow from – videos and locked items are left out.';

  @override
  String diashowGekuerzt(int anzahl) {
    return 'A slideshow shows at most $anzahl photos; the first $anzahl are included.';
  }

  @override
  String jahresrueckblickTitel(int jahr) {
    return 'Your year $jahr';
  }

  @override
  String get jahresrueckblickUntertitel =>
      'In numbers and pictures – with people, trips and the best photos';

  @override
  String get jahresrueckblickVorjahr => 'Previous year';

  @override
  String get jahresrueckblickFolgejahr => 'Next year';

  @override
  String jahresrueckblickLeer(int jahr) {
    return 'There are no items from $jahr.';
  }

  @override
  String get jahresrueckblickFotos => 'Photos';

  @override
  String get jahresrueckblickVideos => 'Videos';

  @override
  String get jahresrueckblickTage => 'Days with photos';

  @override
  String get jahresrueckblickLaender => 'Countries';

  @override
  String get jahresrueckblickOrte => 'Places';

  @override
  String get jahresrueckblickStaerksterMonat => 'busiest month';

  @override
  String get jahresrueckblickAuswahl => 'The best photos';

  @override
  String get jahresrueckblickPersonen => 'Seen most often';

  @override
  String get jahresrueckblickReisen => 'Trips';

  @override
  String jahresrueckblickAufnahmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String jahresrueckblickUmfang(int fotos, int tage) {
    return '$fotos photos on $tage days';
  }

  @override
  String jahresendeFotos(int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahlString photos',
      one: '1 photo',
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
      other: '$anzahlString videos',
      one: '1 video',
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
      other: '$anzahlString days',
      one: '1 day',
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
      other: '$anzahlString countries',
      one: '1 country',
    );
    return '$_temp0';
  }

  @override
  String get jahresendeText =>
      'With highlights, a year film and the “12 months” collage';

  @override
  String get jahresendeAnsehen => 'View';

  @override
  String jahresendeOeffnen(int jahr) {
    return 'Open the review of $jahr';
  }

  @override
  String jahresendeAusblenden(int jahr) {
    return 'Hide for $jahr';
  }

  @override
  String get jahresrueckblickJetzt =>
      'Just in time for the new year – with highlights, a year film and the “12 months” collage';

  @override
  String get jahresrueckblickHoehepunkte => 'Highlights';

  @override
  String get hoehepunktStaerksterTag => 'Day with the most items';

  @override
  String get hoehepunktTagZeigen => 'Show the items of this day';

  @override
  String get hoehepunktZumErstenMal => 'For the first time in …';

  @override
  String hoehepunktErstmalsOrte(String orte) {
    return 'New places: $orte';
  }

  @override
  String hoehepunktWeitere(String namen, int anzahl) {
    return '$namen and $anzahl more';
  }

  @override
  String hoehepunktVorjahr(int jahr) {
    return 'Compared with $jahr';
  }

  @override
  String hoehepunktVorjahrZahlen(int jahr, String zahlen) {
    return '$jahr: $zahlen';
  }

  @override
  String get hoehepunktPerson => 'Seen most often';

  @override
  String get hoehepunktReise => 'Longest trip';

  @override
  String get jahresfilm => 'Year film';

  @override
  String get jahresfilmTooltip =>
      'Save the year film with one chapter per month as a video';

  @override
  String get jahresfilmUntertitel => 'A year in pictures';

  @override
  String get jahresfilmWirdErstellt => 'Creating the year film …';

  @override
  String get jahrescollage => '12 months';

  @override
  String get jahrescollageTooltip =>
      'Collage with the best photo of each month';

  @override
  String get modellDdcolorTitel => 'Colorize (DDColor)';

  @override
  String get modellDdcolorText =>
      'Adds colour to old black-and-white photos. The model guesses the colours from what is in the picture; sharpness stays that of the original. About 130 MB, one photo takes about a second.';

  @override
  String get modellDdcolorLizenz =>
      'Apache 2.0 (DDColor, Kang et al.), ONNX export by edgetools';

  @override
  String get aufgDdcolorModell => 'the DDColor model';

  @override
  String get bearbKolorieren => 'Colorize';

  @override
  String bearbKolorierenFehler(String grund) {
    return 'Colorizing failed: $grund';
  }

  @override
  String get bearbNegativ => 'Invert negative';

  @override
  String get bearbNegativFarbe => 'Colour';

  @override
  String get bearbNegativSchwarzweiss => 'Black & white';

  @override
  String get bearbNegativMaskeAuto => 'Detect film mask automatically';

  @override
  String get bearbNegativPipette => 'Pick the film mask from the film edge';

  @override
  String get bearbNegativPipetteHinweis => 'Tap the unexposed film edge';

  @override
  String get bearbNegativSchwarz => 'Black';

  @override
  String get bearbNegativWeiss => 'White';

  @override
  String get bearbNegativAnwenden => 'Invert';

  @override
  String bearbNegativFehler(String grund) {
    return 'Inverting the negative failed: $grund';
  }

  @override
  String get bearbRoteAugen => 'Remove red eye';

  @override
  String get bearbRoteAugenHinweis =>
      'Tap a red eye to correct it; tap a circle to remove it.';

  @override
  String get bearbRoteAugenOhneModell =>
      'Without face detection: tap the red eyes.';

  @override
  String get bearbRoteAugenKeinGesicht => 'No face detected: tap the red eyes.';

  @override
  String bearbRoteAugenGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl red eyes corrected.',
      one: '1 red eye corrected.',
      zero: 'No red eyes found in the detected faces.',
    );
    return '$_temp0';
  }

  @override
  String get bearbRoteAugenNichtsRot => 'There is no red eye at this spot.';

  @override
  String get bearbRoteAugenZurueck => 'Undo last spot';

  @override
  String get bearbRoteAugenGroesse => 'Circle size';

  @override
  String get bearbRoteAugenAnwenden => 'Correct';

  @override
  String bearbRoteAugenFehler(String grund) {
    return 'Removing red eye failed: $grund';
  }

  @override
  String auswRueckFavorit(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0 marked as favourite';
  }

  @override
  String auswRueckBewertung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return 'Rating set for $_temp0';
  }

  @override
  String auswRueckFarbe(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return 'Colour label set for $_temp0';
  }

  @override
  String auswRueckSchlagwort(String tag, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '“$tag” added to $_temp0';
  }

  @override
  String auswRueckAlbum(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0 added to the album';
  }

  @override
  String get suchOhnePerson => 'without person';

  @override
  String get suchOhneSchlagwort => 'without tag';

  @override
  String get suchoptPersonenAusschliessen =>
      'Tap once to include a person, twice to exclude them (“without”), a third time to clear.';

  @override
  String get suchoptOhneTagsHint => 'Without these tags …';

  @override
  String get soziogrammTitel => 'Who with whom';

  @override
  String get soziogrammLeer =>
      'No connections yet: two named people need to appear together in at least two photos.';

  @override
  String get soziogrammStaerkste => 'The closest connections';

  @override
  String soziogrammVerbindungenVon(String name) {
    return 'In photos with $name';
  }

  @override
  String soziogrammGemeinsam(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get soziogrammHinweis =>
      'The thicker the line, the more photos together. Tap a person to see their connections, tap a connection to see the shared photos. Shows the thirty people with the most photos.';

  @override
  String get dokumenteTitel => 'IDs and cards';

  @override
  String get dokumenteEinleitung =>
      'Going by the recognised text, these photos show an ID card, a passport, a driving licence or a bank card. In the locked folder they are encrypted and only visible with the PIN. Tap to deselect, double-tap to open the photo.';

  @override
  String get dokumenteKeine =>
      'No ID or card among the photos with recognised text is lying in the open.';

  @override
  String dokumenteSperren(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Lock $anzahl photos',
      one: 'Lock 1 photo',
    );
    return '$_temp0';
  }

  @override
  String get dokumenteVerwerfen => 'Stop suggesting';

  @override
  String dokumenteGesperrt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos are now in the locked folder',
      one: '1 photo is now in the locked folder',
    );
    return '$_temp0';
  }

  @override
  String get dokumentArtReisepass => 'Passport';

  @override
  String get dokumentArtAusweis => 'ID card';

  @override
  String get dokumentArtFuehrerschein => 'Driving licence';

  @override
  String get dokumentArtAufenthaltstitel => 'Residence permit';

  @override
  String get dokumentArtKarte => 'Bank card';

  @override
  String get dokumentGrundPruefzeile => 'Machine-readable zone';

  @override
  String get dokumentGrundKartennummer => 'Card number';

  @override
  String get dokumentGrundSchluesselwort => 'Printed label';

  @override
  String get gesundheitDokumenteTitel => 'IDs are lying in the open';

  @override
  String gesundheitDokumenteOffen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          'Going by their text, $anzahl photos show an ID or a card and are not in the locked folder.',
      one:
          'Going by its text, 1 photo shows an ID or a card and is not in the locked folder.',
    );
    return '$_temp0';
  }

  @override
  String get gesundheitDokumenteAnsehen => 'Review';

  @override
  String get viewerVideobildSichern => 'Save this frame as a photo';

  @override
  String viewerVideobildGesichert(String stelle) {
    return 'Frame at $stelle saved as a photo – with the video\'s date and place';
  }

  @override
  String get viewerVideobildSchonDa =>
      'This exact frame is already saved as a photo.';

  @override
  String get viewerVideobildFehler =>
      'Could not grab a frame from the video at this point.';

  @override
  String get datierungTitel => 'Set dating';

  @override
  String get datierungOhneMonat => 'Month unknown';

  @override
  String get datierungEinleitung =>
      'These photos carry no real capture date – guessed during import or set by a scanner – and look old. Image search estimates the decade from them. A range is given; if it is too wide, the model does not know and there is nothing to apply. The middle of the year is applied, and the date stays marked as estimated.';

  @override
  String get datierungOhneModell =>
      'The estimate needs the image search model (CLIP). You can download it under Settings → AI models.';

  @override
  String get datierungKeine =>
      'None of the photos without a real capture date looks old.';

  @override
  String datierungUm(String jahr) {
    return 'around $jahr';
  }

  @override
  String datierungSpanne(String von, String bis) {
    return '$von to $bis';
  }

  @override
  String datierungUnsicher(String von, String bis) {
    return 'too uncertain ($von to $bis)';
  }

  @override
  String datierungEingegrenzt(String namen) {
    return 'limited by the life dates of $namen';
  }

  @override
  String get datierungUebernehmen => 'Apply';

  @override
  String get datierungIstUebernommen => 'Applied';

  @override
  String datierungAlleUebernehmen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Apply $anzahl estimates',
      one: 'Apply 1 estimate',
    );
    return '$_temp0';
  }

  @override
  String datierungUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Dated $anzahl photos',
      one: 'Dated 1 photo',
    );
    return '$_temp0';
  }

  @override
  String get werkzDatierungText =>
      'Estimates the decade of scanned and undated photos – from image search, without a new model.';

  @override
  String get diashowMusikTitel => 'Add music?';

  @override
  String get diashowMusikText =>
      'A piece of music from disk plays under the slideshow – repeated if it is shorter, otherwise ending with the video, faded out at the end. The track is only written into the video, not added to the library.';

  @override
  String get diashowOhneMusik => 'Without music';

  @override
  String get diashowMusikWaehlen => 'Choose music …';

  @override
  String get erinnerungenTitel => 'Memories';

  @override
  String get erinnerungenUntertitel =>
      'The last two weeks, what you have kept, and the best trips';

  @override
  String get erinnerungenGemerkt => 'Kept';

  @override
  String get erinnerungenLetzteTage => 'The last two weeks';

  @override
  String get erinnerungenKeine =>
      'None of the last fourteen days has photos from earlier years.';

  @override
  String erinnerungenTagVorJahren(String datum, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$jahre years ago',
      one: 'one year ago',
    );
    return '$datum · $_temp0';
  }

  @override
  String get erinnerungenMerken => 'Keep';

  @override
  String get erinnerungenVergessen => 'Stop keeping';

  @override
  String get erinnerungenSchoensteReisen => 'The best trips';

  @override
  String erinnerungenReise(String name, String jahr, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl favourites',
      one: '1 favourite',
    );
    return '$name $jahr · $_temp0';
  }

  @override
  String get karteAusschnittListe => 'Photos in view';

  @override
  String karteImAusschnitt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos in view',
      one: '1 photo in view',
      zero: 'No photos in view',
    );
    return '$_temp0';
  }

  @override
  String get karteAusschnittLeer =>
      'No photos here. The list follows the map once it stops moving.';

  @override
  String get karteAufKarteZeigen => 'Show on map';

  @override
  String karteFilterSuche(String text) {
    return 'Search “$text”';
  }

  @override
  String get karteFilterSuchergebnis => 'Search result';

  @override
  String karteFilterAlbum(String name) {
    return 'Album “$name”';
  }

  @override
  String karteFilterPerson(String name) {
    return 'Photos of $name';
  }

  @override
  String get karteZeitraum => 'Choose time range';

  @override
  String karteZeitraumVonBis(String von, String bis) {
    return '$von – $bis';
  }

  @override
  String karteGefiltert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Filtered: $anzahl photos',
      one: 'Filtered: 1 photo',
      zero: 'Filtered: no photos',
    );
    return '$_temp0';
  }

  @override
  String get karteFilterAufheben => 'Show all photos';

  @override
  String get karteFilterLeer => 'No photo in this selection has a location.';

  @override
  String get bearbKratzerSuchen => 'Find scratches and dust';

  @override
  String get bearbRadieren => 'Eraser: remove from the suggestion';

  @override
  String get bearbKratzerKeine => 'No scratches or dust found.';

  @override
  String bearbKratzerGefunden(int kratzer, int staub) {
    String _temp0 = intl.Intl.pluralLogic(
      kratzer,
      locale: localeName,
      other: '$kratzer scratches',
      one: '1 scratch',
      zero: 'no scratches',
    );
    String _temp1 = intl.Intl.pluralLogic(
      staub,
      locale: localeName,
      other: '$staub dust spots',
      one: '1 dust spot',
      zero: 'no dust',
    );
    return 'Suggestion: $_temp0, $_temp1. Check it, erase anything wrong, then apply.';
  }

  @override
  String get sucheHerkunft => 'Origin';

  @override
  String get sucheHerkunftAlle => 'All';

  @override
  String get sucheHerkunftKamera => 'From a camera';

  @override
  String get sucheHerkunftEmpfangen => 'Received';

  @override
  String get viewerDrittelRaster => 'Rule-of-thirds grid (R)';

  @override
  String get modellKratzerTitel => 'Find scratches (Old Photos)';

  @override
  String get modellKratzerText =>
      'Finds scratches, creases and tears in scanned photos – in the image editor under “Remove object”, filled by LaMa. Without this model the app only looks for long straight lines and dust. 75 MB.';

  @override
  String get modellKratzerLizenz =>
      'MIT (Bringing Old Photos Back to Life, Microsoft), converted to ONNX';

  @override
  String bearbKratzerModellGefunden(int stellen) {
    String _temp0 = intl.Intl.pluralLogic(
      stellen,
      locale: localeName,
      other: '$stellen spots',
      one: '1 spot',
    );
    return 'Scratch model suggestion: $_temp0. Check it, erase anything wrong, then apply.';
  }

  @override
  String aufgNeuSeitLauf(int anzahl) {
    return 'New since the last run: $anzahl';
  }

  @override
  String get aufgAmServer =>
      'This library is connected to a server – this work runs there.';

  @override
  String get nurOhneServer =>
      'Not yet available in a library connected to a server: it changes files, and those live on the server.';

  @override
  String get serverTitel => 'Server';

  @override
  String get einstBeschrServer =>
      'Connect to your own Photo Vault server, move the library there';

  @override
  String get serverErklaerung =>
      'With your own Photo Vault server, the library lives there and this computer works with a copy: changes go to the server, even after a while offline. The server does the analysis; originals arrive when they are needed.';

  @override
  String get serverVerbinden => 'Connect to a server …';

  @override
  String serverVerbundenMit(String ort) {
    return 'Connected to $ort';
  }

  @override
  String serverKontoGeraet(String konto, String geraet) {
    return 'Account $konto · device $geraet';
  }

  @override
  String get serverImHeimnetz => 'Connected via the home network';

  @override
  String get serverVonAussen => 'Connected from outside';

  @override
  String get serverAbgeglichen => 'In sync';

  @override
  String get serverVerbindet => 'Connecting …';

  @override
  String serverOffline(int n) {
    return 'Server unreachable – $n changes waiting';
  }

  @override
  String serverSendet(int n) {
    return '$n changes going to the server';
  }

  @override
  String serverAbgelehnt(int n) {
    return 'The server rejected $n changes; they were undone.';
  }

  @override
  String get serverAbgemeldet =>
      'This device was signed out on the server. Connect again to continue.';

  @override
  String get serverTrennen => 'Disconnect from server …';

  @override
  String get serverTrennenTitel => 'Disconnect from the server?';

  @override
  String get serverTrennenText =>
      'This device signs out of the server. The copy on this computer stays as a library of its own – with everything already downloaded; originals that were never opened are missing from it. Changes still waiting are lost.';

  @override
  String get serverTrennenAktion => 'Disconnect';

  @override
  String get serverGetrennt => 'Disconnected. Photo Vault needs to restart.';

  @override
  String get serverTrennt => 'Disconnecting …';

  @override
  String get serverVerbindenTitel => 'Connect to server';

  @override
  String get serverAdresse => 'Server address';

  @override
  String get serverAdresseHinweis => 'e.g. https://photos.example.com';

  @override
  String get serverName => 'Name';

  @override
  String get serverPasswort => 'Password';

  @override
  String get serverGeraet => 'Name of this device';

  @override
  String get serverAnmelden => 'Sign in';

  @override
  String get serverPasskey => 'Sign in with a passkey';

  @override
  String get serverPasskeyUnbekannt =>
      'This server does not support passkeys yet.';

  @override
  String get serverPasskeySeite =>
      'Signed in. Back to Photo Vault – you can close this window.';

  @override
  String get serverPasskeyAbgebrochen =>
      'Signing in with a passkey was not completed.';

  @override
  String get serverNichtErreichbar => 'No server responds at this address.';

  @override
  String get serverGeradeNichtErreichbar =>
      'The server cannot be reached right now.';

  @override
  String get serverAbzugOhnePlatz =>
      'The server does not have enough free space to copy the library for this device. Please free up space there and try again.';

  @override
  String get serverKeinPhotoVault =>
      'A server responds there, but not a Photo Vault server of a matching version.';

  @override
  String get serverNurHttps =>
      'Unencrypted (http://) only on your own network – please use https:// for an address on the internet.';

  @override
  String get serverAppZuAlt =>
      'The server is newer than this app – please update Photo Vault. Nothing syncs until then.';

  @override
  String get serverZuAlt =>
      'The server is older than this app – please update the server. Nothing syncs until then.';

  @override
  String get serverSicherungTitel => 'Server backup';

  @override
  String get serverSicherungAus =>
      'No backup target is set on the server (PV_SICHERUNG).';

  @override
  String serverSicherungNichtEingerichtet(String ziel) {
    return 'The backup target $ziel is set, but the backup is not set up yet.';
  }

  @override
  String get serverSicherungEinrichten => 'Set up backup …';

  @override
  String get serverSicherungEinrichtenText =>
      'The backup is encrypted with this passphrase. It cannot be restored without it – keep it safe, not on the server. It cannot be changed later.';

  @override
  String get serverSicherungPassphrase => 'Passphrase';

  @override
  String serverSicherungOk(String wann, int neu, String naechste) {
    String _temp0 = intl.Intl.pluralLogic(
      neu,
      locale: localeName,
      other: '$neu new files',
      one: '1 new file',
      zero: 'nothing new',
    );
    return 'Last backup: $wann, $_temp0. Next: $naechste.';
  }

  @override
  String serverSicherungNochNie(String naechste) {
    return 'Not run yet. Next: $naechste.';
  }

  @override
  String get serverSicherungLaeuft => 'The backup is running …';

  @override
  String serverSicherungFehler(String grund) {
    return 'The last backup failed: $grund';
  }

  @override
  String get serverSicherungProbeGescheitert =>
      'The restore test was not successful – part of the backup could not be restored as a test.';

  @override
  String serverSicherungVeraltet(String wann) {
    return 'No successful backup since $wann.';
  }

  @override
  String get serverSicherungVeraltetNie => 'No successful backup since setup.';

  @override
  String get serverSicherungZielFehlt =>
      'The backup target lacks its marker – is the NAS mounted?';

  @override
  String get serverSicherungZielNeu => 'Set up target again …';

  @override
  String get serverSicherungZielNeuText =>
      'Only if the backup target is new or empty. If the NAS is merely not mounted, check that first. Whatever is missing at the target is added on the next run.';

  @override
  String get serverSicherungJetzt => 'Back up now';

  @override
  String get serverSicherungGestartet => 'The backup is running.';

  @override
  String get serverSicherungWarnung =>
      'The server backup needs attention (Settings → Server).';

  @override
  String serverSpeicherStand(String frei, String gesamt) {
    return 'Storage on the server: $frei free of $gesamt';
  }

  @override
  String serverSpeicherKnapp(String frei) {
    return 'The server is running low on storage: $frei left.';
  }

  @override
  String get serverSpeicherVoll =>
      'The server storage is full. It accepts new photos again once space is freed.';

  @override
  String serverKontingentStand(String belegt, String grenze) {
    return 'Your account: $belegt of $grenze used';
  }

  @override
  String serverKontingentVoll(String grenze) {
    return 'Your account has reached its storage limit ($grenze). The server accepts new photos again once space is freed.';
  }

  @override
  String get serverErstesTitel => 'Create the first account';

  @override
  String serverErstesText(String name) {
    return 'This server has no account yet. The first one will be created with the name “$name” and the password you just entered. It becomes the administrator and can add more accounts later.';
  }

  @override
  String serverErstesTextOffen(String name) {
    return 'If the server has no account yet, the first one will be created with the name “$name” and the password you just entered. It becomes the administrator and can add more accounts later. The first account can only be created from the home network.';
  }

  @override
  String get serverNeuerServer => 'New server? Create the first account';

  @override
  String get serverPasswortWiederholen => 'Repeat password';

  @override
  String get serverErstesAnlegen => 'Create account and sign in';

  @override
  String get serverPasswortUngleich => 'The two passwords do not match.';

  @override
  String serverPasswortZuKurz(int n) {
    return 'The password needs at least $n characters.';
  }

  @override
  String get serverNameUngueltig =>
      'The name needs 2 to 40 letters, digits, dots, hyphens or underscores.';

  @override
  String get serverErstesNurHeimnetz =>
      'The first account can only be created from the home network, not through access from outside.';

  @override
  String get serverSchonEingerichtet =>
      'The server already has an account now. Please sign in with it.';

  @override
  String get serverKontenVerwalten => 'Manage accounts …';

  @override
  String get serverKontenTitel => 'Accounts on the server';

  @override
  String get serverKontoAnlegen => 'Add account …';

  @override
  String get serverKontoVerwalter => 'Administrator';

  @override
  String get serverKontoAlsVerwalter => 'May also manage accounts';

  @override
  String serverKontoGeraete(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n devices',
      one: '1 device',
      zero: 'no device',
    );
    return '$_temp0';
  }

  @override
  String serverKontoBelegt(String groesse) {
    return '$groesse used';
  }

  @override
  String serverKontoBelegtVon(String belegt, String grenze) {
    return '$belegt of $grenze used';
  }

  @override
  String get serverKontoMitTotp => 'with TOTP';

  @override
  String get serverKontoOhneTotp => 'without TOTP';

  @override
  String get serverKontoGesperrt => 'locked after failed attempts';

  @override
  String get serverKontoDu => 'your account';

  @override
  String get serverKontoPasswortSetzen => 'Set new password …';

  @override
  String serverKontoPasswortSetzenText(String name) {
    return 'All devices of “$name” will be signed out.';
  }

  @override
  String get serverKontoTotpZuruecksetzen => 'Reset TOTP';

  @override
  String serverKontoTotpZurueckgesetzt(String name) {
    return '“$name” will set up TOTP again at the next sign-in.';
  }

  @override
  String get serverKontoEntsperren => 'Unlock';

  @override
  String get serverKontoEntfernen => 'Remove …';

  @override
  String serverKontoEntfernenTitel(String name) {
    return 'Remove “$name”?';
  }

  @override
  String get serverKontoEntfernenText =>
      'The account and its devices will be removed. The library with all its photos stays on the server: it is set aside, not deleted, and can only be deleted there by hand.';

  @override
  String get serverKontoErledigt => 'Done.';

  @override
  String get serverRechenhilfe => 'Compute for the server';

  @override
  String get serverRechenhilfeText =>
      'While Photo Vault is open here, this computer takes on image analysis, text recognition and image captions for the server – with the models installed here. The results are stored on the server.';

  @override
  String serverRechenhilfeRechnet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n results',
      one: '1 result',
    );
    return 'Computing – $_temp0 delivered';
  }

  @override
  String serverRechenhilfeWartet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n results',
      one: '1 result',
    );
    return 'Waiting for work – $_temp0 delivered';
  }

  @override
  String get serverRechenhilfeKeinModell =>
      'No model is installed here that could help the server.';

  @override
  String get serverRechenhilfeOffline => 'The server cannot be reached.';

  @override
  String get serverRechenhilfeServerZuAlt =>
      'The server cannot do this yet – please update the server.';

  @override
  String serverRechenhilfeAusgelassen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: 'One item',
    );
    return '$_temp0 could not be computed here; the server takes them over.';
  }

  @override
  String get serverFalsch => 'Name, password or code is wrong.';

  @override
  String serverGebremst(int sekunden) {
    return 'Too many failed attempts – please try again in $sekunden seconds.';
  }

  @override
  String get serverCodeTitel => 'Code from the authenticator app';

  @override
  String get serverCodeHinweis => 'Six digits – or one of the recovery codes.';

  @override
  String get serverBestaetigen => 'Confirm';

  @override
  String get serverTotpTitel => 'Set up two-factor sign-in';

  @override
  String get serverTotpText =>
      'Scan this code with an authenticator app – or type in the secret – and then enter the first code.';

  @override
  String get serverCodesTitel => 'Recovery codes';

  @override
  String get serverCodesText =>
      'Each code works once if your phone is missing. Store them safely now – they will not be shown again.';

  @override
  String get serverKopieren => 'Copy';

  @override
  String get serverKopiert => 'Copied to the clipboard.';

  @override
  String get serverWeiter => 'Continue';

  @override
  String get serverWahlTitel => 'Which library should it be?';

  @override
  String get serverServerBib => 'Open the server\'s library here';

  @override
  String serverServerBibText(int n) {
    return '$n items. A copy is created on this computer; originals arrive when they are needed.';
  }

  @override
  String get serverUmziehen => 'Move this library to the server';

  @override
  String serverUmziehenText(int n) {
    return '$n items with all their files. Afterwards this library is the copy of the library on the server. Please change nothing while it runs.';
  }

  @override
  String get serverUmziehenNichtLeer =>
      'Only possible while the server\'s library is empty.';

  @override
  String get serverUmziehenSchonVerbunden =>
      'This library is already connected to a server.';

  @override
  String get serverLaedt => 'Loading the library from the server …';

  @override
  String get serverZiehtUm => 'Moving the library to the server …';

  @override
  String get serverFertigNeustart =>
      'Done. Photo Vault needs to restart and will then open the connected library.';

  @override
  String get serverFehler => 'That did not work';

  @override
  String get stufeVideobilder => 'Video stills';

  @override
  String get werkzAutoVorschlaege =>
      'Accept confident suggestions automatically';

  @override
  String get werkzAutoVorschlaegeText =>
      'Recognised faces at or above this confidence are assigned without asking and marked as such, as are whole groups in which every face points to the same person; uncertain ones remain suggestions.';

  @override
  String werkzAutoVorschlaegeAb(String wert) {
    return 'from $wert';
  }

  @override
  String get serverEigenesKonto => 'My account …';

  @override
  String get serverEigenesKontoTitel => 'My account on the server';

  @override
  String get serverGeraeteTitel => 'Devices';

  @override
  String get serverDiesesGeraet => 'this computer';

  @override
  String serverGeraetZuletzt(String zeit) {
    return 'last seen $zeit';
  }

  @override
  String get serverGeraetAbmelden => 'Sign out';

  @override
  String serverGeraetAbmeldenFrage(String name) {
    return 'Sign out “$name”? The device will have to sign in again.';
  }

  @override
  String get serverPasswortAendern => 'Change password';

  @override
  String get serverKontoLoeschen => 'Delete account …';

  @override
  String get serverKontoLoeschenTitel => 'Delete account';

  @override
  String get serverKontoLoeschenHinweis =>
      'Deletes your account on the server; your library there follows after 30 days.';

  @override
  String serverKontoLoeschenText(String name, int tage) {
    return 'Your account “$name” is deleted right away, and all its devices are signed out. Photo Vault keeps your photos, videos and details on the server aside for $tage more days – the server\'s administrator can back them up during that time – and then deletes them for good. As when disconnecting, the copy on this computer stays as a library of its own; originals that were never opened are missing from it.';
  }

  @override
  String get serverKontoLoeschenName => 'Type the account name to confirm';

  @override
  String get serverKontoLoeschenKnopf => 'Delete account permanently';

  @override
  String get serverKontoLoeschenFalsch => 'Password or code is wrong.';

  @override
  String get serverKontoLoeschenLetzterVerwalter =>
      'This is the last administrator of this server. Create another administrator account first.';

  @override
  String get serverKontoGeloescht =>
      'Account deleted. Photo Vault needs to restart.';

  @override
  String get serverPasswortAlt => 'Current password';

  @override
  String get serverPasswortNeu => 'New password';

  @override
  String get serverTotpCode => 'Code from the authenticator app';

  @override
  String get serverAndereAbmelden => 'Sign out all other devices';

  @override
  String get serverPasswortGeaendert => 'The password has been changed.';

  @override
  String get serverAendern => 'Change';

  @override
  String get serverOidcTitel => 'Sign-in through the provider';

  @override
  String serverOidcVerknuepft(String anbieter) {
    return 'Linked with $anbieter';
  }

  @override
  String get serverOidcNicht =>
      'Not linked – signing in then works with the password only.';

  @override
  String get serverOidcVerknuepfen => 'Link …';

  @override
  String get serverOidcLaeuft =>
      'Sign in with the provider in the browser – Photo Vault is waiting …';

  @override
  String get serverOidcFertig =>
      'Linked. From now on you can also sign in through the provider.';

  @override
  String get serverOidcAbgelehnt =>
      'Not linked – cancelled or declined in the browser.';

  @override
  String get serverOidcZeitUm =>
      'Not linked – no answer came back from the browser.';

  @override
  String get serverOidcVergeben =>
      'This provider account already belongs to another account.';

  @override
  String get serverOidcSeite =>
      'Done – you can close this window and return to Photo Vault.';

  @override
  String get aufnahmedatenTitel => 'Capture dates from file names';

  @override
  String get werkzAufnahmedatenText =>
      'Finds photos whose file name gives a different date than the library – such as “24-11-13 10-48-28.jpg” dated to the day it was copied.';

  @override
  String get aufnahmedatenEinleitung =>
      'For these items the file name gives a different date. The file takes precedence over the name: if it carries a date itself, there is only a suggestion when it says the same. Applying changes only the date in the library; the files stay as they are.';

  @override
  String get aufnahmedatenKeine => 'All capture dates match their file names.';

  @override
  String aufnahmedatenUebernehmen(int n) {
    return 'Apply $n';
  }

  @override
  String aufnahmedatenUebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n capture dates applied',
      one: 'One capture date applied',
    );
    return '$_temp0';
  }

  @override
  String get aufnahmedatenLautName => 'from the file name';

  @override
  String get aufnahmedatenLautDatei => 'from the file and its name';

  @override
  String get aufnahmedatenNurTag => 'day only, stays estimated';

  @override
  String get aufnahmedatenGeschaetzt => 'estimated';

  @override
  String infoNameNennt(String datum) {
    return 'The file name gives $datum';
  }

  @override
  String infoDateiNennt(String datum) {
    return 'File and file name give $datum';
  }

  @override
  String get infoDatumUebernehmen => 'Apply';

  @override
  String backupWartetPassphrase(int tage) {
    String _temp0 = intl.Intl.pluralLogic(
      tage,
      locale: localeName,
      other:
          'The automatic backup is waiting for the passphrase – the last one is $tage days old.',
      one:
          'The automatic backup is waiting for the passphrase – the last one is a day old.',
      zero: 'The automatic backup is due and waiting for the passphrase.',
    );
    return '$_temp0';
  }

  @override
  String get backupWartetPassphraseNie =>
      'The automatic backup is waiting for the passphrase and has never run.';

  @override
  String get backupPassphraseEingeben => 'Enter passphrase';

  @override
  String backupFehlgeschlagenMeldung(String fehler) {
    return 'The automatic backup failed: $fehler';
  }

  @override
  String get backupErledigt => 'Automatic backup done.';

  @override
  String backupDateienFehlen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'The automatic backup ran, but $n files could not be backed up; they will be retried next time.',
      one:
          'The automatic backup ran, but 1 file could not be backed up; it will be retried next time.',
    );
    return '$_temp0';
  }

  @override
  String get duplBehalten => 'Keep';

  @override
  String duplBehaltenEine(String name) {
    return 'Keep “$name” and move the other item to the trash?';
  }

  @override
  String duplBehaltenMehrere(String name, int n) {
    return 'Keep “$name” and move the $n others to the trash?';
  }

  @override
  String duplAufnahmen(int n) {
    return '$n items';
  }

  @override
  String duplNurVonHand(int n) {
    return '$n items · several marked, by hand only';
  }

  @override
  String get duplRegelHinweis =>
      'The outlined photos are kept. “Keep” adds or removes photos, and the group’s button tidies them up. “Move copies to trash” skips groups with several favourites or ratings. Tags, albums and stars of the copies move to the best photo kept.';

  @override
  String duplAuswahlInPapierkorb(int n) {
    return 'Move $n to trash';
  }

  @override
  String get duplAlleBehalten => 'Keep all';

  @override
  String duplAuswahlBehalten(int behalten, int weg) {
    return 'Keep $behalten photos and move $weg to the trash? The kept photos will no longer count as duplicates of each other.';
  }

  @override
  String duplKopienInPapierkorb(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Move $n copies to the trash',
      one: 'Move 1 copy to the trash',
    );
    return '$_temp0';
  }

  @override
  String get backupZielGesperrt =>
      'macOS does not let the automatic backup write to its destination folder. Please choose the destination folder again once in the settings – after that, access is kept across restarts.';

  @override
  String get backupZurEinstellung => 'Open settings';

  @override
  String get serverTokenSpeichernFehler =>
      'The server token could not be stored securely. The connection was not changed.';

  @override
  String get scanTitel => 'Scan workspace';

  @override
  String get scanWerkzeugText =>
      'Detect several paper photos in scans, review and rotate them, then import each one without changing the scan – losslessly from PNG and TIFF.';

  @override
  String get scanText =>
      'Choose flatbed scans. Detected photos are imported only after your review; the source files remain unchanged. PNG, TIFF and BMP scans give a lossless PNG per photo, JPEG scans a high-quality JPEG.';

  @override
  String get scanDateienWaehlen => 'Choose scans';

  @override
  String get scanNochKeine => 'No scans selected yet.';

  @override
  String get scanGanzesBild => 'Use the entire scan';

  @override
  String scanErkannt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos detected',
      one: '1 photo detected',
    );
    return '$_temp0';
  }

  @override
  String scanFotoNummer(int nummer) {
    return 'Photo $nummer';
  }

  @override
  String get scanLinksDrehen => 'Rotate left';

  @override
  String get scanRechtsDrehen => 'Rotate right';

  @override
  String get scanBeschreibung => 'Shared description (optional)';

  @override
  String get scanDatumKeins => 'Set date taken (optional)';

  @override
  String get scanPaarweise => 'Stack fronts and backs in pairs';

  @override
  String get scanPaarweiseText =>
      'Each pair of selected crops is kept as versions; the front remains visible.';

  @override
  String get scanRestaurieren => 'Restore after import';

  @override
  String get scanRestaurierenText =>
      'Adds the new photos to the existing local restoration queue.';

  @override
  String scanImportieren(int anzahl) {
    return 'Import $anzahl crops';
  }

  @override
  String get scanKeineAuswahl => 'Select at least one detected crop.';

  @override
  String get scanUngerade =>
      'An even number must be selected for fronts and backs.';

  @override
  String scanPaarNichtGestapelt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl pairs were missing a side (duplicate or error); the remaining photos were imported but not stacked.',
      one:
          'One pair was missing a side (duplicate or error); the other photo was imported but not stacked.',
    );
    return '$_temp0';
  }

  @override
  String scanFertig(int neu, int duplikate, int fehler) {
    return 'Scan import: $neu new, $duplikate duplicates, $fehler errors.';
  }

  @override
  String scanFehler(String fehler) {
    return 'The scan workspace could not complete the operation: $fehler';
  }

  @override
  String get videobandTitel => 'Split video tapes';

  @override
  String get videobandWerkzeugText =>
      'Split digitised tapes (MiniDV, VHS, Hi8) into their recordings and date each scene – DV losslessly and with the recording time from the tape.';

  @override
  String get videobandText =>
      'Choose a digitised tape. MiniDV and Digital8 carry the recording time in every frame: where it jumps, a new recording begins, and each one gets its date. For VHS, Hi8 and Video8, black frames and hard cuts are searched for; the date comes from the camera\'s on-screen display or from you. The tape file itself stays unchanged.';

  @override
  String get videobandWaehlen => 'Choose tape';

  @override
  String get videobandNochKeins => 'No tape chosen yet.';

  @override
  String get videobandLesen => 'Examining the tape …';

  @override
  String get videobandEinblendungLaeuft => 'Reading on-screen dates …';

  @override
  String videobandSzenen(int anzahl, String dauer) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl scenes',
      one: '1 scene',
    );
    return '$_temp0 · $dauer';
  }

  @override
  String get videobandQuelleBandzeit =>
      'Boundaries from the recording time on the tape (DV).';

  @override
  String get videobandQuelleBild =>
      'Boundaries from black frames and cuts in the picture – please check.';

  @override
  String get videobandVerlustfrei =>
      'The scenes are cut losslessly, without re-encoding.';

  @override
  String get videobandNeuKodiert =>
      'The scenes are re-encoded (H.264): this format can only be cut losslessly at keyframes.';

  @override
  String get videobandBildSuchen => 'Search the picture instead';

  @override
  String get videobandEmpfindlichkeit => 'Sensitivity';

  @override
  String get videobandEmpfindlichkeitGering => 'Low';

  @override
  String get videobandEmpfindlichkeitMittel => 'Medium';

  @override
  String get videobandEmpfindlichkeitHoch => 'High';

  @override
  String get videobandNeuSuchen => 'Search again';

  @override
  String get videobandNeuSuchenText =>
      'Scenes you split or merged by hand are lost.';

  @override
  String videobandSzene(int nummer) {
    return 'Scene $nummer';
  }

  @override
  String get videobandOhneDatum => 'No date';

  @override
  String get videobandAusBand => 'Recording time from the tape';

  @override
  String get videobandAusEinblendung => 'Read from the on-screen display';

  @override
  String get videobandVorgabeGilt => 'Date of the tape';

  @override
  String get videobandDatumSetzen => 'Set date';

  @override
  String get videobandDatumEntfernen => 'Remove date';

  @override
  String get videobandTeilen => 'Split …';

  @override
  String get videobandTeilenTitel => 'Split scene';

  @override
  String get videobandTeilenText => 'Choose the first frame of the new scene.';

  @override
  String get videobandTeilenKnopf => 'Split';

  @override
  String get videobandZusammenlegen => 'Merge with the next scene';

  @override
  String get videobandUebernehmen => 'Create as an item';

  @override
  String get videobandEinblendung => 'Read the date from the on-screen display';

  @override
  String get videobandEinblendungText =>
      'For scenes without a recording time, reads the date the camcorder wrote into the picture.';

  @override
  String get videobandVorgabe => 'Date for scenes without their own';

  @override
  String get videobandVorgabeKeine =>
      'None set – they get the date of the tape, marked as estimated.';

  @override
  String get videobandAblage => 'The tape afterwards';

  @override
  String get videobandAblageArchiv =>
      'Into the archive, with the scenes in an album';

  @override
  String get videobandAblageArchivText =>
      'The scenes appear individually on their day in the timeline and in memories.';

  @override
  String get videobandAblageStapel => 'Stack with the scenes';

  @override
  String get videobandAblageStapelText =>
      'The tape is the cover; the scenes lie in the stack and do not appear individually in the timeline.';

  @override
  String videobandAnlegen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Create $anzahl scenes',
      one: 'Create 1 scene',
    );
    return '$_temp0';
  }

  @override
  String get videobandOffenLassen =>
      'Please keep this page open until all scenes have been created.';

  @override
  String get videobandKeineSzene => 'Select at least one scene.';

  @override
  String videobandFertig(int neu, int duplikate, int fehler) {
    return 'Tape stored: $neu new scenes, $duplikate already present, $fehler errors.';
  }

  @override
  String videobandFehler(String fehler) {
    return 'The tape could not be split: $fehler';
  }

  @override
  String get videobandUnlesbar => 'The video could not be read.';

  @override
  String get videobandPapierkorb =>
      'The tape is in the trash. Restore it first.';

  @override
  String get serverRechenzeit => 'When to compute';

  @override
  String get serverRechenzeitImmer => 'Always';

  @override
  String get serverRechenzeitAmNetz => 'On power';

  @override
  String get serverRechenzeitUnbenutzt => 'When idle';

  @override
  String get serverRechenzeitImmerText => 'Also on battery.';

  @override
  String get serverRechenzeitAmNetzText =>
      'Not on battery – a computer without a battery always computes.';

  @override
  String get serverRechenzeitUnbenutztText =>
      'On power, and only after nobody has used mouse or keyboard for 5 minutes.';

  @override
  String get serverRechenhilfePausiertAkku =>
      'Paused – the computer is on battery.';

  @override
  String get serverRechenhilfePausiertBenutzt =>
      'Paused – the computer is in use.';

  @override
  String get backupProbeTitel => 'Recovery drill';

  @override
  String get backupProbeNochNie =>
      'No recovery drill yet. A sample is restored automatically after complete backups.';

  @override
  String get backupProbeStarten => 'Run recovery drill';

  @override
  String get backupProbeMitDatenbank => 'Database checked';

  @override
  String get backupProbeMitMetadaten => 'Metadata checked';

  @override
  String backupProbeErfolg(
    String wann,
    int originale,
    int gesamt,
    String datenbank,
  ) {
    return '$wann: restored a sample of $originale out of $gesamt originals; $datenbank. The active library was not changed.';
  }

  @override
  String backupProbeBeschaedigt(String namen) {
    return 'Damaged in the backup destination: $namen. The next backup writes them again from the library.';
  }

  @override
  String backupProbeFehler(String wann) {
    return '$wann: the recovery drill failed. Check the backup files, passphrase and available space. An earlier success applies only to that earlier backup.';
  }

  @override
  String backupProbeZuGross(String wann) {
    return '$wann: sample skipped – no original fits within the 128 MB sampling budget. A full file verification can still be run.';
  }

  @override
  String get importOrdnerTitel => 'From the folder names';

  @override
  String importOrdnerZeile(String ordner, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$ordner · $_temp0';
  }

  @override
  String importOrdnerAlbum(String name) {
    return 'Album “$name”';
  }

  @override
  String importOrdnerSchlagwort(String name) {
    return 'Tag “$name”';
  }

  @override
  String importOrdnerDatum(String spanne) {
    return '$spanne for photos without a date';
  }

  @override
  String get importPlanTitel => 'Review import';

  @override
  String get importPlanRegeln => 'Edit rules';

  @override
  String get importPlanHinweis =>
      'Review the selection before importing. The displayed size covers originals; previews and the database need additional space. Rule actions reflect the current settings.';

  @override
  String importPlanBilanz(int neu, String bytes, int duplikate, int fehler) {
    return '$neu selected · $bytes of originals · $duplikate duplicates · $fehler unavailable';
  }

  @override
  String importPlanSpaeter(int anzahl) {
    return '$anzahl rules based on detected image content are evaluated after image analysis.';
  }

  @override
  String get importPlanServerAlt =>
      'The connected server does not support verified importing yet. Update the server first.';

  @override
  String get importPlanGeaendert =>
      'Files or rules could not be checked reliably or have changed. Please run the review again.';

  @override
  String get importPlanErneut => 'Review again';

  @override
  String importPlanFortschritt(int fertig, int gesamt) {
    return 'Reviewed $fertig of $gesamt files';
  }

  @override
  String get importPlanNeu => 'New';

  @override
  String get importPlanVorhanden => 'Already in the library';

  @override
  String get importPlanDoppelt => 'Identical content already in this selection';

  @override
  String get importPlanFormat => 'Unsupported format';

  @override
  String importPlanBeilage(String foto) {
    return 'Sidecar of $foto – taken over with the photo';
  }

  @override
  String get importPlanFehler =>
      'File missing, unreadable or changed during review';

  @override
  String get importPlanDatumGeschaetzt => 'Estimated date';

  @override
  String importPlanAlben(String namen) {
    return 'Albums: $namen';
  }

  @override
  String importPlanTags(String namen) {
    return 'Tags: $namen';
  }

  @override
  String importPlanTreffer(String namen) {
    return 'Matching rules: $namen';
  }

  @override
  String get importPlanFavorit => 'Mark as favorite';

  @override
  String get importPlanArchiv => 'Move to archive';

  @override
  String importPlanZielGeloescht(String namen) {
    return 'Target album deleted ($namen) – the photo comes in without that album.';
  }

  @override
  String get regelZielalbumGeloescht => 'Target album deleted – edit the rule';

  @override
  String get presetZielalbumGeloescht =>
      'Target album deleted – edit the preset';

  @override
  String importPlanStarten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Import $anzahl files',
      one: 'Import 1 file',
    );
    return '$_temp0';
  }

  @override
  String get regelAusloeserDateiname => 'Filename contains';

  @override
  String get regelAusloeserDateiendung => 'File extension';

  @override
  String get regelAusloeserHerkunft => 'Origin: screenshot/messenger';

  @override
  String get regelDateinameWert => 'Text in filename';

  @override
  String get regelDateiendungWert => 'Extensions, e.g. jpg, heic';

  @override
  String get regelDateiUngueltig =>
      'Enter search text or valid comma-separated file extensions.';

  @override
  String get regelHerkunftWert =>
      'Screenshots, messenger images and photos without camera data';

  @override
  String get regelHerkunftHinweis =>
      'The same detection as the search filter “Received”: a photo without a camera maker in the metadata, or a name as WhatsApp, Signal, Telegram or a screenshot gives it. Videos count by name only, since many camera videos lack the maker. Scans without camera data count as well – before saving, the preview shows which existing photos match.';

  @override
  String get regelArchivieren => 'Move to archive';

  @override
  String get regelArchivierenText =>
      'Hidden from the timeline and memories, still in albums and search';

  @override
  String get regelArchivTeil => 'Archive';

  @override
  String get regelVorschauTitel => 'Existing photos';

  @override
  String regelVorschauText(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl existing photos match',
      one: '1 existing photo matches',
    );
    return '$_temp0 “$name”. New photos get the rule on import; it only affects these if you want it to.';
  }

  @override
  String regelVorschauMehr(int anzahl) {
    return '… and $anzahl more';
  }

  @override
  String get regelNurNeue => 'New photos only';

  @override
  String regelAuchVorhandene(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Apply to $anzahl existing photos too',
      one: 'Apply to 1 existing photo too',
    );
    return '$_temp0';
  }

  @override
  String regelAngewendet(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return 'Rule applied to $_temp0';
  }

  @override
  String get syncUebersicht => 'Changes and conflicts';

  @override
  String get darktableAmServerLaeuft =>
      'The server is rendering the darktable edit.';

  @override
  String get darktableAmServerFertig => 'The darktable edit has been rendered.';

  @override
  String get darktableAmServerFehler =>
      'The server could not render the edit. Export it from darktable as JPEG.';

  @override
  String get kammerVergleichen => 'Compare (select 2 to 4)';

  @override
  String get kammerAusduennen => 'Thin out series';

  @override
  String get kammerAusduennenNichts => 'Nothing left to reject in the series.';

  @override
  String get kammerSchaerfstes => 'Sharpest of the series';

  @override
  String kammerAusduennenText(int fotos, int serien) {
    String _temp0 = intl.Intl.pluralLogic(
      fotos,
      locale: localeName,
      other: '$fotos photos are',
      one: '1 photo is',
    );
    String _temp1 = intl.Intl.pluralLogic(
      serien,
      locale: localeName,
      other: '$serien series',
      one: '1 series',
    );
    return '$_temp0 marked as rejected in $_temp1. The sharpest of each series stays, and so do photos with stars. Nothing is deleted yet.';
  }

  @override
  String kammerSerie(int anzahl) {
    return 'Series of $anzahl photos';
  }

  @override
  String kammerVergleichTitel(int anzahl) {
    return 'Comparing $anzahl photos';
  }

  @override
  String kammerWartet(int anzahl, int tage) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos have',
      one: '1 photo has',
    );
    String _temp1 = intl.Intl.pluralLogic(
      tage,
      locale: localeName,
      other: '$tage days',
      one: 'a day',
    );
    return '$_temp0 been waiting in staging for $_temp1.';
  }

  @override
  String get syncAnsehen => 'View';

  @override
  String syncNichtUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl changes were not applied because the photos have changed on the server in the meantime.',
      one:
          'One change was not applied because the photo has changed on the server in the meantime.',
    );
    return '$_temp0';
  }

  @override
  String backupProbeLetzterErfolg(String wann) {
    return 'Last successful drill: $wann (at that time).';
  }

  @override
  String get backupProbePassphraseOffen =>
      'This drill uses the already available key. The passphrase is checked by the manual recovery drill.';

  @override
  String get syncAuswahlZuGross =>
      'This change is too large for a single sync command. Reduce the selection or content and try again.';

  @override
  String get startFehlerNeuerTitel => 'This library is newer than this version';

  @override
  String get startFehlerNeuerText =>
      'A newer version of Photo Vault last upgraded this library. This version will not open it, so nothing is downgraded and no data is lost. Please install the current version of Photo Vault.';

  @override
  String get startKopieVorUmstufung =>
      'Photo Vault is converting the library to a new format and first makes a copy of the database. For a large library this takes a while.';

  @override
  String get startFehlerOhneKopieTitel =>
      'No copy could be made before converting';

  @override
  String get startFehlerOhneKopieText =>
      'This version converts the library to a new format and first places a verified copy of the database next to it. The copy could not be made or could not be verified, usually because the library\'s drive is short of space: it needs about as much as the size of the file library.sqlite. The library is unchanged. Free up space, then choose “Try again”. “Convert without copy” converts it anyway; if something goes wrong, only a backup can help.';

  @override
  String get startFehlerOhneKopieFortfahren => 'Convert without copy';

  @override
  String startFehlerAbgebrochenText(String datum) {
    return 'The conversion to the new format did not finish last time. A verified copy of the library was made beforehand ($datum). Photo Vault can bring it back and start the conversion again. As the library could not be opened since then, nothing will be missing. The current state stays next to it as library.vor-wiederherstellung.sqlite.';
  }

  @override
  String get startFehlerAbgebrochenAktion =>
      'Bring back copy and convert again';

  @override
  String backupRestoreZusammenfassung(int importiert, int vorhanden) {
    return 'Restored: $importiert imported, $vorhanden already present.';
  }

  @override
  String backupRestoreUnvollstaendig(
    int importiert,
    int vorhanden,
    int fehlend,
    int fehler,
  ) {
    return 'Restore incomplete: $importiert imported, $vorhanden already present, $fehlend missing files, $fehler other errors.';
  }

  @override
  String get backupLaeuftBereits => 'An automatic backup is already running.';

  @override
  String get entwMaskeNichtAbgelegt =>
      'The server did not accept the mask – it is not saved.';

  @override
  String get backupStandTitel => 'Status in the destination folder';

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

    return 'Backed up: $anzahlString of $gesamtString files ($menge of $mengeGesamt)';
  }

  @override
  String backupStandOffen(int anzahl, String menge) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Pending: $anzahlString files ($menge)',
      one: 'Pending: 1 file ($menge)',
    );
    return '$_temp0';
  }

  @override
  String backupStandAlles(int anzahl, String menge) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    return 'Everything backed up: $anzahlString files ($menge)';
  }

  @override
  String get backupStandLeer => 'Nothing to back up yet.';

  @override
  String get backupStandZaehlt => 'Counting …';

  @override
  String get backupStandNichtErreichbar =>
      'The destination folder cannot be reached right now.';

  @override
  String backupStandVom(String datum) {
    return 'Status from $datum. Unlock the passphrase for the current status.';
  }

  @override
  String get backupStandGesperrt =>
      'Unlock the passphrase to count – the files in the destination folder have encrypted names.';

  @override
  String get backupStandHinweis =>
      'Originals in the destination folder, without locked items and trash.';

  @override
  String get backupStandNeuZaehlen => 'Count again';

  @override
  String backupLaufMenge(String gesichert, String gesamt, String offen) {
    return '$gesichert of $gesamt backed up, $offen pending';
  }

  @override
  String get backupLaufTitel => 'Running now';

  @override
  String get backupSchrittDatenbank =>
      'Backing up the database and variant files …';

  @override
  String get backupSchrittAbgleichen =>
      'Checking what is already in the destination folder …';

  @override
  String backupSchrittHolen(String datei, String groesse) {
    return 'Fetching $datei from the server ($groesse) …';
  }

  @override
  String backupSchrittSpeichern(String datei, String groesse) {
    return 'Encrypting and saving $datei ($groesse) …';
  }

  @override
  String get backupSchrittDateiliste =>
      'Writing the status and the encrypted file list …';

  @override
  String get backupSchrittProbe =>
      'Checking a sample to make sure the backup can be restored …';

  @override
  String get einstSpeicherortInBibliothek =>
      'This folder is inside the library itself. Choose a folder outside it.';

  @override
  String get einstSpeicherortBelegt =>
      'This folder already holds a library. Choose an empty folder.';

  @override
  String get viewerImPapierkorb => 'Moved to trash.';

  @override
  String get entwOriginalNichtDa =>
      'The original is not on this device, and the server cannot be reached.';

  @override
  String get entwZuruecksetzenTitel => 'Remove edits?';

  @override
  String get entwZuruecksetzenText =>
      'The saved edits are removed, and the original appears again.';

  @override
  String get videoVorschauAbspielen => 'Play selection';

  @override
  String get videoVorschauAnhalten => 'Pause';

  @override
  String videoSchnittLaenge(String dauer) {
    return 'Length $dauer';
  }

  @override
  String get videoDrehenLinks => 'Rotate left';

  @override
  String get videoDrehenRechts => 'Rotate right';

  @override
  String get videoAusschnitt => 'Crop';

  @override
  String get videoAusschnittGanz => 'Full frame';

  @override
  String get videoAusschnittFrei => 'Free';

  @override
  String get videoTonAus => 'Mute';

  @override
  String get videoTonAn => 'Unmute';

  @override
  String get videoTempo => 'Speed';

  @override
  String get videoBeruhigen => 'Stabilize';

  @override
  String get videoBeruhigenHinweis =>
      'Reduces camera shake. A little of the edge is lost; the result shows after saving.';

  @override
  String get videoTempoOhneTon =>
      'At a changed speed the sound is dropped here: this computer\'s ffmpeg cannot adjust it.';

  @override
  String get videoAlsNeuesSichern => 'Save as new video';

  @override
  String get videoNeuGesichert =>
      'The edited video is in the original\'s stack as a new item.';

  @override
  String get videoNeuZusatz => 'edited';

  @override
  String get videoZeitlupe => 'Slow motion';

  @override
  String get videoZeitlupeEntfernen => 'Remove slow motion';

  @override
  String get videoZeitlupeFaktor => 'How slow';

  @override
  String videoZeitlupeAbschnitt(String von, String bis) {
    return 'Slow motion $von – $bis';
  }

  @override
  String videoZeitlupeRuckelt(int bilder) {
    return 'This video has only $bilder frames per second: slowed down this much, frames repeat and it stutters.';
  }

  @override
  String get videoZeitlupeOhneTon =>
      'With slow motion the sound is dropped here: this computer\'s ffmpeg cannot slow it down in sections.';

  @override
  String get videoZeitlupeNichtHier =>
      'Slow motion cannot be rendered on this computer and is dropped when saving.';

  @override
  String get videoZeitlupeAusClip =>
      'You are editing the original high-frame-rate clip. Without an edit of your own, the phone\'s slow motion applies.';

  @override
  String get navFotokammer => 'Staging';

  @override
  String get importKammerSchalter => 'Into staging first';

  @override
  String get importKammerHinweis =>
      'The photos are then on the server but appear nowhere until you approve them under “Staging”. Rules and albums apply on approval. The nightly backup already includes them before that.';

  @override
  String importPlanStartenKammer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Put $anzahl photos into staging',
      one: 'Put 1 photo into staging',
    );
    return '$_temp0';
  }

  @override
  String importBilanzKammer(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl are waiting in staging',
      one: '1 is waiting in staging',
    );
    return '$_temp0';
  }

  @override
  String get importZurKammer => 'Go to staging';

  @override
  String get kammerTitel => 'Staging';

  @override
  String kammerAusgewaehlt(int anzahl) {
    return '$anzahl selected';
  }

  @override
  String kammerUmfang(int anzahl, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return '$_temp0 · $groesse';
  }

  @override
  String get kammerAlle => 'Select all';

  @override
  String get kammerKeine => 'Select none';

  @override
  String get kammerUmkehren => 'Invert selection';

  @override
  String get kammerFreigeben => 'Approve';

  @override
  String get kammerVerwerfen => 'Discard';

  @override
  String get kammerNeuLaden => 'Reload';

  @override
  String kammerFreigegeben(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos moved into the library',
      one: '1 photo moved into the library',
    );
    return '$_temp0';
  }

  @override
  String kammerNichtFreigegeben(int anzahl, String grund) {
    return '$anzahl not moved: $grund';
  }

  @override
  String kammerFehler(String fehler) {
    return 'Staging: $fehler';
  }

  @override
  String kammerVerwerfenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Discard $anzahl photos for good?',
      one: 'Discard 1 photo for good?',
    );
    return '$_temp0';
  }

  @override
  String get kammerVerwerfenText =>
      'Staging has no trash. Discarded photos then only exist where they came from – on the memory card, for instance. Photos from the timeline stay in the trash until it expires.';

  @override
  String get kammerOhneServer =>
      'Staging needs a Photo Vault server: new photos wait there until you move them into the library.';

  @override
  String get kammerServerAlt =>
      'The server does not know staging yet. Update it to the new version.';

  @override
  String get kammerLeer =>
      'Staging is empty. When importing, choose “Into staging first” and new photos land here first.';

  @override
  String get kammerKeineVorschau => 'No preview';

  @override
  String get kammerAuswaehlenTaste => 'Select (space)';

  @override
  String get kammerZiel => 'Destination on approval';

  @override
  String get kammerZielAlbum => 'Album (existing or new)';

  @override
  String get kammerZielSchlagwoerter => 'Tags, separated by commas';

  @override
  String get kammerZielOrt => 'Location for photos without one';

  @override
  String get kammerZielOrtKurz => 'Location';

  @override
  String get kammerZielLeeren => 'Clear';

  @override
  String kammerZielAnzeige(String text) {
    return 'Destination: $text';
  }

  @override
  String get kammerAbschliessen => 'Finish review';

  @override
  String get kammerAblehnen => 'Reject (X)';

  @override
  String get kammerSichtenTasten =>
      '1 to 5: stars · 0: no stars · X: reject and continue · Shift + digit or X: rate and continue · U: undo reject · V: compare series';

  @override
  String kammerAbschliessenText(int weg, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      weg,
      locale: localeName,
      other: '$weg rejected photos are',
      one: '1 rejected photo is',
    );
    String _temp1 = intl.Intl.pluralLogic(
      rest,
      locale: localeName,
      other: '$rest photos go',
      one: '1 photo goes',
    );
    return '$_temp0 permanently discarded. $_temp1 to the library.';
  }

  @override
  String get auswInDieKammer => 'Move to staging';

  @override
  String kammerAufnehmenTitel(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Move $anzahl photos to staging?',
      one: 'Move 1 photo to staging?',
    );
    return '$_temp0';
  }

  @override
  String get kammerAufnehmenText =>
      'The photos leave the timeline and wait in staging until you approve or discard them. Until then they sit in the trash. Approving brings them back with albums, ratings and edits; if the trash is emptied first, only the file stays in staging.';

  @override
  String kammerAufgenommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos are now in staging',
      one: '1 photo is now in staging',
      zero: 'Nothing moved to staging',
    );
    return '$_temp0';
  }

  @override
  String kammerNichtAufgenommen(int anzahl, String grund) {
    return '$anzahl not: $grund';
  }

  @override
  String get kammerUnbekannt => 'not in your library or already in the trash';

  @override
  String get kammerGesperrt => 'in the locked folder';

  @override
  String get backupAuswahlTitel => 'Browse backup';

  @override
  String get backupAuswahlSuche => 'Search by file name, date or album';

  @override
  String get backupAuswahlDatum => 'Enter a year, YYYY-MM or YYYY-MM-DD.';

  @override
  String get backupAuswahlLeer => 'No matching items with backup metadata.';

  @override
  String get backupAuswahlDateiFehlt => 'File missing from this backup';

  @override
  String get backupAuswahlTreffer => 'Select results';

  @override
  String get backupAuswahlLeeren => 'Clear selection';

  @override
  String backupAuswahlExportieren(int anzahl) {
    return 'Export selection ($anzahl)';
  }

  @override
  String backupAuswahlExportFertig(int neu, int fehler, String ordner) {
    return 'Exported $neu files, $fehler failed.\n$ordner';
  }

  @override
  String get backupAuswahlExportNull =>
      'No files passed verification and export.';

  @override
  String get backupAuswahlExportFehler =>
      'Export failed. Choose an accessible folder outside the library and backup.';

  @override
  String get backupAuswahlLesefehler =>
      'The backup could not be read. Check the folder and the passphrase for encrypted backups.';

  @override
  String get importQuittungenTitel => 'Import receipts';

  @override
  String get quittungTitel => 'Import receipt';

  @override
  String get quittungSpeichern => 'Save import receipt';

  @override
  String get quittungLesefehler => 'The import receipt could not be read.';

  @override
  String get quittungSchreibfehler =>
      'The import receipt could not be saved in full.';

  @override
  String get quittungLeer =>
      'There are no import receipts on this computer yet.';

  @override
  String quittungDateien(int anzahl) {
    return '$anzahl files';
  }

  @override
  String get quittungUnvollstaendig =>
      'The run is incomplete. Pending files have no confirmed result.';

  @override
  String quittungPruefdatum(String datum, String ziel) {
    return 'Backup copies checked on $datum · $ziel';
  }

  @override
  String get quittungPrueffehler =>
      'Copies could not be checked. Verify the backup folder and passphrase if required.';

  @override
  String get quittungImportiert => 'Imported';

  @override
  String get quittungKammer => 'Uploaded to the photo inbox';

  @override
  String get quittungDuplikat => 'Skipped as a duplicate';

  @override
  String get quittungAusgelassen => 'Omitted';

  @override
  String get quittungDateifehler => 'Failed';

  @override
  String get quittungOffen => 'Result pending';

  @override
  String get quittungKopieGeprueft => 'Backup copy verified';

  @override
  String get quittungKopieFehlt => 'Backup copy missing';

  @override
  String get quittungKopieDefekt => 'Backup copy unreadable or damaged';

  @override
  String get quittungKopieUngeprueft => 'Backup copy unverified';

  @override
  String get quittungZielWaehlen => 'Check another backup folder';

  @override
  String get quittungKopienPruefen => 'Verify backup copies';

  @override
  String get umzugTitel => 'Migrate photo collection';

  @override
  String get umzugQuellenHinweis =>
      'Choose Takeout ZIP archives, an exported folder with photos and JSON/XMP sidecars, or a Lightroom Classic catalog. The catalog also brings collections and rejections; quit Lightroom first.';

  @override
  String get umzugOrdner => 'Choose export folder';

  @override
  String get umzugArchive => 'Choose ZIP archives';

  @override
  String get umzugQuellenFehler =>
      'The export could not be read safely. Check the archives or choose an extracted export folder.';

  @override
  String get umzugPlanHinweis =>
      'Review the file date and proposed sidecar metadata. You can disable sidecars for each photo. Existing photos are recorded as duplicates.';

  @override
  String umzugDatum(String wert) {
    return 'Sidecar date $wert';
  }

  @override
  String umzugSterne(int anzahl) {
    return 'Sidecar rating $anzahl';
  }

  @override
  String umzugOrt(String wert) {
    return 'Sidecar location $wert';
  }

  @override
  String get umzugBeilageFehler =>
      'Sidecar damaged, too large or ambiguous. Check the export before importing.';

  @override
  String get umzugAngabenUebernehmen => 'Apply this sidecar metadata';

  @override
  String umzugQuelleDateien(int n) {
    return '$n files found …';
  }

  @override
  String get umzugLightroom => 'Choose Lightroom catalog';

  @override
  String get umzugLightroomLesen =>
      'Copying and reading the Lightroom catalog …';

  @override
  String umzugLightroomFotosGelesen(int n) {
    return '$n photos read …';
  }

  @override
  String get umzugLightroomGeoeffnet =>
      'Lightroom has the catalog open right now. Quit Lightroom Classic and try again.';

  @override
  String get umzugLightroomKeinZugriff =>
      'Photo Vault is not allowed to read the files next to the catalog. Without them the catalog might be incomplete. Check the permissions of the catalog\'s folder and try again.';

  @override
  String get umzugLightroomFreigabeTitel =>
      'Grant access to the catalog\'s folder';

  @override
  String umzugLightroomFreigabeText(String ordner) {
    return 'Lightroom keeps files next to the catalog that belong to it, such as changes not yet written into the catalog. So that Photo Vault can read them too, grant access to the folder $ordner.\n\nThe next dialog already shows that folder. Just confirm it with “Open”.';
  }

  @override
  String get umzugLightroomFreigeben => 'Grant access to folder …';

  @override
  String get umzugLightroomKeinKatalog =>
      'The file is not a readable Lightroom Classic catalog.';

  @override
  String get umzugLightroomLeer =>
      'No file was found for any photo in the catalog.';

  @override
  String umzugLightroomOrdnerFehlt(String name) {
    return 'Folder “$name” not found';
  }

  @override
  String umzugLightroomOrdnerFrage(int anzahl, String pfad) {
    return 'The catalog has $anzahl photos under $pfad. The folder can\'t be read there. Choose where it is now, or skip its photos.';
  }

  @override
  String get umzugLightroomOrdnerWaehlen => 'Choose folder';

  @override
  String get umzugLightroomUeberspringen => 'Skip';

  @override
  String get umzugLightroomPlanHinweis =>
      'From the catalog come ratings, colour labels, keywords, caption, location and the collections as albums, collection sets as album folders; stacks stay stacks. Photos rejected in Lightroom are not preselected. Existing photos are recorded as duplicates.';

  @override
  String umzugLightroomBilanz(int fotos, int gefunden, int fehlen) {
    return 'Catalog: $fotos photos, $gefunden files found, $fehlen missing.';
  }

  @override
  String umzugLightroomNichtUnterstuetzt(int n) {
    return '$n files in a format the library doesn\'t accept.';
  }

  @override
  String umzugLightroomOhneDatei(int n) {
    return '$n catalog entries without a file skipped.';
  }

  @override
  String umzugLightroomBegleiter(int n) {
    return '$n JPEG files are kept by Lightroom as one photo with their raw file. They come along as files of their own with the same details and, as usual, are stacked with their raw file if that is turned on.';
  }

  @override
  String umzugLightroomKopien(int n) {
    return '$n virtual copies: their collections go to the photo, their own rating and develop settings don\'t.';
  }

  @override
  String umzugLightroomStapel(int n) {
    return '$n stacks are stacked again, with Lightroom\'s top photo on top.';
  }

  @override
  String umzugLightroomNichtUebernommen(int intelligente, int sonstige) {
    return 'Not imported: $intelligente smart collections and $sonstige books, slideshows, prints and web galleries.';
  }

  @override
  String umzugLightroomFarben(String liste) {
    return 'Colour labels without a match, not imported: $liste';
  }

  @override
  String umzugLightroomUebersprungen(String liste) {
    return 'Skipped folders: $liste';
  }

  @override
  String umzugLightroomSammlungen(int n) {
    return '$n collections and details';
  }

  @override
  String umzugLightroomSammlung(String name, int gefunden, int imKatalog) {
    return '$name: $gefunden of $imKatalog photos';
  }

  @override
  String get umzugLightroomMarkiertSchalter =>
      'Import flagged photos as favourites';

  @override
  String umzugLightroomMarkiertHinweis(int n) {
    return '$n photos carry the “Flagged” pick flag in Lightroom.';
  }

  @override
  String get umzugLightroomAbgelehnt =>
      'Rejected in Lightroom – not preselected';

  @override
  String get umzugLightroomMarkiert => 'Flagged in Lightroom';

  @override
  String get katalogTitel => 'Existing photo folders';

  @override
  String get katalogText =>
      'Originals stay where they are. Photo Vault manages the catalog and previews.';

  @override
  String get katalogOrdnerHinzufuegen => 'Catalog folder';

  @override
  String get katalogAusschluesse =>
      'Exclusions, one pattern per line (e.g. private/**)';

  @override
  String get katalogNeuZuordnen => 'Locate folder';

  @override
  String get katalogOriginalZuordnen => 'Locate original';

  @override
  String get katalogVerwaltet => 'Copy original into library';

  @override
  String get katalogOrdnerWaehlen => 'Choose folder containing the originals';

  @override
  String get katalogNurLokal =>
      'Direct folder management is available in a local library. Copy originals into the library before moving it to a server.';

  @override
  String get katalogNichtLesbar =>
      'The local mapping cannot be read. Originals remain unchanged.';

  @override
  String get katalogFehler =>
      'The operation could not be completed. Check access and whether the originals are unchanged.';

  @override
  String get katalogDateien => 'Referenced originals';

  @override
  String get katalogGelesen => 'Read';

  @override
  String get katalogNeu => 'New';

  @override
  String get katalogDoppelt => 'Already present';

  @override
  String get katalogFehlerzahl => 'Errors';

  @override
  String get katalogAbgebrochen =>
      'Scan cancelled; completed entries are kept.';

  @override
  String get katalogGeprueft => 'Mapping accepted after content verification.';

  @override
  String get katalogLeer => 'No external original folders cataloged yet.';

  @override
  String get ausbauAbbrechen => 'Cancel';

  @override
  String get ausbauSchliessen => 'Close';

  @override
  String get ausbauSpeichern => 'Save';

  @override
  String get ausbauZurueck => 'Back';

  @override
  String get ausbauName => 'Name';

  @override
  String get ausbauUmbenennen => 'Rename';

  @override
  String get ausbauLoeschen => 'Delete';

  @override
  String get ausbauNeuLaden => 'Check again';

  @override
  String get variantenTitel => 'Editing variants';

  @override
  String get variantenText =>
      'Multiple developments of the same original with independent masks and crops.';

  @override
  String get variantenSichern => 'Save as variant';

  @override
  String get variantenAktivieren => 'Activate variant';

  @override
  String get variantenVergleichen => 'Compare variants';

  @override
  String get variantenLeer => 'No editing variants saved yet.';

  @override
  String get variantenFehler =>
      'The variant could not be applied. The previous state is preserved.';

  @override
  String get variantenLoeschenFrage =>
      'Delete only this editing variant? The original is kept.';

  @override
  String get zuschnittTitel => 'Crop';

  @override
  String get zuschnittFrei => 'Free';

  @override
  String get zuschnittOriginal => 'Original';

  @override
  String get zuschnittTauschen => 'Swap portrait and landscape';

  @override
  String get zuschnittLinks => 'Left (%)';

  @override
  String get zuschnittOben => 'Top (%)';

  @override
  String get zuschnittBreite => 'Width (%)';

  @override
  String get zuschnittHoehe => 'Height (%)';

  @override
  String get zuschnittDrehen => 'Rotate 90°';

  @override
  String get arbeitskopienTitel => 'Offline working previews';

  @override
  String get arbeitskopienVorbereiten => 'Prepare for offline editing';

  @override
  String get arbeitskopienText =>
      'A small neutral preview stores editing steps. The original is required later for final output.Working previews and unapplied drafts are stored only on this device.';

  @override
  String get arbeitskopienEntwurf => 'Save offline draft';

  @override
  String get arbeitskopienAnwenden => 'Apply to original';

  @override
  String get arbeitskopienKonflikt =>
      'The original or editing state has changed since preparation. The draft is preserved.';

  @override
  String get arbeitskopienAlsVariante => 'Apply draft as a new variant';

  @override
  String get arbeitskopienLeer => 'No working previews prepared yet.';

  @override
  String get arbeitskopienFehler =>
      'The working preview is unavailable or cannot be verified.';

  @override
  String get arbeitskopienStatus =>
      'Editing with working preview · final output pending';

  @override
  String get farbraumTitel => 'Color management and soft proof';

  @override
  String get farbraumBildschirm => 'Display profile';

  @override
  String get farbraumDruck => 'Printer and paper profile';

  @override
  String get farbraumAusgabe => 'Output profile';

  @override
  String get farbraumProfilWaehlen => 'Choose ICC profile';

  @override
  String get farbraumStandard => 'sRGB';

  @override
  String get farbraumVorschau => 'Soft proof';

  @override
  String get farbraumWarnung => 'Mark colors outside the printer gamut';

  @override
  String get farbraumFehler =>
      'The profile or color transform is unavailable. No verified soft proof is displayed.';

  @override
  String get farbraumHinweis =>
      'The proof uses the selected printer profile. Reliable colors require a matching calibrated display profile.';

  @override
  String get speicherkarteTitel => 'Storage locations and backups';

  @override
  String get speicherkarteText =>
      'Where originals and copies are stored and what was last actually verified.';

  @override
  String get speicherkarteLokal => 'In this library';

  @override
  String get speicherkarteExtern => 'In external photo folders';

  @override
  String get speicherkarteServer => 'On the connected server';

  @override
  String get speicherkarteKopie => 'Available on this device';

  @override
  String get speicherkarteSicherung => 'Verified backup copy';

  @override
  String get speicherkarteUngeprueft => 'Backup status unknown';

  @override
  String get speicherkarteFehlt => 'Unavailable or changed';

  @override
  String get speicherkartePruefen => 'Verify backup target';

  @override
  String get speicherkarteHistorisch =>
      'Confirmation applies to the time of content verification. Disconnected or subsequently changed targets have not been reverified.';

  @override
  String get speicherkartePruefungLaeuft => 'Verifying file contents …';

  @override
  String get speicherkarteKeinZiel => 'No backup target verified yet.';

  @override
  String get speicherkarteDateien => 'Show photos';

  @override
  String get speicherkarteGesperrt =>
      'Locked photos are shown as a count only.';

  @override
  String get speicherkarteSicherungFehlt => 'No verified copy found';

  @override
  String get backupVariantenOffen => 'Variant files still to back up';

  @override
  String get entwWerkzeugeTitel => 'Editing tools';

  @override
  String get arbeitskopienBereit => 'Working preview is ready.';

  @override
  String get arbeitskopienBearbeiten => 'Edit offline';

  @override
  String get arbeitskopienLoeschenFrage =>
      'Delete this working preview and its local draft? The original and applied variants are kept.';

  @override
  String get speicherkartePapierkorb => 'In trash';

  @override
  String get speicherkarteBestand => 'Photos and videos';

  @override
  String get speicherkarteOrte => 'Current original locations';

  @override
  String get speicherkarteNachweise => 'Backup evidence';

  @override
  String get speicherkarteLetztePruefung => 'Contents verified on';

  @override
  String get speicherkarteNichtVerbunden => 'Target currently unavailable';

  @override
  String get speicherkarteTeilpruefung => 'Partial verification';

  @override
  String get speicherkartePruefziel =>
      'Select the backup folder itself: PhotoVault-Backup or PhotoVault-AutoBackup';

  @override
  String get speicherkarteKeineAktuellenOriginale =>
      'There are no unlocked originals for this verification.';

  @override
  String get speicherkarteStandNurDateien =>
      'Local availability is shown without content verification. Backup copies refer to the stated verification time. Working previews do not replace originals. The same photo may exist in several locations.';

  @override
  String get speicherkarteNachweisUnlesbar =>
      'Saved backup evidence cannot be read. Backup status is therefore shown as unknown.';

  @override
  String get speicherkarteAbbruchNachDatei => 'Stop after current file';

  @override
  String get speicherkarteFehler =>
      'The overview or verification could not be fully loaded. Check the selected backup folder and access to storage locations.';

  @override
  String get farbraumSystem => 'Automatic system colour management';

  @override
  String get farbraumBeibehalten => 'Keep embedded colour space';

  @override
  String get farbraumKeinProfil => 'No printer profile selected';

  @override
  String get farbraumEigenesProfil => 'Custom ICC profile';

  @override
  String get farbraumVerwendung =>
      'Profiles apply to this library on this device. The output profile applies to rendered JPEG exports. Originals remain unchanged; privacy exports use sRGB.';

  @override
  String get farbraumPapier => 'Simulate paper colour';

  @override
  String get farbraumIntentWahrnehmung => 'Perceptual';

  @override
  String get farbraumIntentRelativ => 'Relative colorimetric';

  @override
  String get farbraumIntentSaettigung => 'Saturation';

  @override
  String get farbraumIntentAbsolut => 'Absolute colorimetric';

  @override
  String get zuschnittZiehen =>
      'Drag in the image to select a crop. Tap to reset.';

  @override
  String get katalogGrenzen =>
      'External originals and sidecars remain unchanged. Copy a photo into the library before retouching or locking it. Its external source remains outside vault protection.';

  @override
  String get farbraumP3 => 'Display P3';

  @override
  String get integVarianteFehlt =>
      'A variant file is missing or changed. Restore the variant from a backup or remove it in the variants view.';

  @override
  String get speicherinventarTitel => 'Libraries and drives';

  @override
  String get speicherinventarText =>
      'All libraries known here and their recorded backup destinations. You can add more libraries.';

  @override
  String get speicherinventarGeraet => 'This device';

  @override
  String get speicherinventarLaufwerkUnbekannt =>
      'Drive could not be determined';

  @override
  String get speicherinventarHistorisch => 'Last associated with this drive';

  @override
  String get speicherinventarAktiv => 'Open library';

  @override
  String get speicherinventarErreichbar => 'Folder accessible';

  @override
  String get speicherinventarNichtErreichbar =>
      'Unavailable or access not granted';

  @override
  String get speicherinventarKeineNachweise => 'Backup coverage not determined';

  @override
  String get speicherinventarListeFehler =>
      'Some saved location details could not be loaded or updated. The open library remains visible.';

  @override
  String get speicherinventarDetailHinweis =>
      'Photo counts and backup details below refer to the open library. Other libraries are not opened for this overview.';

  @override
  String get speicherinventarLaufwerkHinweis =>
      'Grouping by drive does not establish that backup copies are independent.';

  @override
  String get speicherinventarAktuelleFotos => 'Photos in the open library';

  @override
  String speicherinventarBibliothek(String name) {
    return 'Library: $name';
  }

  @override
  String speicherinventarSicherung(String name) {
    return 'Backup destination for $name';
  }

  @override
  String speicherinventarNachweis(String datum, int anzahl) {
    final intl.NumberFormat anzahlNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String anzahlString = anzahlNumberFormat.format(anzahl);

    return 'Verification on $datum: $anzahlString confirmed originals';
  }

  @override
  String get speicherinventarJetztUnter => 'Now located at';

  @override
  String get speicherinventarWeiterePfade => 'Other known paths';

  @override
  String get speicherinventarKeinKatalog => 'Catalog file not found';

  @override
  String get speicherinventarHinzufuegen => 'Add existing library';

  @override
  String get speicherinventarOrdnerWaehlen =>
      'Choose an existing library folder containing library.sqlite and the library subfolder. Photos will not be moved.';

  @override
  String get speicherinventarFalscherOrdner =>
      'No library was found here. Choose the parent folder containing library.sqlite, not the subfolder holding originals.';

  @override
  String get speicherinventarHinzufuegenFehler =>
      'The library could not be added to the overview. Check the folder and access permissions.';

  @override
  String get speicherinventarDetails => 'Show location details';

  @override
  String speicherinventarDateien(String name) {
    return 'Library files for $name';
  }

  @override
  String get restaurGrundSpeicherbudget =>
      'The enlarged image exceeds the memory budget for this task. Choose a smaller output.';

  @override
  String get katalogAbgleichText =>
      'Scheduled checks create a preview while the app is open. New files are cataloged after confirmation. External originals are not modified.';

  @override
  String get katalogAbgleichPruefen => 'Check for changes';

  @override
  String get katalogAbgleichPlanen => 'Schedule checks';

  @override
  String get katalogAbgleichAus => 'No scheduled checks';

  @override
  String katalogAbgleichIntervall(int stunden) {
    return 'Check every $stunden hours';
  }

  @override
  String katalogAbgleichStand(String datum) {
    return 'Preview from $datum';
  }

  @override
  String get katalogAbgleichUnvollstaendig =>
      'Check incomplete. Missing files were not evaluated.';

  @override
  String katalogAbgleichZahlen(int neu, int geaendert, int fehlt) {
    return '$neu new · $geaendert changed · $fehlt not found';
  }

  @override
  String get katalogAbgleichKonflikte =>
      'Changed and missing originals remain unresolved. Metadata and existing photos are not overwritten or deleted.';

  @override
  String get katalogAbgleichVorschau => 'Change preview';

  @override
  String get katalogAbgleichMehr => 'The preview shows the first 100 entries.';

  @override
  String get katalogAbgleichGeaendert => 'Content changed — check the link';

  @override
  String get katalogAbgleichUebernehmen => 'Catalog new files';

  @override
  String katalogAbgleichFrage(int anzahl) {
    return '$anzahl new files will be cataloged without copying them. Changed and missing photos are left unchanged.';
  }

  @override
  String get schutzTitel => 'Plan protection and storage release';

  @override
  String get schutzText =>
      'Create another original location and an additional backup on separate physical drives. After verifying their contents, you can release local originals. Photos and metadata remain in the catalog.';

  @override
  String get schutzNurLokal =>
      'This assistant works with a local library and its external original links.';

  @override
  String get schutzOriginalort => 'Choose an external originals folder';

  @override
  String get schutzSicherungsort => 'Choose an existing backup';

  @override
  String get schutzSchrittOriginal => '1. Create another original location';

  @override
  String get schutzSchrittSicherung => '2. Create an additional backup';

  @override
  String get schutzSchrittPruefen =>
      '3. Verify copies and plan storage release';

  @override
  String get schutzKopienAnlegen => 'Create original copies';

  @override
  String get schutzSicherungErstellen => 'Back up the library';

  @override
  String get schutzVerschluesselt => 'Encrypt the new backup with a passphrase';

  @override
  String get schutzUnabhaengig =>
      'I confirm that the external original location and the additional backup are on separate physical drives, independent of the current library.';

  @override
  String get schutzPruefen => 'Verify contents and create a plan';

  @override
  String schutzPlan(int anzahl, int gesamt, String bytes) {
    return '$anzahl of $gesamt checked local originals can be released: $bytes.';
  }

  @override
  String get schutzNachFreigabe =>
      'After release, the external originals remain linked to the catalog. Connect that location to open originals. The additional backup remains a recovery copy. Locked and trashed photos are excluded.';

  @override
  String get schutzFreigeben => 'Release local storage';

  @override
  String schutzFreigebenFrage(int anzahl, String bytes) {
    return 'Remove $anzahl local original files using $bytes? The catalog will refer to the external original location. Both remaining copies are checked again before each removal.';
  }

  @override
  String schutzFreigegeben(int anzahl, String bytes) {
    return 'Removed $anzahl local files and released $bytes.';
  }

  @override
  String schutzKopiert(int anzahl) {
    return 'Created or verified $anzahl original copies.';
  }

  @override
  String get schutzSicherungAngelegt =>
      'Backup run finished. Content verification will show which originals are fully protected.';

  @override
  String get schutzAbgebrochen =>
      'Operation canceled. Completed copies are retained.';

  @override
  String get schutzDatentraeger =>
      'The drives could not be distinguished. Choose separate drives; two folders on the same drive are insufficient.';

  @override
  String get schutzBestaetigungFehlt =>
      'Confirm the physical independence of the drives first.';

  @override
  String get schutzKonflikt =>
      'A file or its location changed. Verify the copies again before releasing storage.';

  @override
  String get schutzKopieFehlt =>
      'A required recovery copy is missing or its content changed. The local file is retained.';

  @override
  String get schutzZielFehler =>
      'The destination is unavailable or unsuitable. Choose a folder outside the library.';

  @override
  String get schutzFehler =>
      'The operation could not finish. Check the destination, passphrase and free space.';

  @override
  String get datierungErklaerung =>
      'A known calendar range receives no invented time. The original file and original timestamp are retained. Timeline ranges appear at their beginning; search covers the full range.';

  @override
  String get datierungTag => 'Day';

  @override
  String get datierungMonat => 'Month';

  @override
  String get datierungJahr => 'Year';

  @override
  String get datierungZeitraum => 'Range';

  @override
  String get datierungManuell => 'Manual entry';

  @override
  String get datierungBeschriftung => 'Photo inscription';

  @override
  String get datierungUeberlieferung => 'Family account';

  @override
  String get datierungDatei => 'File metadata';

  @override
  String get datierungDateiname => 'Filename';

  @override
  String get datierungUnbekannt => 'Unknown';

  @override
  String get datierungQuelle => 'Source';

  @override
  String get datierungHinweis => 'Provenance note';

  @override
  String get datierungVon => 'Year, month or beginning';

  @override
  String get datierungBis => 'End, inclusive';

  @override
  String get datierungUngueltig => 'Please enter a valid calendar range.';

  @override
  String get exportRaw16 => '16-bit TIFF from RAW original (neutral, linear)';

  @override
  String get exportRaw16Text =>
      'New file, RAW only: sensor data neutral and linear, without development';

  @override
  String get exportTiff16 => '16-bit TIFF with development';

  @override
  String get exportTiff16Text =>
      'Full resolution with development, crop and masks, 16 bits per channel – for printing and further editing';

  @override
  String get exportTiff16NurMac =>
      'Only available on macOS so far: on Linux and Windows development is calculated with 8 bits.';

  @override
  String get exportVorgabeFormatJpeg => 'JPEG';

  @override
  String get exportVorgabeFormatTiff16 => '16-bit TIFF';

  @override
  String get exportVorgabeFormatTiff16Hinweis =>
      'Uncompressed with 16 bits per channel, with development, crop and masks, in the output profile of colour management. Watermark, location and capture details as with JPEG. About 6 bytes per pixel, around 270 MB at 45 megapixels.';

  @override
  String get exportVorgabeTiff16Voll => '16-bit TIFF, full resolution';

  @override
  String exportVorgabeTiff16Kante(int kante) {
    return '16-bit TIFF, long edge $kante px';
  }

  @override
  String get exportMehrfach => 'In several presets …';

  @override
  String get exportMehrfachText =>
      'The same photos in several sizes or formats at once, each preset in its own subfolder';

  @override
  String get exportMehrfachTitel => 'Export in several presets';

  @override
  String get exportMehrfachHinweis =>
      'Each chosen preset gets a subfolder with its name in the destination folder.';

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
      other: '$teile subfolders',
      one: 'one subfolder',
    );
    return 'Exported $erledigt of $gesamt files into $_temp0 of $ziel';
  }

  @override
  String exportMehrfachAbgebrochen(int erledigt, int gesamt, String ziel) {
    return 'Export cancelled: $erledigt of $gesamt files are complete in the subfolders of $ziel';
  }

  @override
  String get sucheExakterIndex =>
      'Optional exact search index: building takes time and memory; may be faster or slower depending on the collection.';

  @override
  String get datierungBeispielJahr => '1985';

  @override
  String get datierungBeispielMonat => '1985-06';

  @override
  String get datierungBeispielTag => '1985-06-15';

  @override
  String get zusfMenue => 'Merge';

  @override
  String get zusfHdr => 'Merge to HDR …';

  @override
  String get zusfPanorama => 'Merge to panorama …';

  @override
  String get zusfHdrTitel => 'Merge to HDR';

  @override
  String get zusfPanoramaTitel => 'Merge to panorama';

  @override
  String zusfHdrText(int anzahl) {
    return '$anzahl shots of an exposure bracket are fused into one image with more detail in the highlights and shadows. The result becomes a new photo; the sources are kept behind it as variants.';
  }

  @override
  String zusfPanoramaText(int anzahl) {
    return '$anzahl shots of a pan are stitched into one wide image. The order does not matter; neighbouring shots should overlap by about a third. The result becomes a new photo; the sources are kept behind it as variants.';
  }

  @override
  String zusfAusgelassen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl selected items are left out (videos, locked or in the trash).',
      one: 'One selected item is left out (video, locked or in the trash).',
    );
    return '$_temp0';
  }

  @override
  String get zusfAusrichten => 'Handheld – align the shots to each other';

  @override
  String get zusfDrehung => 'Also correct a slight rotation';

  @override
  String get zusfZuschneiden => 'Crop to the largest complete rectangle';

  @override
  String get zusfZuschneidenHinweis =>
      'Without cropping, the edges stay black.';

  @override
  String get zusfGeisterHinweis =>
      'Anything that moves between the shots may appear doubled or semi-transparent.';

  @override
  String get zusfStarten => 'Merge';

  @override
  String get zusfLaufHdr => 'Merging HDR';

  @override
  String get zusfLaufPanorama => 'Merging panorama';

  @override
  String get zusfFertigHdr =>
      'The HDR image is ready and sits on top of the stack with its sources.';

  @override
  String get zusfFertigPanorama =>
      'The panorama is ready and sits on top of the stack with its sources.';

  @override
  String get zusfFokus => 'Focus stack …';

  @override
  String get zusfMittelwert => 'Average stack …';

  @override
  String get zusfFokusTitel => 'Focus stack';

  @override
  String get zusfMittelwertTitel => 'Average stack';

  @override
  String zusfFokusText(int anzahl) {
    return '$anzahl shots with different focus are merged into one image in which every area comes from the shot that is sharpest there. The result becomes a new photo; the sources are kept behind it as variants.';
  }

  @override
  String zusfMittelwertText(int anzahl) {
    return '$anzahl shots of the same scene are averaged. This reduces noise; anything that moves blurs as in a long exposure. The result becomes a new photo; the sources are kept behind it as variants.';
  }

  @override
  String get zusfFokusHinweis =>
      'If the lens noticeably changes the framing while focusing, double edges may remain near the border.';

  @override
  String get zusfMittelwertHinweis =>
      'Shot on a tripod? Then turn off “Handheld” – moving water or clouds would otherwise disturb the alignment.';

  @override
  String get zusfLaufFokus => 'Computing focus stack';

  @override
  String get zusfLaufMittelwert => 'Computing average';

  @override
  String get zusfFertigFokus =>
      'The focus stack is ready and sits on top of the stack with its sources.';

  @override
  String get zusfFertigMittelwert =>
      'The averaged image is ready and sits on top of the stack with its sources.';

  @override
  String zusfTeilweise(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl shots do not overlap with any other and were left out.',
      one: 'One shot does not overlap with any other and was left out.',
    );
    return '$_temp0';
  }

  @override
  String zusfAnzahl(int mindestens, int hoechstens) {
    return 'This needs $mindestens to $hoechstens photos (no videos, no locked ones).';
  }

  @override
  String get zusfFehlerUeberlappung =>
      'The shots overlap too little to be stitched. Neighbouring shots of a pan should overlap by about a third.';

  @override
  String zusfFehlerGroesse(String name) {
    return 'The shots of an exposure bracket need the same aspect ratio – “$name” does not match.';
  }

  @override
  String get zusfFehlerAusrichtung =>
      'The shots could not be aligned to each other consistently.';

  @override
  String zusfFehlerUnlesbar(String name) {
    return '“$name” could not be read.';
  }

  @override
  String zusfFehlerAllgemein(String fehler) {
    return 'Merging failed: $fehler';
  }

  @override
  String zusfFehlerAusrichtungQuelle(String name) {
    return '“$name” does not match the other shots even after aligning – it is shifted further than can be corrected, or shows something else. Shot on a tripod? Then turn off “Handheld”.';
  }

  @override
  String zusfFehlerZuGross(String name) {
    return '“$name” is too large to merge and could not be scaled down beforehand.';
  }

  @override
  String get zusfFehlerZuKlein =>
      'The shots are too small to be aligned reliably. Without “Handheld” they can still be fused.';

  @override
  String get zusfFehlerKeinSchwenk =>
      'The shots show almost the same view. For a panorama the camera is panned between the shots; an exposure bracket is fused with “Merge to HDR”.';

  @override
  String zusfFehlerQuelleGesperrt(String name) {
    return '“$name” was locked while merging, so the result was not saved.';
  }

  @override
  String zusfFehlerQuelleWeg(String name) {
    return '“$name” was deleted or moved to the trash while merging, so the result was not saved.';
  }

  @override
  String get zusfFehlerErgebnisGesperrt =>
      'This exact image already exists – it is in the locked folder.';

  @override
  String zusfFehlerEinlesen(String fehler) {
    return 'The finished image could not be added to the library: $fehler';
  }

  @override
  String get zusfFehlerNichtAngekommen =>
      'The server accepted the image, but it has not arrived here yet. Trying again will put it in place.';

  @override
  String get zusfFehlerNichtVerbunden =>
      'No connection to the server – the image was not uploaded.';

  @override
  String get zusfFehlerOhneErgebnis =>
      'The computation ended without a result, probably because memory ran out. Fewer or smaller shots are more likely to work.';

  @override
  String zusfFehlerRechnen(String fehler) {
    return 'Something unexpected went wrong while computing: $fehler';
  }

  @override
  String get zusfZurueckgeholt =>
      'This exact image was in the trash; it has been restored.';

  @override
  String get zusfLaeuftSchon =>
      'A merge is already running. The next one can start once this image is finished.';

  @override
  String get angabenMenue => 'Copy metadata';

  @override
  String get angabenKopieren => 'Copy this photo\'s metadata';

  @override
  String get angabenEinfuegenMenue => 'Paste copied metadata …';

  @override
  String angabenKopiert(String datei) {
    return 'Metadata of “$datei” copied.';
  }

  @override
  String get angabenTitel => 'Paste metadata';

  @override
  String angabenUntertitel(String datei, int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return 'From “$datei” to $_temp0';
  }

  @override
  String get angabenBewertung => 'Rating';

  @override
  String get angabenFarbe => 'Color label';

  @override
  String get angabenFavorit => 'Favorite';

  @override
  String get angabenSchlagwoerter => 'Keywords (added)';

  @override
  String get angabenBeschreibung => 'Description';

  @override
  String get angabenDatum => 'Capture time';

  @override
  String get angabenDatumHinweis => 'All photos get exactly this time.';

  @override
  String get angabenOrt => 'Location';

  @override
  String get angabenKeine => 'none';

  @override
  String get angabenJa => 'yes';

  @override
  String get angabenNein => 'no';

  @override
  String get angabenUebertragen => 'Paste';

  @override
  String angabenRueck(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: 'one photo',
    );
    return 'Metadata pasted to $_temp0.';
  }

  @override
  String auswRueckMetadaten(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos',
      one: '1 photo',
    );
    return 'Metadata changed for $_temp0';
  }

  @override
  String auswKiUebernommen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'AI description used for $anzahl photos',
      one: 'AI description used for 1 photo',
      zero:
          'No AI description used – the photos already have a description or no AI description',
    );
    return '$_temp0';
  }

  @override
  String get werkzStichwortImportTitel => 'Import keyword list';

  @override
  String get werkzStichwortImportText =>
      'Take over keywords from a keyword list of Lightroom, digiKam or Bridge. The hierarchy is flattened: every term becomes a keyword of its own.';

  @override
  String get werkzStichwortExportTitel => 'Save keyword list';

  @override
  String get werkzStichwortExportText =>
      'All keywords as a text file that Lightroom, digiKam and Bridge can import.';

  @override
  String stichwortFrage(int neu) {
    String _temp0 = intl.Intl.pluralLogic(
      neu,
      locale: localeName,
      other: 'Create $neu new keywords?',
      one: 'Create one new keyword?',
    );
    return '$_temp0';
  }

  @override
  String stichwortFrageText(int gesamt, int vorhanden) {
    return 'The list contains $gesamt terms, $vorhanden of them exist already.';
  }

  @override
  String stichwortOrdnung(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl category terms in square brackets are skipped; Lightroom does not write such terms into photos.',
      one:
          'One category term in square brackets is skipped; Lightroom does not write such terms into photos.',
    );
    return '$_temp0';
  }

  @override
  String stichwortSynonyme(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other:
          '$anzahl synonyms are not taken over because Photo Vault has no synonyms.',
      one: 'One synonym is not taken over because Photo Vault has no synonyms.',
    );
    return '$_temp0';
  }

  @override
  String get stichwortAnlegen => 'Create';

  @override
  String stichwortAngelegt(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl keywords created.',
      one: 'One keyword created.',
    );
    return '$_temp0';
  }

  @override
  String get stichwortNichtsNeues =>
      'All terms of the list already exist as keywords.';

  @override
  String get stichwortLeer => 'The file contains no keyword list.';

  @override
  String stichwortGespeichert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl keywords',
      one: 'One keyword',
    );
    return '$_temp0 saved.';
  }

  @override
  String get stichwortKeine => 'There are no keywords yet.';

  @override
  String stichwortFehler(String fehler) {
    return 'That did not work: $fehler';
  }

  @override
  String get viewerFokusZeigen => 'Show focus point';

  @override
  String get viewerFokusVerbergen => 'Hide focus point';

  @override
  String viewerFokusQuelle(String quelle) {
    return 'Focus point from $quelle';
  }

  @override
  String get viewerKeinFokus => 'The file contains no focus point';

  @override
  String get viewerFokusNurOriginal =>
      'The focus point exists only for the original, not for an edited version';

  @override
  String get werkzAusrichtungTitel => 'Find rotated photos';

  @override
  String get werkzAusrichtungText =>
      'Finds photos whose content is sideways or upside down, such as scanned prints, and rotates the ones you confirm.';

  @override
  String get ausrTitel => 'Find rotated photos';

  @override
  String get ausrText =>
      'Photo Vault recognizes the orientation from faces: in an upright photo the eyes are above the mouth. Photos without a face therefore get no suggestion. Nothing is rotated until you confirm, and it works like Develop: the original stays unchanged.';

  @override
  String get ausrNurOhneGesichter => 'Only photos without detected faces';

  @override
  String get ausrNurOhneGesichterText =>
      'A rotated photo slips through face detection on import. These are far fewer photos, so the search is faster.';

  @override
  String get ausrSuchen => 'Search';

  @override
  String ausrFortschritt(int erledigt, int gesamt) {
    return '$erledigt of $gesamt';
  }

  @override
  String get ausrKeine => 'No rotated photos found.';

  @override
  String ausrGefunden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos are probably the wrong way round',
      one: 'One photo is probably the wrong way round',
    );
    return '$_temp0';
  }

  @override
  String ausrUmGrad(int grad) {
    return 'rotate $grad° clockwise';
  }

  @override
  String ausrDrehen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Rotate $anzahl photos',
      one: 'Rotate one photo',
    );
    return '$_temp0';
  }

  @override
  String get ausrDrehenHinweis =>
      'Photos already edited in Develop are not included; rotate them there.';

  @override
  String ausrGedreht(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl photos rotated.',
      one: 'One photo rotated.',
    );
    return '$_temp0';
  }

  @override
  String ausrGedrehtMitFehlern(int gedreht, int fehler) {
    String _temp0 = intl.Intl.pluralLogic(
      gedreht,
      locale: localeName,
      other: '$gedreht photos rotated',
      one: 'One photo rotated',
    );
    String _temp1 = intl.Intl.pluralLogic(
      fehler,
      locale: localeName,
      other: '$fehler failed',
      one: 'one failed',
    );
    return '$_temp0, $_temp1.';
  }

  @override
  String get ausrKeinModell =>
      'This needs face detection. Download it under Settings → Models.';

  @override
  String get entwMaskeSchaerfe => 'Blur ← → Sharpness';

  @override
  String get zweitLeer => 'Select a photo in the main window.';

  @override
  String get zweitfensterTitel => 'Photo Vault – Culling';

  @override
  String get viewerZweitfensterOeffnen => 'Show on second screen (Z)';

  @override
  String get viewerZweitfensterSchliessen => 'Close second screen (Z)';

  @override
  String get kuerzelZweitfenster => 'Open or close the second window or screen';

  @override
  String get wanderartGipfel => 'Peak';

  @override
  String get wanderartSattel => 'Saddle';

  @override
  String get wanderartAussicht => 'Viewpoint';

  @override
  String get wanderartHuette => 'Hut';

  @override
  String get wanderartSchutzhuette => 'Shelter';

  @override
  String get wanderartQuelle => 'Spring';

  @override
  String get wanderartWasserfall => 'Waterfall';

  @override
  String get wanderartWegweiser => 'Guidepost';

  @override
  String get wanderartRuine => 'Ruin';

  @override
  String get wanderpunktHier => 'taken here';

  @override
  String wanderpunktEntfernt(String abstand) {
    return '$abstand away';
  }

  @override
  String get feiertagSilvester => 'New Year\'s Eve';

  @override
  String get feiertagOstern => 'Easter';

  @override
  String get feiertagPfingsten => 'Pentecost';

  @override
  String get feiertagWeihnachten => 'Christmas';

  @override
  String erinnerungenFeiertag(String fest) {
    return '$fest over the years';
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
      other: '$jahre years',
      one: '1 year',
    );
    return '$fest $von–$bis · $_temp0';
  }

  @override
  String get infoTagVorschlaege => 'Suggestions from similar photos';

  @override
  String infoTagVorschlagHinweis(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'On $n similar photos',
      one: 'On 1 similar photo',
    );
    return '$_temp0';
  }

  @override
  String personVorDerGeburt(int n, String jahr) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos are',
      one: '1 photo is',
    );
    return '$_temp0 dated before the year of birth $jahr – check the date, the assignment or the date of birth.';
  }

  @override
  String get personVorDerGeburtZeigen => 'Show';

  @override
  String get fremdesBildSuchen =>
      'Search with a picture: do we have it already?';

  @override
  String get fremdesBildTitel => 'Do we have it already?';

  @override
  String get fremdesBildUnlesbar => 'The picture cannot be read.';

  @override
  String get fremdesBildGleich =>
      'Yes – this exact file is already in the library.';

  @override
  String get fremdesBildFastGleich =>
      'Probably – the same picture is in the library in another size or version.';

  @override
  String get fremdesBildNicht => 'No, this picture is not in the library.';

  @override
  String get fremdesBildOhneBildsuche =>
      'Without image search only an identical file can be found.';

  @override
  String get fremdesBildNurPruefsumme =>
      'The image could not be read. Only an identical file could be checked.';

  @override
  String get fremdesBildGleichKopf => 'The same file';

  @override
  String get fremdesBildFastGleichKopf => 'Probably the same picture';

  @override
  String get fremdesBildAehnlichKopf => 'Similar photos';

  @override
  String get albumVorschlaegeOeffnen => 'Suggest matching photos';

  @override
  String albumVorschlaegeTitel(String album) {
    return 'Matches “$album”';
  }

  @override
  String get albumVorschlaegeKeine =>
      'No matching photos found. Suggestions need image search and photos that look like the ones in the album.';

  @override
  String get albumVorschlaegeHinweis =>
      'Photos that look like the ones in the album – first those from the same period or with the same people. Ticked photos are added to the album.';

  @override
  String get albumVorschlagZeitraum => 'From the album\'s period';

  @override
  String get albumVorschlagPersonen => 'With people from the album';

  @override
  String get albumVorschlaegeAlleWaehlen => 'Select all';

  @override
  String get albumVorschlaegeKeinesWaehlen => 'Select none';

  @override
  String albumVorschlaegeHinzufuegen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Add $n photos',
      one: 'Add 1 photo',
      zero: 'Add',
    );
    return '$_temp0';
  }

  @override
  String get gesichterwahlTitel => 'Which faces should be hidden?';

  @override
  String get gesichterwahlAlle => 'All faces';

  @override
  String get gesichterwahlGezielt => 'Only some';

  @override
  String get gesichterwahlKennzeichen => 'Licence plates are always hidden.';

  @override
  String get gesichterwahlUnbenannte =>
      'Faces without a name (such as strangers in the background)';

  @override
  String get gesichterwahlKinderUnter => 'Children under';

  @override
  String gesichterwahlJahre(int n) {
    return '$n years';
  }

  @override
  String get gesichterwahlKinderHinweis =>
      'Based on the person\'s date of birth and the date taken; without a date of birth the face stays visible.';

  @override
  String get gesichterwahlPersonen => 'These people:';

  @override
  String get gesichterwahlWeiter => 'Continue';

  @override
  String get kalenderTitel => 'Photo calendar (PDF)';

  @override
  String get kalenderText =>
      'Twelve months with one photo each, with birthdays, wedding anniversaries and memorial days';

  @override
  String kalenderDateiname(int jahr) {
    return 'Photo calendar $jahr';
  }

  @override
  String get kalenderWirdErstellt => 'Creating photo calendar …';

  @override
  String kalenderFertig(String datei) {
    return 'Photo calendar saved: $datei';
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
    return '† $name – $jahre y';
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
          '$anzahl photos; each goes into the month it was taken in where possible.',
      one: 'One photo for every month.',
    );
    return '$_temp0';
  }

  @override
  String get kalenderJahr => 'Year';

  @override
  String get kalenderDeckblatt => 'Cover title (empty: no cover)';

  @override
  String get kalenderErstellen => 'Create';

  @override
  String get damalsTitel => 'Then and now';

  @override
  String damalsAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos from here in other years',
      one: 'One photo from here in another year',
    );
    return '$_temp0';
  }

  @override
  String get damalsHinweis =>
      'Photos from the same place, at least five years apart – the most similar view first. Choose one to see both side by side.';

  @override
  String damalsFrueher(int jahr, int jahre) {
    return '$jahr · $jahre years earlier';
  }

  @override
  String damalsSpaeter(int jahr, int jahre) {
    return '$jahr · $jahre years later';
  }

  @override
  String get lebenslaufTaufe => 'Baptism';

  @override
  String get lebenslaufEinschulung => 'First day of school';

  @override
  String get lebenslaufVorschlaege => 'Suggestions from the photos';

  @override
  String get lebenslaufVorschlaegeHinweis =>
      'Recognised from the picture, the age and who is in the photos. Nothing is added without you.';

  @override
  String lebenslaufVorschlag(String ereignis, String datum) {
    return '$ereignis on $datum?';
  }

  @override
  String get lebenslaufVorschlagEintragen => 'Add';

  @override
  String get lebenslaufVorschlagVerwerfen => 'No';

  @override
  String get sprachnotizAnhaengen => 'Attach voice note …';

  @override
  String get sprachnotizWaehlen =>
      'Choose a recording (such as a voice memo from your phone)';

  @override
  String get sprachnotizLaeuft => 'Transcribing …';

  @override
  String get sprachnotizEntfernen => 'Remove spoken text';

  @override
  String get sprachnotizModellFehlt =>
      'Voice notes need the speech recognition model. You can download it under Settings → AI models.';

  @override
  String get sprachnotizNichtsGehoert =>
      'No speech could be heard in the recording.';

  @override
  String get sprachnotizFertig => 'Voice note attached – it is now searchable.';

  @override
  String sprachnotizGekuerzt(int minuten) {
    return 'Voice note attached. Only the first $minuten minutes of the recording were transcribed.';
  }

  @override
  String sprachnotizFehler(String fehler) {
    return 'Voice note failed: $fehler';
  }

  @override
  String get gpxAusBibliothek => 'Choose a recorded track …';

  @override
  String get gpxKeineSpuren =>
      'There is no track with timestamps in the library yet. Record one in the phone app under “Record route”, or read a GPX file.';

  @override
  String get unpassendOeffnen => 'Check faces – worst fits first';

  @override
  String unpassendTitel(String name) {
    return 'Check faces of $name';
  }

  @override
  String unpassendHinweis(String name) {
    return 'The faces that fit the rest of $name\'s faces least come first; the number is their similarity. Select what is not $name and detach it. Double-click shows the photo, the star marks an automatic assignment.';
  }

  @override
  String unpassendLoesen(int anzahl, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Detach $anzahl faces from $name',
      one: 'Detach one face from $name',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String unpassendGeloest(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl faces are unnamed again.',
      one: 'One face is unnamed again.',
    );
    return '$_temp0';
  }

  @override
  String unpassendKeine(String name) {
    return '$name has no faces with recognition data yet.';
  }
}
