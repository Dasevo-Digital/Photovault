// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppTexteEn extends AppTexte {
  AppTexteEn([String locale = 'en']) : super(locale);

  @override
  String get appTitel => 'Photo Vault';

  @override
  String get abbrechen => 'Cancel';

  @override
  String get weiter => 'Continue';

  @override
  String get kopieren => 'Copy';

  @override
  String get navZeitleiste => 'Photos';

  @override
  String get navSuche => 'Search';

  @override
  String get navAlben => 'Albums';

  @override
  String get navPersonen => 'People';

  @override
  String get navKarte => 'Map';

  @override
  String get navBibliothek => 'Library';

  @override
  String get bibFavoriten => 'Favorites';

  @override
  String get bibPapierkorb => 'Trash';

  @override
  String get bibAlle => 'All';

  @override
  String get bibArchiv => 'Archive';

  @override
  String get bibArchivLeer => 'Nothing in the archive.';

  @override
  String get bibFavoritenLeer => 'No favorites yet.';

  @override
  String get bibPapierkorbLeer => 'The trash is empty.';

  @override
  String get bibPapierkorbLeeren => 'Empty trash';

  @override
  String get bibEndgueltig => 'Delete permanently';

  @override
  String bibEndgueltigTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Delete $n items permanently?',
      one: 'Delete the item permanently?',
    );
    return '$_temp0';
  }

  @override
  String get bibEndgueltigText =>
      'This cannot be undone and applies on all devices.';

  @override
  String get bibEndgueltigServerZuAlt =>
      'The server cannot delete permanently yet. Please update the server first.';

  @override
  String get bibEndgueltigFehler => 'Permanent deletion failed.';

  @override
  String get bibPapierkorbHinweis =>
      'Long-press to select – then restore or delete permanently.';

  @override
  String get zeitleisteLeer =>
      'No photos yet. Whatever reaches the server appears here.';

  @override
  String get albenLeer => 'No albums yet.';

  @override
  String get personenLeer =>
      'No named people yet. Name a face under “Unnamed” or in the viewer with “Show faces”.';

  @override
  String get karteLeer => 'No photos with a location yet.';

  @override
  String get karteNurUeberServer =>
      'Map tiles come from your server, which isn\'t providing any right now.';

  @override
  String karteFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get abgemeldetHinweis =>
      'This device was signed out on the server. Sign out under “Account” and connect again.';

  @override
  String offline(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Server unreachable – $n changes waiting',
      one: 'Server unreachable – 1 change waiting',
    );
    return '$_temp0';
  }

  @override
  String get sucheInhalt => 'Content';

  @override
  String get sucheText => 'Text';

  @override
  String get sucheHinweisInhalt => 'e.g. beach at sunset, summer 2019, 4 stars';

  @override
  String get sucheHinweisText => 'Tag, place, person, description, file name …';

  @override
  String get angabenSchlagwortUmbenennen => 'Rename tag';

  @override
  String get angabenSchlagwortUmbenennenFeld =>
      'New name – applies to every photo with this tag';

  @override
  String angabenSchlagwortVorhanden(String name) {
    return 'A tag named “$name” already exists.';
  }

  @override
  String get schlagwortHinzufuegen => 'Add tag';

  @override
  String get schlagwortFeld => 'Tag';

  @override
  String get schlagwortAnheften => 'Add';

  @override
  String schlagwortEntfernen(String name) {
    return 'Remove “$name”';
  }

  @override
  String schlagwoerterTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Tags of $n items',
      one: 'Tags of 1 item',
    );
    return '$_temp0';
  }

  @override
  String get schlagwoerterKeine => 'No tags yet.';

  @override
  String farbeTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Color label for $n items',
      one: 'Color label for 1 item',
    );
    return '$_temp0';
  }

  @override
  String get farbeKeine => 'No color';

  @override
  String get farbeRot => 'Red';

  @override
  String get farbeGelb => 'Yellow';

  @override
  String get farbeGruen => 'Green';

  @override
  String get farbeBlau => 'Blue';

  @override
  String get farbeViolett => 'Purple';

  @override
  String get angabenUmbenennen => 'Rename';

  @override
  String get sucheKeinModell =>
      'The server cannot search by content (no model). Showing the text search instead.';

  @override
  String get sucheInhaltOhneServer =>
      'Searching by image content needs the server, which cannot be reached right now. Showing the text search instead.';

  @override
  String get sucheFehler => 'The search did not work.';

  @override
  String get sucheNichts => 'Nothing found.';

  @override
  String get sucheSatzGelesen => 'Read as filters:';

  @override
  String get sucheSatzWoertlich => 'Search literally';

  @override
  String get betrachterFavorit => 'Favorite';

  @override
  String get betrachterTeilen => 'Share';

  @override
  String get betrachterAngaben => 'Details';

  @override
  String get betrachterPapierkorb => 'Move to trash';

  @override
  String get betrachterPapierkorbTitel => 'Move to trash?';

  @override
  String get betrachterPapierkorbText =>
      'The item disappears everywhere – on the computer too. It can be restored from the trash on the computer.';

  @override
  String get betrachterLaedtOriginal => 'Loading the original …';

  @override
  String get betrachterNichtGeladen =>
      'Could not be loaded – is the server reachable?';

  @override
  String get betrachterWirdUmgewandelt =>
      'Converting the video for this device …';

  @override
  String get betrachterLiveAbspielen => 'Play Live Photo';

  @override
  String get betrachterBeschreibungKi => 'Description by image recognition';

  @override
  String get kontoTitel => 'Account';

  @override
  String kontoKontoGeraet(String konto, String geraet) {
    return 'Account $konto · device $geraet';
  }

  @override
  String get kontoVerbindet => 'Connecting …';

  @override
  String get kontoAbgeglichen => 'In sync';

  @override
  String get kontoImHeimnetz => 'Connected via the home network';

  @override
  String get kontoVonAussen => 'Connected from outside';

  @override
  String serverSicherungStand(String wann) {
    return 'Server backup: last $wann';
  }

  @override
  String get serverSicherungWarnung =>
      'The server backup needs attention – on the computer under Settings → Server.';

  @override
  String get serverSicherungOffen =>
      'The server backup is not set up yet – on the computer under Settings → Server.';

  @override
  String speicherStand(String frei, String gesamt) {
    return 'Storage on the server: $frei free of $gesamt';
  }

  @override
  String speicherKnapp(String frei) {
    return 'The server is running low on storage: $frei left.';
  }

  @override
  String get speicherVoll =>
      'The server storage is full. It accepts new photos again once space is freed.';

  @override
  String kontingentStand(String belegt, String grenze) {
    return 'Your account: $belegt of $grenze used';
  }

  @override
  String kontingentKnapp(String belegt, String grenze) {
    return 'Your account is almost full: $belegt of $grenze used.';
  }

  @override
  String kontingentVoll(String grenze) {
    return 'Your account has reached its storage limit ($grenze). The server accepts new photos again once space is freed.';
  }

  @override
  String kontoSendet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n changes going to the server',
      one: '1 change going to the server',
    );
    return '$_temp0';
  }

  @override
  String get kontoAbmelden => 'Sign out';

  @override
  String get kontoAbmeldenHinweis =>
      'Deletes the copy on this device; everything stays on the server.';

  @override
  String get kontoAbmeldenTitel => 'Sign out?';

  @override
  String get kontoAbmeldenText =>
      'The device signs out from the server and deletes its library copy and all downloaded pictures. Pending changes and saved conflicts will be lost. The device remembers what the backup has already done and how it is set up, for when you sign in to the same account again.';

  @override
  String get geraetVorgabe => 'Phone';

  @override
  String get geraetVorgabeTablet => 'Tablet';

  @override
  String get anmeldenTitel => 'Connect to server';

  @override
  String get anmeldenErklaerung =>
      'The app shows the library of your Photo Vault server – with timeline, search, albums, people and map, even offline.';

  @override
  String get anmeldenAdresse => 'Server address';

  @override
  String get anmeldenAdresseHinweis => 'e.g. photos.example.com';

  @override
  String get anmeldenName => 'Name';

  @override
  String get anmeldenPasswort => 'Password';

  @override
  String get anmeldenGeraet => 'Name of this device';

  @override
  String get anmeldenAnmelden => 'Sign in';

  @override
  String get anmeldenNichtErreichbar => 'No server responds at this address.';

  @override
  String get anmeldenKeinServer =>
      'No Photo Vault server of a matching version responds there.';

  @override
  String get anmeldenNurHttps =>
      'Unencrypted (http://) only on your own network – please use https:// for an address on the internet.';

  @override
  String get anmeldenFalsch => 'Name, password or code is wrong.';

  @override
  String anmeldenGebremst(int sekunden) {
    return 'Too many failed attempts – please try again in $sekunden seconds.';
  }

  @override
  String get anmeldenCodeTitel => 'Code from the authenticator app';

  @override
  String get anmeldenCodeHinweis =>
      'Six digits – or one of the recovery codes.';

  @override
  String get anmeldenBestaetigen => 'Confirm';

  @override
  String get anmeldenTotpTitel => 'Set up two-factor sign-in';

  @override
  String get anmeldenTotpText =>
      'Add the secret to your authenticator app – with the button or by typing it – and then enter the first code.';

  @override
  String get anmeldenTotpOeffnen => 'Open in authenticator app';

  @override
  String get anmeldenCodesTitel => 'Recovery codes';

  @override
  String get anmeldenCodesText =>
      'Each code works once if the device with the authenticator app is missing. Store them safely now – they will not be shown again.';

  @override
  String get anmeldenLaedt => 'Loading the library from the server …';

  @override
  String anmeldenLaedtMb(int mb) {
    return '$mb MB received';
  }

  @override
  String anmeldenLaedtMbVon(int mb, int gesamt) {
    return '$mb of $gesamt MB';
  }

  @override
  String anmeldenNeuerVersuch(int versuch, int von) {
    return 'Connection lost – trying again ($versuch of $von)';
  }

  @override
  String fehlerTechnisch(String grund) {
    return 'Technical reason: $grund';
  }

  @override
  String get anmeldenErstesTitel => 'Create the first account';

  @override
  String anmeldenErstesText(String name) {
    return 'This server has no account yet. The first one will be created with the name “$name” and the password you just entered. It becomes the administrator and can add more accounts later.';
  }

  @override
  String anmeldenErstesTextOffen(String name) {
    return 'If the server has no account yet, the first one will be created with the name “$name” and the password you just entered. It becomes the administrator and can add more accounts later. The first account can only be created from the home network.';
  }

  @override
  String get anmeldenNeuerServer => 'New server? Create the first account';

  @override
  String get anmeldenPasswortWiederholen => 'Repeat password';

  @override
  String get anmeldenErstesAnlegen => 'Create account and sign in';

  @override
  String get anmeldenPasswortUngleich => 'The two passwords do not match.';

  @override
  String anmeldenPasswortZuKurz(int n) {
    return 'The password needs at least $n characters.';
  }

  @override
  String get anmeldenNameUngueltig =>
      'The name needs 2 to 40 letters, digits, dots, hyphens or underscores.';

  @override
  String get anmeldenErstesNurHeimnetz =>
      'The first account can only be created from the home network, not through access from outside.';

  @override
  String get anmeldenSchonEingerichtet =>
      'The server already has an account now. Please sign in with it.';

  @override
  String get anmeldenZurueck => 'Back to sign-in';

  @override
  String get fehlerAllgemein => 'That did not work.';

  @override
  String get fehlerOhneServer => 'The server cannot be reached right now.';

  @override
  String get fehlerServerOhnePlatz =>
      'The server does not have enough free space to copy the library for this device. Please free up space there and try again.';

  @override
  String get speichern => 'Save';

  @override
  String get entfernen => 'Remove';

  @override
  String get kontenVerwalten => 'Manage accounts';

  @override
  String get kontenVerwaltenHinweis =>
      'Add accounts for the family, set new passwords';

  @override
  String get kontenTitel => 'Accounts on the server';

  @override
  String get kontoAnlegen => 'Add account';

  @override
  String get kontoVerwalter => 'Administrator';

  @override
  String get kontoAlsVerwalter => 'May also manage accounts';

  @override
  String kontoGeraete(int n) {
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
  String kontoBelegt(String groesse) {
    return '$groesse used';
  }

  @override
  String kontoBelegtVon(String belegt, String grenze) {
    return '$belegt of $grenze used';
  }

  @override
  String get kontoMitTotp => 'with TOTP';

  @override
  String get kontoOhneTotp => 'without TOTP';

  @override
  String get kontoGesperrt => 'locked after failed attempts';

  @override
  String get kontoDu => 'your account';

  @override
  String get kontoPasswortSetzen => 'Set new password';

  @override
  String kontoPasswortSetzenText(String name) {
    return 'All devices of “$name” will be signed out.';
  }

  @override
  String get kontoTotpZuruecksetzen => 'Reset TOTP';

  @override
  String kontoTotpZurueckgesetzt(String name) {
    return '“$name” will set up TOTP again at the next sign-in.';
  }

  @override
  String get kontoEntsperren => 'Unlock';

  @override
  String kontoEntfernenTitel(String name) {
    return 'Remove “$name”?';
  }

  @override
  String get kontoEntfernenText =>
      'The account and its devices will be removed. The library with all its photos stays on the server: it is set aside, not deleted, and can only be deleted there by hand.';

  @override
  String get kontoErledigt => 'Done.';

  @override
  String get sicherungTitel => 'Back up camera roll';

  @override
  String get sicherungAn => 'Back up photos from this device';

  @override
  String get sicherungAnHinweis =>
      'New photos and videos go to the server on their own – even when the app is not open.';

  @override
  String get sicherungAus => 'Off';

  @override
  String get sicherungLaeuft => 'Backing up …';

  @override
  String get sicherungVideos => 'Back up videos';

  @override
  String get sicherungNurWlan => 'Wi-Fi only';

  @override
  String get sicherungNurBeimLaden => 'In the background only while charging';

  @override
  String get sicherungAusgeblendeteHinweis =>
      'iOS does not hand hidden photos to this app. To back them up, unhide them in the Photos app first.';

  @override
  String get sicherungAlben => 'Albums';

  @override
  String get sicherungAlleFotos => 'All photos';

  @override
  String sicherungAlbenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFavoritenUebernehmen => 'Keep favorites';

  @override
  String get sicherungFavoritenUebernehmenHinweis =>
      'Photos that are favorites on the phone become favorites in Photo Vault once backed up. Nothing is ever unmarked.';

  @override
  String get sicherungAlbenUebernehmen => 'Keep albums';

  @override
  String get sicherungAlbenUebernehmenKeine => 'None';

  @override
  String sicherungAlbenUebernehmenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n albums',
      one: '1 album',
    );
    return '$_temp0 – new photos are added, nothing is removed';
  }

  @override
  String get sicherungAlbenUebernehmenHinweis =>
      'Each selected phone album becomes an album in Photo Vault – or the one with the same name that already exists there. Backed-up photos are added; the backup never removes anything from an album in Photo Vault.';

  @override
  String get sicherungHinweisIos =>
      'While the app is open, it backs up right away. In the background, iOS lets it work when it sees fit – usually at night while charging.';

  @override
  String get sicherungHinweisAndroid =>
      'While the app is open, it backs up right away; in the background it checks every 15 minutes. Whatever is still missing when you leave the app continues to upload with a notification.';

  @override
  String get sicherungKeinZugriff => 'No access to photos';

  @override
  String get sicherungKeinZugriffHinweis =>
      'Allow it in the device\'s settings.';

  @override
  String get sicherungOhneBenachrichtigung => 'Notifications are off';

  @override
  String get sicherungOhneBenachrichtigungHinweis =>
      'Whatever is still missing when you leave the app keeps uploading – you just won\'t see the progress. Allow them in the device settings.';

  @override
  String get sicherungEinstellungenOeffnen => 'Settings';

  @override
  String get sicherungTeilweise => 'Only selected photos shared';

  @override
  String get sicherungTeilweiseHinweis =>
      'Only what the app may see is backed up.';

  @override
  String get sicherungAuswahlAendern => 'Change selection';

  @override
  String get sicherungWartetWlan => 'Waiting for Wi-Fi';

  @override
  String get sicherungWartetNetz => 'Waiting for a connection';

  @override
  String get sicherungImHintergrund =>
      'The backup is running in the background.';

  @override
  String get sicherungServerVoll =>
      'The server is full – the backup will continue once there is space again.';

  @override
  String get sicherungKontingentVoll =>
      'Your account has reached its storage limit on the server – the backup will continue once there is space. Empty the trash or ask the administrator.';

  @override
  String get sicherungServerWeg =>
      'The server can\'t be reached right now – the backup will try again later.';

  @override
  String get sicherungNochNicht => 'Not backed up yet';

  @override
  String sicherungStand(int sicher, int gesamt) {
    return '$sicher of $gesamt backed up';
  }

  @override
  String sicherungLaedt(String datei) {
    return 'Uploading $datei';
  }

  @override
  String sicherungRest(String zeit) {
    return '$zeit left';
  }

  @override
  String sicherungDateiHochgeladen(String datei, String prozent) {
    return '$datei: $prozent uploaded';
  }

  @override
  String get sicherungDisplayAn =>
      'The screen stays on while this page is open.';

  @override
  String sicherungZuletzt(String zeit) {
    return 'Last run: $zeit';
  }

  @override
  String get sicherungFehler =>
      'The server stopped the backup. It will continue with the next run.';

  @override
  String sicherungProbleme(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items could not be backed up',
      one: '1 item could not be backed up',
    );
    return '$_temp0';
  }

  @override
  String sicherungZeitlupenOhneFassung(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n slow-motion videos play at normal speed in the archive',
      one: '1 slow-motion video plays at normal speed in the archive',
    );
    return '$_temp0';
  }

  @override
  String get sicherungZeitlupenHinweis =>
      'The phone could not create the slowed-down version. The app tries again after a week.';

  @override
  String get sicherungErneut => 'Try again';

  @override
  String get sicherungJetzt => 'Back up now';

  @override
  String get sicherungBenachrichtigungTitel =>
      'Photo Vault is backing up photos';

  @override
  String get sicherungBenachrichtigungText =>
      'Photos and videos are going to the server.';

  @override
  String get sicherungKanal => 'Backup';

  @override
  String get appZuAlt =>
      'The server is newer than this app – please update the app. Nothing syncs until then.';

  @override
  String get serverZuAlt =>
      'The server is older than this app – please update the server. Nothing syncs until then.';

  @override
  String auswahlAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get auswahlAufheben => 'Clear selection';

  @override
  String get auswahlZurueckholen => 'Restore';

  @override
  String get auswahlTagWaehlen => 'Select all from this day';

  @override
  String get auswahlTagAbwaehlen => 'Deselect this day';

  @override
  String get kachelWaehlen => 'Select';

  @override
  String get kachelFoto => 'Photo';

  @override
  String get kachelVideo => 'Video';

  @override
  String get kachelLive => 'Live photo';

  @override
  String get kachelFavorit => 'Favorite';

  @override
  String kachelSterne(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stars',
      one: '1 star',
    );
    return '$_temp0';
  }

  @override
  String kachelFarbe(String farbe) {
    return 'Color label $farbe';
  }

  @override
  String kachelSerie(int n) {
    return 'Burst of $n items';
  }

  @override
  String get kachelOrt => 'with location';

  @override
  String get kachelNurHier => 'only on this device';

  @override
  String kachelVon(String name) {
    return 'from $name';
  }

  @override
  String get bildlaufleiste => 'Scroll bar';

  @override
  String get auswahlArchiv => 'Archive';

  @override
  String auswahlArchiviert(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items archived',
      one: '1 item archived',
    );
    return '$_temp0';
  }

  @override
  String auswahlAusArchiv(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl items unarchived',
      one: '1 item unarchived',
    );
    return '$_temp0';
  }

  @override
  String get auswahlFavorit => 'Favorite';

  @override
  String get auswahlTeilen => 'Share';

  @override
  String get auswahlHerunterladen => 'To device';

  @override
  String get auswahlGast => 'Guest view';

  @override
  String get auswahlPapierkorb => 'Trash';

  @override
  String auswahlPapierkorbTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Move $n photos to the trash?',
      one: 'Move this photo to the trash?',
    );
    return '$_temp0';
  }

  @override
  String get auswahlPapierkorbText =>
      'They disappear everywhere – on the computer too. They can be restored from the trash on the computer.';

  @override
  String get auswahlAlbumTitel => 'Add to album';

  @override
  String get auswahlAlbumNeu => 'New album';

  @override
  String get auswahlAlbumName => 'Album name';

  @override
  String get auswahlAlbumAnlegen => 'Create';

  @override
  String auswahlImAlbum(int n, String album) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos in album “$album”',
      one: '1 photo in album “$album”',
    );
    return '$_temp0';
  }

  @override
  String auswahlGespeichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos saved to this device',
      one: '1 photo saved to this device',
    );
    return '$_temp0';
  }

  @override
  String auswahlSchonAufDemGeraet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n were already on this device.',
      one: '1 was already on this device.',
    );
    return '$_temp0';
  }

  @override
  String get originaleLaden => 'Loading originals';

  @override
  String originaleStand(int n, int gesamt) {
    return '$n of $gesamt';
  }

  @override
  String get originaleBisherigeTeilen => 'Share loaded ones';

  @override
  String originaleNurTeils(int n, int gesamt) {
    return '$n of $gesamt loaded – only these will be shared.';
  }

  @override
  String originaleFehlgeschlagen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n could not be loaded.',
      one: '1 could not be loaded.',
    );
    return '$_temp0';
  }

  @override
  String auswahlNichtAbgelegt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n could not be saved to the device.',
      one: '1 could not be saved to the device.',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKeinZugriff =>
      'No access to the photo library – allow it in the device\'s settings.';

  @override
  String get kontoZwischenspeicher => 'Cache on this device';

  @override
  String kontoZwischenspeicherStand(String belegt, String grenze) {
    return '$belegt of $grenze – photos and videos you have viewed, in every version. Tap to set the limit.';
  }

  @override
  String kontoZwischenspeicherOhneGrenzeStand(String belegt) {
    return '$belegt, no limit – photos and videos you have viewed, in every version. Tap to set the limit.';
  }

  @override
  String get kontoZwischenspeicherLeeren => 'Clear';

  @override
  String get kontoZwischenspeicherGrenze => 'Use at most';

  @override
  String get kontoZwischenspeicherOhneGrenze => 'No limit';

  @override
  String get kontoMiniaturen => 'Thumbnails offline';

  @override
  String kontoMiniaturenAn(String belegt) {
    return '$belegt – on Wi-Fi, the phone downloads all thumbnails so the timeline, albums and people show pictures without a connection.';
  }

  @override
  String kontoMiniaturenStand(String belegt, int vorhanden, int gesamt) {
    return '$belegt, $vorhanden of $gesamt downloaded – on Wi-Fi, the phone downloads all thumbnails so the timeline, albums and people show pictures without a connection.';
  }

  @override
  String kontoMiniaturenAus(String belegt) {
    return '$belegt – thumbnails are downloaded when they appear on screen.';
  }

  @override
  String get kontoMiniaturenEntfernen => 'Remove downloaded thumbnails';

  @override
  String get erinnerungenTitel => 'Memories';

  @override
  String erinnerungenVorJahren(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String erinnerungenMonatVorJahren(String monat, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years ago',
      one: '1 year ago',
    );
    return '$monat $_temp0';
  }

  @override
  String erinnerungenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFreigeben => 'Free up space';

  @override
  String get sicherungFreigebenHinweis =>
      'Delete backed-up photos from this device – they stay on the server.';

  @override
  String get sicherungFreigebenHinweisIos =>
      'Delete backed-up photos from this device – they stay on the server. With iCloud Photos they also go from iCloud and your other devices.';

  @override
  String get sicherungFreigebenGesperrt =>
      'Only available while syncing with the server works. Otherwise there is no way to check that the photos are still there.';

  @override
  String sicherungFreigebenUngeprueft(String grund) {
    return 'Nothing deleted: the server could not confirm what it still has. $grund';
  }

  @override
  String get sicherungFreigebenSucht => 'Looking for backed-up photos …';

  @override
  String get sicherungFreigebenNichts =>
      'Nothing to free up: what is on the server is already off the device – or not backed up yet.';

  @override
  String sicherungFreigebenTitel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Delete $n photos from this device?',
      one: 'Delete 1 photo from this device?',
    );
    return '$_temp0';
  }

  @override
  String get sicherungFreigebenText =>
      'Only photos that are unchanged and safely on the server.';

  @override
  String get sicherungFreigebenLoeschen => 'Delete';

  @override
  String get sicherungFreigebenAlter => 'Older than';

  @override
  String get sicherungFreigebenAlter30Tage => '30 days';

  @override
  String get sicherungFreigebenAlter3Monate => '3 months';

  @override
  String get sicherungFreigebenAlter1Jahr => '1 year';

  @override
  String get sicherungFreigebenAlterAlle => 'All';

  @override
  String get sicherungFreigebenArt => 'Items';

  @override
  String get sicherungFreigebenFotos => 'Photos';

  @override
  String get sicherungFreigebenVideos => 'Videos';

  @override
  String get sicherungFreigebenBeides => 'Both';

  @override
  String get sicherungFreigebenFavoriten => 'Keep favorites';

  @override
  String get sicherungFreigebenFavoritenHinweis =>
      'Marked as favorite on the device or in Photo Vault';

  @override
  String get sicherungFreigebenAlben => 'Keep these albums';

  @override
  String get sicherungFreigebenKeineAlben => 'No albums on the device';

  @override
  String sicherungFreigebenAlbenFehler(String grund) {
    return 'The albums could not be read – so nothing will be deleted. $grund';
  }

  @override
  String sicherungFreigebenVorschau(int n, String groesse) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items, about $groesse',
      one: '1 item, about $groesse',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String sicherungFreigebenNurIcloud(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'For $n items only a preview is on this device and the original is in iCloud: they free hardly any space and are not counted above.',
      one:
          'For 1 item only a preview is on this device and the original is in iCloud: it frees hardly any space and is not counted above.',
    );
    return '$_temp0';
  }

  @override
  String sicherungFreigegeben(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos deleted from this device',
      one: '1 photo deleted from this device',
      zero: 'Nothing deleted',
    );
    return '$_temp0';
  }

  @override
  String get lokalNochNichtGesichert =>
      'Only on this device – not on the server yet';

  @override
  String get lokalJetztSichern => 'Back up now';

  @override
  String lokalAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos only on this device',
      one: '1 photo only on this device',
    );
    return '$_temp0';
  }

  @override
  String get kontoFassung => 'Version';

  @override
  String get kontoUnterstuetzen => 'Support Photo Vault';

  @override
  String get kontoUnterstuetzenText =>
      'Free and without ads – if you like, buy a coffee on Ko-fi.';

  @override
  String kontoFassungText(String app, String server) {
    return 'App $app · server $server';
  }

  @override
  String get bibReisen => 'Trips';

  @override
  String get reisenLeer => 'No trips yet.';

  @override
  String get aktivitaetenTitel => 'Activities';

  @override
  String get aktivitaetenLeer => 'No activities yet.';

  @override
  String anzahlAufnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String gehoertZu(String reise) {
    return 'Part of: $reise';
  }

  @override
  String ortWeitere(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more places',
      one: 'one more place',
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
  String get keineRoute => 'Too few located photos for a route.';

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
  String get angabenTitel => 'Details';

  @override
  String angabenHerkunftPartner(String name) {
    return 'From the library of $name';
  }

  @override
  String angabenHerkunftAlbum(String album, String name) {
    return 'From the album “$album” by $name';
  }

  @override
  String angabenHerkunftAm(String tag) {
    return 'Saved to your library on $tag';
  }

  @override
  String get angabenDatumGeschaetzt => 'Date estimated';

  @override
  String get angabenBearbeitet => 'edited';

  @override
  String get angabenStandortBekannt => 'Location known';

  @override
  String get angabenGeerbt => 'taken from a neighbouring photo';

  @override
  String get angabenOhneKoordinaten => 'without coordinates';

  @override
  String get angabenBeschreibung => 'Description';

  @override
  String get angabenSpeichern => 'Save';

  @override
  String get angabenGespeichert => 'Saved';

  @override
  String angabenAutomatisch(String text) {
    return 'Automatic: $text';
  }

  @override
  String get angabenKiUebernehmen => 'Use as description';

  @override
  String angabenSterne(int i) {
    return '$i of 5';
  }

  @override
  String angabenSerie(int n) {
    return 'Stack with $n items';
  }

  @override
  String get angabenFormate => 'Formats – tap one to share it';

  @override
  String angabenFassungTeilen(String name) {
    return 'Share $name';
  }

  @override
  String get appSperreTitel => 'App lock';

  @override
  String get appSperreText =>
      'Face ID, Touch ID or the device passcode before the app shows anything. Applies to this device only; background backup keeps running.';

  @override
  String get appSperreSofort => 'Immediately';

  @override
  String appSperreMinuten(int n) {
    return 'After $n min';
  }

  @override
  String get appSperreGrund => 'Unlock Photo Vault';

  @override
  String get appSperreGesperrt => 'Photo Vault is locked';

  @override
  String get gastTitel => 'Start guest view?';

  @override
  String gastText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Only these $n items can be seen',
      one: 'Only this item can be seen',
    );
    return '$_temp0 – without sharing, deleting and details. To end it, the device asks for Face ID, fingerprint or passcode.';
  }

  @override
  String get gastTippIos =>
      'To keep anyone from leaving the app: “Guided Access” in Settings under Accessibility.';

  @override
  String get gastTippAndroid =>
      'To keep anyone from leaving the app: “App pinning” in Settings under Security.';

  @override
  String get gastStarten => 'Start';

  @override
  String get gastBeenden => 'End guest view';

  @override
  String get gastBeendenGrund => 'End guest view';

  @override
  String get gastOhneSperre =>
      'Guest view needs a screen lock (passcode, Face ID or fingerprint) – otherwise anyone could end it.';

  @override
  String get appSperreEntsperren => 'Unlock';

  @override
  String get appSperreNichtVerfuegbar =>
      'This device has neither Face ID nor Touch ID nor a passcode set up.';

  @override
  String angabenVarianten(Object n) {
    return '$n versions of this photo';
  }

  @override
  String get angabenText => 'Recognized text';

  @override
  String get angabenTranskript => 'Transcript';

  @override
  String angabenImportiert(String datum) {
    return 'Imported $datum';
  }

  @override
  String angabenSerieTitel(int n) {
    return 'Stack · $n items';
  }

  @override
  String angabenVariantenTitel(Object n) {
    return 'Versions · $n files';
  }

  @override
  String get bibStatistik => 'Statistics';

  @override
  String get statLeer => 'No photos or videos in the library yet.';

  @override
  String get statInsgesamt => 'Total items';

  @override
  String get statFotos => 'Photos';

  @override
  String get statVideos => 'Videos';

  @override
  String get statFavoriten => 'Favorites';

  @override
  String get statSpeicher => 'Storage';

  @override
  String get statPapierkorb => 'In the trash';

  @override
  String get statGesperrt => 'Locked folder';

  @override
  String get statProJahr => 'Photos & videos per year';

  @override
  String get statProMonat => 'Seasonality – items per month';

  @override
  String get statKameras => 'Most used cameras';

  @override
  String get bibDuplikate => 'Duplicates';

  @override
  String get bibAufraeumen => 'Clean up';

  @override
  String get aufrText =>
      'Lists to go through: screenshots, received images, blurry photos, the largest videos and month by month. Keep, archive or trash each photo.';

  @override
  String get aufrListeBildschirmfotos => 'Screenshots';

  @override
  String get aufrListeEmpfangen => 'Received';

  @override
  String get aufrListeUnscharf => 'Blurry';

  @override
  String get aufrListeGrosseVideos => 'Largest videos';

  @override
  String get aufrListeMonat => 'Month by month';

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
  String get aufrBehalten => 'Keep';

  @override
  String get aufrArchiv => 'Archive';

  @override
  String get aufrPapierkorb => 'Trash';

  @override
  String get aufrSpaeter => 'Later';

  @override
  String get aufrRueckgaengig => 'Undo';

  @override
  String get aufrWischen =>
      'Swipe: right to keep, up to archive, left to trash.';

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
  String get duplAehnlichkeit => 'Similarity';

  @override
  String get duplSuchen => 'Search';

  @override
  String get duplSucht => 'Searching …';

  @override
  String duplAlle(int n) {
    return '$n copies to the trash';
  }

  @override
  String get duplKeineEinbettungen =>
      'No image embeddings yet – the analysis on the server has to run first.';

  @override
  String duplKeine(String p) {
    return 'No duplicates at $p similarity.';
  }

  @override
  String duplAusnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n pairs are excluded.',
      one: 'One pair is excluded.',
    );
    return '$_temp0';
  }

  @override
  String duplGruppen(int n, String p) {
    return '$n groups at $p similarity. The outlined photo would be kept when cleaning up; groups with several favorites or ratings stay untouched.';
  }

  @override
  String get duplKeineDuplikate => 'Not duplicates';

  @override
  String duplNurVonHand(int n) {
    return '$n items · several marked, by hand only';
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
  String duplAlleFrage(int n, int g) {
    return 'Move $n copies from $g groups to the trash? In each group the outlined photo stays.';
  }

  @override
  String get bibEinstellungen => 'Settings';

  @override
  String get einstTitel => 'Library settings';

  @override
  String get einstHinweis =>
      'These settings are stored in the library and apply to all connected devices.';

  @override
  String get einstSprache => 'Language of this app';

  @override
  String get einstSpracheHinweis => 'Applies to this device only.';

  @override
  String get einstAutomatisch => 'Automatic';

  @override
  String get einstHdrAnzeigen => 'Show HDR';

  @override
  String get einstHdrAnzeigenHinweis =>
      'Photos with a gain map – the HDR shots of recent phones – appear as bright as in the Photos app, as long as they are not zoomed and no face frames are shown. The viewer loads the original for this. Applies to this device only.';

  @override
  String get einstVideosMobil => 'Videos on mobile data';

  @override
  String get einstVideosMobilHinweis =>
      'On the go, “Data saver” plays a small version from the server (about 720p), “Normal” the original and only very large videos scaled down, “Original” always the original file. On Wi-Fi like “Normal”. Applies to this device only.';

  @override
  String get einstVideosSparsam => 'Data saver';

  @override
  String get einstVideosNormal => 'Normal';

  @override
  String get einstVideosOriginal => 'Original';

  @override
  String get einstGespeichert => 'Saved.';

  @override
  String get einstNach => 'after';

  @override
  String get einstTagen => 'days';

  @override
  String einstAb(String p) {
    return 'from $p';
  }

  @override
  String get einstPapierkorb => 'Empty trash automatically';

  @override
  String get einstPapierkorbText =>
      'Permanently deletes items in the trash after the period – irreversibly.';

  @override
  String get einstVorschlaege => 'Accept confident suggestions automatically';

  @override
  String get einstVorschlaegeText =>
      'Recognised faces at or above this confidence are assigned without asking and marked as such, as are whole groups in which every face points to the same person; uncertain ones remain suggestions.';

  @override
  String get einstFormateStapeln =>
      'Stack the same photo in different file formats';

  @override
  String get einstFormateStapelnText =>
      'If a photo exists as both HEIC and JPG or RAW and JPG, the timeline shows one version. The others stay behind it. Switching this off shows them separately again.';

  @override
  String get einstAuswerten => 'Run AI analysis automatically after import';

  @override
  String get einstAuswertenText =>
      'New items are analysed right away: faces, image content, text, keywords.';

  @override
  String get einstUebersetzen => 'Translate search and keywords';

  @override
  String get einstUebersetzenText =>
      'Searches in German and English at once and keeps keywords in both languages.';

  @override
  String get einstBeschreibungenDeutsch => 'Image descriptions in German';

  @override
  String get einstBeschreibungenDeutschText =>
      'The automatic image description is written in English. When on, the server also translates it into German, including existing ones. Search finds both.';

  @override
  String get einstSchuetzen => 'Protect private metadata';

  @override
  String get einstSchuetzenText =>
      'Newly locked items also store location, description and text encrypted.';

  @override
  String get einstSchwelle => 'Face recognition threshold';

  @override
  String get einstSchwelleText =>
      'How similar a face must be to be suggested for a person. Higher means more cautious.';

  @override
  String get verwAuswertungRuht => 'Analysis: nothing pending';

  @override
  String get verwAuswertungStartet => 'Analysis running …';

  @override
  String verwAuswertungLaeuft(
    String stufe,
    int nr,
    int von,
    int erledigt,
    int gesamt,
  ) {
    return 'Analysis running: $stufe ($nr/$von), $erledigt of $gesamt';
  }

  @override
  String get verwAnstossen => 'Start analysis';

  @override
  String get verwJetztSichern => 'Back up now';

  @override
  String get bibStammbaum => 'Family tree';

  @override
  String get bibEntdecken => 'Explore';

  @override
  String get bibVerwalten => 'Manage';

  @override
  String get baumPerson => 'Person';

  @override
  String get baumLebensbaum => 'Life tree';

  @override
  String baumOhneVerwandtschaft(String name) {
    return '$name (no relatives)';
  }

  @override
  String get baumKeinePersonen =>
      'No people yet. Add them on the computer under People and Family tree.';

  @override
  String get baumKeineVerwandtschaft =>
      'No relatives are recorded for this person yet – that is done on the computer in the family tree.';

  @override
  String baumVerschwiegen(int n) {
    return '$n households no longer fit in the picture.';
  }

  @override
  String get lbStil => 'Style';

  @override
  String get lbPergament => 'Parchment';

  @override
  String get lbLandschaft => 'Landscape';

  @override
  String get lbWappen => 'Heraldic';

  @override
  String get lbGold => 'Gold';

  @override
  String get lbZeigt => 'Shows';

  @override
  String get lbVorfahren => 'Ancestors';

  @override
  String get lbNachkommen => 'Descendants';

  @override
  String get lbPaar => 'Couple';

  @override
  String get lbFamilie => 'Family';

  @override
  String get lbGenerationen => 'Generations';

  @override
  String get lbNachOben => 'Upwards';

  @override
  String get lbNachUnten => 'Downwards';

  @override
  String get lbKreis => 'Circle';

  @override
  String get lbDirekteLinie => 'Direct line';

  @override
  String get lbMitGeschwistern => 'With siblings';

  @override
  String get lbAlle => 'All';

  @override
  String get baumKreisAngeheiratet => 'With in-law families';

  @override
  String get baumKreisCousins => 'With cousins';

  @override
  String get baumKreisCousinsZweitenGrades => 'With second cousins';

  @override
  String get baumVergroessern => 'Zoom in';

  @override
  String get baumVerkleinern => 'Zoom out';

  @override
  String get baumGanzZeigen => 'Show all';

  @override
  String get lbPortraits => 'Portraits';

  @override
  String get lbSpeichern => 'Save as image';

  @override
  String get lbStammbaum => 'Family tree';

  @override
  String get entwTitel => 'Edit';

  @override
  String get entwBelichtung => 'Exposure';

  @override
  String get entwKontrast => 'Contrast';

  @override
  String get entwLichter => 'Highlights';

  @override
  String get entwSchatten => 'Shadows';

  @override
  String get entwTemperatur => 'Temperature';

  @override
  String get entwToenung => 'Tint';

  @override
  String get entwKlarheit => 'Clarity';

  @override
  String get entwSchaerfe => 'Sharpness';

  @override
  String get entwRauschen => 'Noise reduction';

  @override
  String get entwVignette => 'Vignette';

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
  String get entwAutoWeiss => 'Automatic white balance';

  @override
  String get entwVorher => 'Before';

  @override
  String get entwZuruecksetzen => 'Reset sliders';

  @override
  String get entwEntfernen => 'Remove edits';

  @override
  String get entwVorschauQuelle =>
      'RAW or HEIC: the device works from the preview (at most 2048 pixels). The computer edits at full size.';

  @override
  String get entwVomRechner =>
      'Tone curve, color mixer, look and crop from the computer apply and are kept. The crop only shows in the saved picture.';

  @override
  String entwRechne(int b, int h) {
    return 'Rendering at full size ($b × $h) …';
  }

  @override
  String get entwLaedtHoch => 'Uploading …';

  @override
  String get entwGespeichert => 'Saved.';

  @override
  String get entwVerwerfen => 'Discard changes?';

  @override
  String get entwEntfernenFrage => 'Remove the edits and show the original?';

  @override
  String get entwNichtGeladen => 'The image could not be loaded.';

  @override
  String get entwSpeichern => 'Save';

  @override
  String get eigenGeraete => 'Devices';

  @override
  String get eigenDiesesTelefon => '(this device)';

  @override
  String eigenZuletzt(String datum) {
    return 'last $datum';
  }

  @override
  String get eigenGeraetAbmelden => 'Sign out device';

  @override
  String eigenGeraetAbmeldenFrage(String name) {
    return 'Sign out “$name”?';
  }

  @override
  String get eigenPasswortAendern => 'Change password';

  @override
  String get eigenPasswortAlt => 'Current password';

  @override
  String get eigenPasswortNeu => 'New password';

  @override
  String get eigenPasswortNochmal => 'Repeat';

  @override
  String get eigenTotpCode => 'TOTP code';

  @override
  String get eigenAndereAbmelden => 'Sign out other devices';

  @override
  String get eigenAendern => 'Change';

  @override
  String get eigenPasswortUngleich => 'The new passwords do not match.';

  @override
  String get eigenPasswortGeaendert => 'Password changed.';

  @override
  String eigenZuVieleVersuche(int minuten) {
    String _temp0 = intl.Intl.pluralLogic(
      minuten,
      locale: localeName,
      other: 'Too many failed attempts. Please try again in $minuten minutes.',
      one: 'Too many failed attempts. Please try again in one minute.',
      zero: 'Too many failed attempts. Please try again a little later.',
    );
    return '$_temp0';
  }

  @override
  String get eigenFehlversucheAbgemeldet =>
      'Too many failed attempts: the server signed this device out for safety. Sign out under “Account” and connect again.';

  @override
  String get eigenTotpEingerichtet => 'TOTP set up';

  @override
  String get gesichterOhneNamen => 'Unnamed';

  @override
  String gesichterAnzahl(int n) {
    return '$n faces';
  }

  @override
  String gesichterVorschlagFrage(String name) {
    return '$name?';
  }

  @override
  String get gesichterWerIstDas => 'Who is this?';

  @override
  String get gesichtAutomatischBestaetigen =>
      'Assigned automatically – tap to confirm';

  @override
  String get gesichtAutomatischBestaetigt => 'Assignment confirmed.';

  @override
  String gesichterAehnliche(int n) {
    return '$n similar faces';
  }

  @override
  String gesichterDasIst(String name) {
    return 'This is $name';
  }

  @override
  String get gesichterHinweis =>
      'Tap a face to leave it out if it does not belong. The badge in the corner shows it in the whole photo.';

  @override
  String get gesichtImFoto => 'Show in photo';

  @override
  String get gesichtFotoFehlt => 'The photo cannot be loaded right now.';

  @override
  String get gesichterName => 'Name';

  @override
  String get gesichterNamePlatzhalter => 'New or existing person';

  @override
  String get gesichterNameFehlt => 'Please enter a name.';

  @override
  String get gesichterBenennen => 'Name';

  @override
  String get gesichterBeiseite => 'Set aside';

  @override
  String get gesichterLoesen => 'Remove name';

  @override
  String get gesichterKeinGesicht => 'No face selected.';

  @override
  String get gesichterAntippen => 'Tap to name or change';

  @override
  String get gesichterWeitereFinden => 'Find more photos';

  @override
  String gesichterVorschlaegeFuer(String name) {
    return 'Suggestions for $name';
  }

  @override
  String get gesichterVorschlagHinweis =>
      'Everything is selected. Deselect what is wrong – recognition learns from that too: a rejection raises the threshold for this person.';

  @override
  String get gesichterAlleWaehlen => 'Select all';

  @override
  String get gesichterKeineWaehlen => 'Select none';

  @override
  String gesichterZuordnenAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Assign $n faces',
      one: 'Assign one face',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String gesichterNichtsGefunden(String schwelle) {
    return 'No unnamed face is above this person’s threshold of $schwelle.';
  }

  @override
  String gesichterUebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos added.',
      one: 'One photo added.',
      zero: 'Nothing added – the feedback was saved anyway.',
    );
    return '$_temp0';
  }

  @override
  String get linkGaesteHochladen => 'Guests may add photos and videos';

  @override
  String get linkGaesteHinweis =>
      'Every file is checked in isolation and rewritten. It only goes into the album once you accept it.';

  @override
  String get linkGaesteDuerfen => 'Guests may add';

  @override
  String linkBeitraegeOffen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n contributions pending',
      one: '1 contribution pending',
    );
    return '$_temp0';
  }

  @override
  String get beitraegeTitel => 'Contributions from guests';

  @override
  String get beitraegeAlleAnnehmen => 'Accept all';

  @override
  String get beitraegeAbgeschottet =>
      'Every file was checked in a separate process without network access and rewritten – keeping capture time, location and camera, nothing else.';

  @override
  String get beitraegeMitNetz =>
      'Every file was checked in a separate process and rewritten. This system does not allow blocking network access.';

  @override
  String beitraegeVon(String name) {
    return 'from $name';
  }

  @override
  String get beitraegeInPruefung => 'being checked …';

  @override
  String get beitraegeAnnehmen => 'Accept';

  @override
  String get beitraegeAblehnen => 'Reject';

  @override
  String get beitraegeEntfernen => 'Remove';

  @override
  String beitraegeAngenommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n contributions accepted',
      one: 'Contribution accepted',
    );
    return '$_temp0';
  }

  @override
  String get diashow => 'Slideshow';

  @override
  String get diashowAbHier => 'Slideshow from here';

  @override
  String get diashowKeineFotos =>
      'There are no photos for a slideshow here – videos are left out.';

  @override
  String get diashowVorige => 'Previous';

  @override
  String get diashowNaechste => 'Next';

  @override
  String get diashowAnhalten => 'Pause';

  @override
  String get diashowWeiter => 'Continue';

  @override
  String get diashowBeenden => 'End slideshow';

  @override
  String get diashowAlsVideo => 'Save as video';

  @override
  String get diashowVideoTitel => 'Save slideshow as video';

  @override
  String diashowVideoUmfang(int n, int s) {
    return '$n photos, about $s seconds.';
  }

  @override
  String diashowVideoErste(int n, int m, int s) {
    return 'The first $n of $m photos, about $s seconds.';
  }

  @override
  String get diashowVideoTitelfeld => 'Title';

  @override
  String get diashowVideoUntertitel => 'Subtitle';

  @override
  String get diashowVideoErstellen => 'Create';

  @override
  String get diashowVideoWirdErstellt => 'Creating video …';

  @override
  String diashowVideoFehler(String grund) {
    return 'The video could not be written. $grund';
  }

  @override
  String get betrachterMehr => 'More';

  @override
  String get bibOrte => 'Places';

  @override
  String get orteLeer =>
      'No places yet. They appear once photos carry a location and the place data is set up.';

  @override
  String orteAnzahlOrte(int n) {
    return '$n places';
  }

  @override
  String orteAufnahmen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get personZusammenfuehren => 'Merge';

  @override
  String personZusammenfuehrenTitel(String name) {
    return 'Merge into “$name”';
  }

  @override
  String get personZusammenfuehrenText =>
      'The chosen person is merged into this one: their faces, photos and relationships move here, and their name disappears.';

  @override
  String personZusammenfuehrenFrage(String andere, String name) {
    return 'Merge “$andere” into “$name”? This cannot be undone.';
  }

  @override
  String get sucheFilter => 'Filters';

  @override
  String get sucheFilterPersonen => 'People';

  @override
  String get sucheFilterOrt => 'Place';

  @override
  String get sucheFilterAlleLaender => 'All countries';

  @override
  String get sucheFilterAlleStaedte => 'All cities';

  @override
  String get sucheFilterZeitraum => 'Period';

  @override
  String get sucheFilterVon => 'From';

  @override
  String get sucheFilterBis => 'To';

  @override
  String get sucheFilterArt => 'Type';

  @override
  String get sucheFilterAlles => 'All';

  @override
  String get sucheFilterFotos => 'Photos';

  @override
  String get sucheFilterVideos => 'Videos';

  @override
  String get sucheFilterKamera => 'Camera';

  @override
  String get sucheFilterAlleKameras => 'All cameras';

  @override
  String get sucheFilterFavoriten => 'Favorites only';

  @override
  String get sucheFilterZuruecksetzen => 'Reset';

  @override
  String get sucheFilterAnwenden => 'Apply';

  @override
  String sucheFilterZeile(String text) {
    return 'Filters: $text';
  }

  @override
  String get sucheTextOderFilter => 'Enter a search term or choose a filter.';

  @override
  String get linkTitel => 'Share as link';

  @override
  String get linkFeldTitel => 'Title';

  @override
  String get linkGueltig => 'Valid';

  @override
  String get linkTag1 => '1 day';

  @override
  String linkTage(int n) {
    return '$n days';
  }

  @override
  String get linkJahr1 => '1 year';

  @override
  String get linkUnbegrenzt => 'Unlimited';

  @override
  String get linkPasswort => 'Password (leave empty for none)';

  @override
  String get linkHerunterladen => 'Allow downloading originals';

  @override
  String get linkOhneMetadaten =>
      'Images are shown without location and camera details. Originals contain them.';

  @override
  String get linkErstellen => 'Create link';

  @override
  String get linkWerHatSieht => 'Anyone with this link can see the photos:';

  @override
  String get linkNurHeimnetz =>
      'This address only works in the home network. From outside, the link goes via the server’s public address.';

  @override
  String get linkKopieren => 'Copy';

  @override
  String get linkTeilen => 'Share';

  @override
  String get linkKopiert => 'Link copied';

  @override
  String get linkTitelFehlt => 'Please enter a title.';

  @override
  String get linkPasswortKurz => 'The password needs at least 4 characters.';

  @override
  String get linkOhneServer =>
      'Without a connection to the server there is no link.';

  @override
  String get linkGeteilte => 'Shared links';

  @override
  String get linkNochNichts => 'Nothing shared yet.';

  @override
  String get linkNichtLesbar => 'Link can no longer be read – create a new one';

  @override
  String linkHeikel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos possibly sensitive',
      one: '1 photo possibly sensitive',
    );
    return '$_temp0';
  }

  @override
  String get linkHeikelAnsehen => 'Review photos';

  @override
  String get heikelTitel => 'Look before sharing';

  @override
  String heikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n photos may be sensitive – for example without clothes or children in swimwear. Anyone with the link will see them.',
      one:
          '1 photo may be sensitive – for example without clothes or a child in swimwear. Anyone with the link will see it.',
    );
    return '$_temp0';
  }

  @override
  String get heikelHinweis =>
      'The check is only a hint and can be wrong. Only “Share anyway” is remembered – you will not be asked about these photos again.';

  @override
  String get heikelTrotzdem => 'Share anyway';

  @override
  String get heikelWeglassen => 'Leave out';

  @override
  String get linksNichtLesbarHinweis =>
      'Some links can no longer be read with the server’s current key (server.schluessel) – the file was lost or replaced. Put the old one back, otherwise delete these shares and create them again.';

  @override
  String linkAnzahl(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get linkAbgelaufen => 'expired';

  @override
  String linkBis(String datum) {
    return 'until $datum';
  }

  @override
  String get linkMitPasswort => 'with password';

  @override
  String linkAufrufe(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n views',
      one: '1 view',
    );
    return '$_temp0';
  }

  @override
  String get linkWasserzeichen => 'Add a watermark to the images';

  @override
  String get linkWasserzeichenText => 'Watermark text';

  @override
  String get linkWasserzeichenPosition => 'Position';

  @override
  String linkWasserzeichenGroesse(int prozent) {
    return 'Size: $prozent % of the image width';
  }

  @override
  String linkWasserzeichenDeckkraft(int prozent) {
    return 'Opacity: $prozent %';
  }

  @override
  String linkWasserzeichenRand(int prozent) {
    return 'Margin: $prozent % of the image width';
  }

  @override
  String get linkWasserzeichenHinweis =>
      'The watermark is part of the previews and views guests see. Videos stay without one.';

  @override
  String get linkWasserzeichenOriginal =>
      'Allowed originals are passed on unchanged – without a watermark.';

  @override
  String get linkWasserzeichenTextFehlt =>
      'Please enter a text for the watermark.';

  @override
  String get linkWasserzeichenServerZuAlt =>
      'The server does not know watermarks yet. The link was not created – please update the server first.';

  @override
  String get linkWasserzeichenNichtWiderrufen =>
      'The server does not know watermarks yet and created the link without one. Please delete it under “Shared links” and update the server.';

  @override
  String get linkMitWasserzeichen => 'with watermark';

  @override
  String get linkWasserzeichenUnlesbar =>
      'watermark can no longer be read – images withheld, create a new link';

  @override
  String get lageObenLinks => 'Top left';

  @override
  String get lageOben => 'Top centre';

  @override
  String get lageObenRechts => 'Top right';

  @override
  String get lageLinks => 'Centre left';

  @override
  String get lageMitte => 'Centre';

  @override
  String get lageRechts => 'Centre right';

  @override
  String get lageUntenLinks => 'Bottom left';

  @override
  String get lageUnten => 'Bottom centre';

  @override
  String get lageUntenRechts => 'Bottom right';

  @override
  String get linkLoeschen => 'Delete';

  @override
  String linkLoeschenFrage(String titel) {
    return 'Delete the link “$titel”? Anyone who has it will see nothing afterwards.';
  }

  @override
  String get auswahlLink => 'Link';

  @override
  String get albumAlsLink => 'Share as link';

  @override
  String get albumLoeschen => 'Delete album';

  @override
  String albumLoeschenFrage(String name) {
    return 'Delete “$name”? The photos stay in the library; only the album goes away.';
  }

  @override
  String albumLoeschenFrageGeteilt(String name) {
    return 'Delete “$name”? The photos stay in the library; only the album goes away – also for the accounts it is shared with.';
  }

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
  String get albenOrdnerLeer =>
      'Empty – long-press an album and choose “Move to folder”.';

  @override
  String albenOrdnerMenue(String name) {
    return 'Folder “$name”';
  }

  @override
  String get albumInOrdner => 'Move to folder';

  @override
  String get albumOhneOrdner => 'No folder';

  @override
  String albumVerschoben(String album) {
    return 'Moved “$album”';
  }

  @override
  String get albumNachVorn => 'Move forward';

  @override
  String get albumNachHinten => 'Move back';

  @override
  String get albumBeschreibung => 'Description';

  @override
  String get albumBeschreibungBearbeiten => 'Edit description';

  @override
  String get albumBeschreibungGeaendert => 'Description changed';

  @override
  String get albumSortierung => 'Sort order';

  @override
  String get albumEigeneReihenfolge => 'Custom order';

  @override
  String get albumReihenfolgeEigeneHinweis =>
      'Use “Arrange” to drag the photos into place.';

  @override
  String get albumAnordnen => 'Arrange';

  @override
  String get albumAnordnenFertig => 'Done';

  @override
  String get albumAnordnenHinweis =>
      'Long-press a photo or drag it by the handle. The order applies to this album on all devices and in the browser.';

  @override
  String get albumAnordnenGriff => 'Drag to move';

  @override
  String get albumReihenfolgeGeaendert => 'Order changed';

  @override
  String get spurTitel => 'Recorded track';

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
  String get gelaendeOeffnen => 'Show terrain';

  @override
  String get gelaendeVideoErstellen => 'Create video';

  @override
  String get erstelltesVideoNichtAbspielbar =>
      'The video can\'t be played here. You can still share it.';

  @override
  String get gelaendeNurUeberServer =>
      'On this device, maps only come through your server. It doesn\'t provide elevation data, aerial imagery or some map types – of those, only what\'s already stored on the device is shown.';

  @override
  String get bibRueckblick => 'Memories';

  @override
  String get bibKalender => 'Calendar';

  @override
  String get bibZuletzt => 'Recent';

  @override
  String get zuletztAngesehen => 'Viewed';

  @override
  String get zuletztBearbeitet => 'Edited';

  @override
  String get zuletztGeteilt => 'Shared';

  @override
  String get zuletztLeerAngesehen =>
      'Nothing viewed yet. A photo counts once it has been in the viewer for two seconds.';

  @override
  String get zuletztLeerBearbeitet => 'Nothing edited yet.';

  @override
  String get zuletztLeerGeteilt => 'Nothing shared yet.';

  @override
  String get zuletztAus => 'History is turned off.';

  @override
  String get zuletztVerlaufFuehren => 'Keep history';

  @override
  String get zuletztVerlaufHinweis =>
      'Only this phone remembers what you view and share. Locked photos and the guest view are never included.';

  @override
  String get zuletztVerlaufLeeren => 'Clear history';

  @override
  String get zuletztVerlaufLeerenFrage => 'Clear history?';

  @override
  String get zuletztVerlaufLeerenText =>
      '“Viewed” and “Shared” are cleared on this phone. The photos, links and album shares stay.';

  @override
  String get bibRituale => 'Rituals';

  @override
  String get ritualeLeer =>
      'No ritual yet. A ritual reminds you to take a photo at the time you choose – the view from the window every Sunday, the children against the same wall on their birthday – and collects the photos in an album.';

  @override
  String get ritualNeu => 'New ritual';

  @override
  String get ritualBearbeiten => 'Edit ritual';

  @override
  String get ritualBeenden => 'End ritual';

  @override
  String ritualBeendenFrage(String name) {
    return 'End the ritual of “$name”? The album and its photos stay.';
  }

  @override
  String get ritualBeendet => 'Ritual ended';

  @override
  String get ritualGespeichert => 'Ritual saved';

  @override
  String get ritualAlbumOeffnen => 'Open album';

  @override
  String get ritualFotoAufnehmen => 'Take photo';

  @override
  String get ritualAlbum => 'Album';

  @override
  String get ritualNeuesAlbum => 'New album';

  @override
  String get ritualName => 'Name';

  @override
  String get ritualNameBeispiel => 'e.g. View from the window';

  @override
  String get ritualNameFehlt => 'Give the ritual a name.';

  @override
  String get ritualRhythmus => 'How often';

  @override
  String get ritualWoechentlich => 'Weekly';

  @override
  String get ritualMonatlich => 'Monthly';

  @override
  String get ritualJaehrlich => 'Yearly';

  @override
  String get ritualTageFehlen => 'Choose at least one weekday.';

  @override
  String get ritualTag => 'Day';

  @override
  String get ritualTagHinweis =>
      'In months without this day, the ritual reminds you on the last day of the month.';

  @override
  String get ritualMonat => 'Month';

  @override
  String get ritualUhrzeit => 'Time';

  @override
  String get ritualErklaerung =>
      'At the chosen time a notification without a photo appears. If the album already has a photo from that day, it is skipped. Photos from the ritual camera reach the album through the backup.';

  @override
  String ritualTaeglich(String uhrzeit) {
    return 'Every day at $uhrzeit';
  }

  @override
  String ritualBeschreibungWoche(String tage, String uhrzeit) {
    return '$tage at $uhrzeit';
  }

  @override
  String ritualBeschreibungMonat(int tag, String uhrzeit) {
    return 'Every month on day $tag at $uhrzeit';
  }

  @override
  String ritualBeschreibungJahr(String datum, String uhrzeit) {
    return 'Every year on $datum at $uhrzeit';
  }

  @override
  String ritualSerie(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n in a row',
      one: '1 in a row',
      zero: 'No streak yet',
    );
    return '$_temp0';
  }

  @override
  String get ritualHeuteErledigt => 'Done for today';

  @override
  String ritualNaechstes(String datum, String uhrzeit) {
    return 'Next: $datum, $uhrzeit';
  }

  @override
  String get ritualMitteilungText => 'Time for today’s photo.';

  @override
  String get ritualMitteilungTitel => 'Photo ritual';

  @override
  String get ritualMitteilungenAus =>
      'Notifications are off – the rituals won’t remind you.';

  @override
  String get ritualMitteilungenErlauben => 'Allow';

  @override
  String get ritualSicherungAus =>
      'Backup is off. Photos from the ritual camera reach the album once it runs.';

  @override
  String get ritualSicherungAlben =>
      'Backup is limited to some albums on this phone. If the camera album isn’t among them, photos from the ritual camera won’t reach the album.';

  @override
  String get ritualKameraAusloesen => 'Take photo';

  @override
  String get ritualKameraWechseln => 'Switch camera';

  @override
  String get ritualKameraVorlage => 'Show last photo';

  @override
  String get ritualKeineKamera => 'This device has no camera.';

  @override
  String get ritualKeinKamerazugriff =>
      'The app isn’t allowed to use the camera. You can change this in the phone’s settings.';

  @override
  String get ritualFotoNichtGespeichert =>
      'The photo couldn’t be saved to the photo library.';

  @override
  String ritualFotoGespeichert(String album) {
    return 'Saved – after the backup it will be in “$album”.';
  }

  @override
  String get ritualFotoOhneSicherung =>
      'Saved. It goes into the album once the backup runs.';

  @override
  String get rbFamilientage => 'Family days';

  @override
  String rbHeute(String satz) {
    return 'Today: $satz';
  }

  @override
  String rbMorgen(String satz) {
    return 'Tomorrow: $satz';
  }

  @override
  String rbInTagen(int n, String satz) {
    return 'In $n days: $satz';
  }

  @override
  String rbGeburtstag(String name, int jahre) {
    return '$name turns $jahre';
  }

  @override
  String rbGeburtstagVerstorben(String name, int jahre) {
    return '$name would have turned $jahre';
  }

  @override
  String rbTodestag(String name, int jahre) {
    String _temp0 = intl.Intl.pluralLogic(
      jahre,
      locale: localeName,
      other: '$name died $jahre years ago',
      one: '$name died a year ago',
    );
    return '$_temp0';
  }

  @override
  String rbHochzeitstag(String name, int jahre) {
    return '$jahre years since $name married';
  }

  @override
  String rbJahr(Object jahr) {
    return 'Your year $jahr';
  }

  @override
  String get rbJahrUntertitel =>
      'In numbers and pictures – with people, trips and the best photos';

  @override
  String get rbGemerkt => 'Kept';

  @override
  String get rbVergessen => 'Stop keeping';

  @override
  String get rbMerken => 'Keep';

  @override
  String get rbSilvester => 'New Year\'s Eve';

  @override
  String get rbOstern => 'Easter';

  @override
  String get rbPfingsten => 'Pentecost';

  @override
  String get rbWeihnachten => 'Christmas';

  @override
  String rbFeiertag(String fest) {
    return '$fest over the years';
  }

  @override
  String rbFeiertagKopf(String fest, String von, String bis) {
    return '$fest $von–$bis';
  }

  @override
  String get rbLetzteTage => 'The last two weeks';

  @override
  String get rbKeine =>
      'None of the last fourteen days has photos from earlier years.';

  @override
  String rbTagVorJahren(String datum, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years ago',
      one: 'one year ago',
    );
    return '$datum · $_temp0';
  }

  @override
  String get rbSchoensteReisen => 'The best trips';

  @override
  String rbReise(Object jahr, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n favourites',
      one: '1 favourite',
    );
    return '$jahr · $_temp0';
  }

  @override
  String get jrVorjahr => 'Previous year';

  @override
  String get jrFolgejahr => 'Next year';

  @override
  String jrLeer(Object jahr) {
    return 'There are no items from $jahr.';
  }

  @override
  String get jrFotos => 'Photos';

  @override
  String get jrVideos => 'Videos';

  @override
  String get jrTage => 'Days with photos';

  @override
  String get jrLaender => 'Countries';

  @override
  String get jrOrte => 'Places';

  @override
  String get jrStaerksterMonat => 'busiest month';

  @override
  String get jrAuswahl => 'The best photos';

  @override
  String get jrPersonen => 'Seen most often';

  @override
  String get jrReisen => 'Trips';

  @override
  String jrFotosAnzahl(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString photos',
      one: '1 photo',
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
      other: '$nString videos',
      one: '1 video',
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
      other: '$nString days',
      one: '1 day',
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
      other: '$nString countries',
      one: '1 country',
    );
    return '$_temp0';
  }

  @override
  String get jahresendeHinweis =>
      'Highlights, your best photos and your year in film';

  @override
  String get jahresendeOeffnen => 'Open year in review';

  @override
  String get jahresendeAusblenden => 'Hide card';

  @override
  String jahresendeAusgeblendet(String bibliothek, String rueckblick) {
    return 'You can still find your year in review under $bibliothek › $rueckblick.';
  }

  @override
  String get jrHoehepunkte => 'Highlights';

  @override
  String get jrStaerksterTag => 'Busiest day';

  @override
  String get jrZumErstenMal => 'First time in';

  @override
  String jrNeueOrte(String orte) {
    return 'New places: $orte';
  }

  @override
  String jrVergleich(Object jahr) {
    return 'Compared with $jahr';
  }

  @override
  String get jrHaeufigsteImBild => 'Most often in the picture';

  @override
  String get jrLaengsteReise => 'Longest trip';

  @override
  String get jrFilmErstellen => 'Create year in film';

  @override
  String jrFilmTitel(Object jahr) {
    return 'Year in film $jahr';
  }

  @override
  String get jrFilmUntertitel => 'A year in pictures';

  @override
  String jrFilmUmfang(int n, String dauer) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos',
      one: '1 photo',
    );
    return 'One chapter per month with the best photos, ending with the year in numbers – $_temp0, length $dauer min.';
  }

  @override
  String get jrCollage => '“12 months” collage';

  @override
  String jrCollageGespeichert(String datum) {
    return 'Collage saved – you\'ll find it in the timeline on $datum.';
  }

  @override
  String get kalLeer => 'No photos or videos yet.';

  @override
  String get sucheAlsAlbum => 'Save as smart album';

  @override
  String sucheAlsAlbumGemerkt(String name) {
    return '“$name” is now under Albums.';
  }

  @override
  String get albenIntelligent => 'Smart albums';

  @override
  String get albenIntelligentHinweis =>
      'The album always shows what the search finds right now – including photos added later.';

  @override
  String get albenName => 'Name';

  @override
  String get albenMerken => 'Save';

  @override
  String get albenLoeschen => 'Delete album';

  @override
  String albenIntelligentLoeschen(String name) {
    return 'Delete “$name”? The photos stay; only the saved search goes.';
  }

  @override
  String get betrachterGesichterZeigen => 'Show faces';

  @override
  String get betrachterGesichterAus => 'Hide faces';

  @override
  String get betrachterGesichtAufziehen => 'Draw a face';

  @override
  String get betrachterAufziehenHinweis => 'Drag a frame around the face.';

  @override
  String get betrachterRahmenZuKlein =>
      'The frame is too small – please drag around the whole face.';

  @override
  String get betrachterGesichtFehler =>
      'The face could not be added – is the server reachable?';

  @override
  String get betrachterNichtMehrDurchsuchen => 'Stop scanning for faces';

  @override
  String get betrachterWiederDurchsuchen => 'Scan for faces again';

  @override
  String get betrachterNichtMehrDurchsuchtHinweis =>
      'This photo will be skipped when scanning again. Faces already found remain.';

  @override
  String get betrachterWiederDurchsuchtHinweis =>
      'This photo will be scanned again.';

  @override
  String get gesichterRahmenLoeschen => 'Delete frame';

  @override
  String get gesichterRahmenLoeschenFrage =>
      'Delete this frame? The detection disappears everywhere.';

  @override
  String get gesichterAlleIgnorieren => 'Ignore all unnamed faces';

  @override
  String gesichterAlleIgnorierenHinweis(int anzahl) {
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
  String gesichterAlleIgnoriertMeldung(int anzahl) {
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
  String get gesichterAlleLoeschen => 'Delete all unnamed detections';

  @override
  String get gesichterAlleLoeschenHinweis =>
      'Frees space, but comes back on the next scan';

  @override
  String get gesichterAlleLoeschenTitel => 'Really delete the detections?';

  @override
  String get gesichterAlleLoeschenText =>
      'All unnamed detections and their crops are deleted – including the ones already ignored. Named people are left untouched.\n\nThis is not permanent: the next face scan finds the same spots again. To be rid of them for good, use “Ignore all unnamed faces” instead – that survives another scan.';

  @override
  String get gesichterLoeschen => 'Delete';

  @override
  String gesichterGeloeschtMeldung(int anzahl) {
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
  String get gesichterIgnoriert => 'Ignored';

  @override
  String gesichterIgnoriertErste(int n, int gesamt) {
    return 'The first $n of $gesamt ignored faces';
  }

  @override
  String get gesichterKeineIgnorierten => 'No ignored faces.';

  @override
  String gesichterZurueckholen(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Restore $anzahl',
      zero: 'Restore',
    );
    return '$_temp0';
  }

  @override
  String gesichterZurueckgeholt(int anzahl) {
    return '$anzahl restored';
  }

  @override
  String betrachterUnbenannteIgnorieren(int anzahl) {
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
  String betrachterUnbenannteLoeschen(int anzahl) {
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
  String betrachterUnbenannteLoeschenFrage(int anzahl) {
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
  String get ansichtReihenfolge => 'Order';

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
  String get ansichtNurMonate => 'Group by month only';

  @override
  String get ansichtNachTagen => 'Group by day';

  @override
  String get ansichtReihen => 'Justified rows – every photo in its own format';

  @override
  String get ansichtQuadrate => 'Square grid';

  @override
  String get ansichtKleiner => 'Smaller tiles – more months at once';

  @override
  String get ansichtGroesser => 'Larger tiles';

  @override
  String get ansichtRaster => 'Grid';

  @override
  String get ansichtListe => 'List';

  @override
  String get ansichtGliederung => 'Grouping';

  @override
  String get gruppeMonat => 'By month';

  @override
  String get gruppeTag => 'By day';

  @override
  String get gruppeKamera => 'By camera';

  @override
  String get gruppeKeine => 'Ungrouped';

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
  String get listeSpalteArt => 'Type';

  @override
  String get listeSpalteOrt => 'Place';

  @override
  String get listeOhneKamera => 'No camera information';

  @override
  String get listeGeschaetzt => 'estimated';

  @override
  String get listeFoto => 'Photo';

  @override
  String get listeVideo => 'Video';

  @override
  String get ansichtJahre => 'Years';

  @override
  String get auswahlVergleichen => 'Compare';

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
  String eigenCodesUebrig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n codes left',
      one: 'One code left',
      zero: 'No codes left',
    );
    return '$_temp0';
  }

  @override
  String get eigenCodesNeu => 'Generate new codes';

  @override
  String get eigenCodesHinweis =>
      'Confirm with a code from your authenticator app. Your previous recovery codes stop working.';

  @override
  String get eigenCodesHinweisPasswort =>
      'Confirm with your password and a code from your authenticator app. Your previous recovery codes stop working.';

  @override
  String get eigenCodesFertig =>
      'Each code works once when the authenticator app is missing. Keep them safe, for example in a password manager – the previous ones no longer work.';

  @override
  String get eigenCodesKopiert => 'Copied';

  @override
  String get bibAufnahmedaten => 'Capture dates';

  @override
  String get datenPruefen => 'Check again';

  @override
  String get datenPrueft => 'Checking …';

  @override
  String get datenKeine => 'All capture dates match their file names.';

  @override
  String datenHinweis(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'For $n items the file name gives a different date. Applying changes only the date in the library; the files stay as they are.',
      one:
          'For one item the file name gives a different date. Applying changes only the date in the library; the file stays as it is.',
    );
    return '$_temp0';
  }

  @override
  String datenUebernehmen(int n) {
    return 'Apply $n';
  }

  @override
  String datenFrage(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Apply the date to $n items?',
      one: 'Apply the date to this item?',
    );
    return '$_temp0';
  }

  @override
  String get datenLautName => 'from the file name';

  @override
  String get datenLautDatei => 'from the file and its name';

  @override
  String get datenNurTag => 'day only, stays estimated';

  @override
  String get datenGeschaetzt => 'estimated';

  @override
  String get datenOhneServer =>
      'The check runs on the server and needs a connection.';

  @override
  String get anmeldenPasskey => 'Sign in with a passkey';

  @override
  String get anmeldenPasskeyUnbekannt =>
      'This server does not support passkeys yet.';

  @override
  String get anmeldenPasskeySeite =>
      'Signed in. Back to the app – you can close this window.';

  @override
  String get anmeldenPasskeyAbgebrochen =>
      'Signing in with a passkey was not completed.';

  @override
  String get eigenPasskeys => 'Passkeys';

  @override
  String get eigenPasskeysText =>
      'A passkey signs you in without a password – with your face, fingerprint or device code. It only works for this server\'s address, and no TOTP code follows it.';

  @override
  String get eigenPasskeyHinzufuegen => 'Add passkey';

  @override
  String get eigenPasskeyImBrowser =>
      'The passkey is being added in the browser.';

  @override
  String get eigenPasskeyAngelegt => 'The passkey has been added.';

  @override
  String get eigenPasskeyNieBenutzt => 'never used';

  @override
  String get eigenPasskeyEntfernen => 'Remove';

  @override
  String eigenPasskeyEntfernenFrage(String name) {
    return 'Remove the passkey “$name”? It stays on the device but can no longer sign in.';
  }

  @override
  String get datierungTitel => 'Date old photos';

  @override
  String get datierungEinleitung =>
      'These photos have no real capture date – guessed on import or set by a scanner – and look old. Image search estimates the decade from them. If the range is too wide, the model doesn\'t know, and there is nothing to apply. The middle of the year is applied; the date stays marked as estimated.';

  @override
  String get datierungOhneModell =>
      'The estimate needs the image search model (CLIP) on the server.';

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
  String get datierungUebernehmen => 'Apply';

  @override
  String get datierungIstUebernommen => 'Applied';

  @override
  String datierungAlle(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: 'Apply $anzahl estimates',
      one: 'Apply 1 estimate',
    );
    return '$_temp0';
  }

  @override
  String angabenNameNennt(String d) {
    return 'The file name gives $d';
  }

  @override
  String angabenDateiNennt(String d) {
    return 'File and file name give $d';
  }

  @override
  String get angabenUebernehmen => 'Apply';

  @override
  String get jetztAus => 'Automatic backup is turned off.';

  @override
  String get jetztEinrichten => 'Set up';

  @override
  String get jetztWartetWlan => 'No Wi-Fi – “Wi-Fi only” is set.';

  @override
  String get jetztMobil => 'Use mobile data';

  @override
  String jetztTeils(int n, int f) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items backed up',
      one: '1 item backed up',
    );
    return '$_temp0, $f not';
  }

  @override
  String get jetztDetails => 'Details';

  @override
  String jetztGesichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items backed up',
      one: '1 item backed up',
    );
    return '$_temp0';
  }

  @override
  String get jetztAllesSicher => 'Everything is backed up.';

  @override
  String get einstSicherung => 'Upload automatically';

  @override
  String get einstSicherungText =>
      'New photos and videos on this device go to the server by themselves. Applies to this device only.';

  @override
  String loeschenAuchTelefon(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Also delete $n of them from this device\'s photo library',
      one: 'Also delete from this device\'s photo library',
    );
    return '$_temp0';
  }

  @override
  String get loeschenAuchTelefonHinweis =>
      'The device will ask once more. In the gallery they stay in the trash for 30 days.';

  @override
  String get loeschenAuchTelefonHinweisIos =>
      'The device will ask once more. With iCloud Photos they are also removed from iCloud and your other devices, such as Photos on the Mac. In Photos they stay under “Recently Deleted” for 30 days.';

  @override
  String loeschenAuchTelefonHinweisAndroid10(int n) {
    return 'Android 10 asks for each item separately, so at most $n go at once. There is no trash there.';
  }

  @override
  String get loeschenAuchTelefonHinweisAndroidAlt =>
      'This Android version does not ask again and has no trash: they are then gone from the device for good.';

  @override
  String vomTelefonGeloescht(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items also deleted from the device',
      one: '1 item also deleted from the device',
      zero: 'Nothing deleted from the device',
    );
    return '$_temp0';
  }

  @override
  String get vomGeraetFehler =>
      'Nothing could be deleted from the device: the system refused. The items are still there.';

  @override
  String vomGeraetRest(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n more stay on the device for now – Android 10 asks for each one separately.',
      one:
          '1 more stays on the device for now – Android 10 asks for each one separately.',
    );
    return '$_temp0';
  }

  @override
  String get sicherungVomTelefon => 'Also delete from the device when deleting';

  @override
  String get sicherungVomTelefonHinweis =>
      'For photos this device backed up. Sets the default of the checkbox when deleting.';

  @override
  String get sicherungPapierkorbTelefon =>
      'Remove deleted items from the device';

  @override
  String get sicherungPapierkorbTelefonHinweis =>
      'Delete what is in the Photo Vault trash – even if deleted on another device – from this device\'s photo library.';

  @override
  String get sicherungPapierkorbTelefonNichts =>
      'Nothing to remove: no photo from the trash is still on the device.';

  @override
  String get sicherungPapierkorbTelefonText =>
      'These items are in the Photo Vault trash.';

  @override
  String get lokalVomTelefonLoeschen => 'Delete from the device';

  @override
  String get lokalLoeschenFrage =>
      'This item is not backed up yet and exists only on this device. This Android version does not ask again: it will be gone for good.';

  @override
  String get teilenOriginal => 'Original';

  @override
  String get teilenOriginalHinweis =>
      'The file as it was taken – RAW and video too.';

  @override
  String get teilenPrivatzone => 'From a private zone: without location.';

  @override
  String get teilenPrivatzoneVideo =>
      'This video is in a private zone. Its location cannot be removed, so it is not shared.';

  @override
  String teilenPrivatzoneAusgelassen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n videos from a private zone left out – their location cannot be removed.',
      one:
          '1 video from a private zone left out – its location cannot be removed.',
    );
    return '$_temp0';
  }

  @override
  String get jpegVolleGroesse => 'JPEG – full size';

  @override
  String jpegKante(int kante) {
    return 'JPEG – $kante px';
  }

  @override
  String get teilenJpegHinweis =>
      'With the edits. Date and camera come along, the location does not.';

  @override
  String get teilenOhneVideos => 'Videos are left out.';

  @override
  String get teilenWandelt => 'Fetching the photos as JPEG …';

  @override
  String get teilenJpegAusOriginal =>
      'For developed photos the server renders this from the original – for large photos this can take a while.';

  @override
  String get teilenJpegGespeichert =>
      'Developed photos come from this server in their saved development, at most 4096 px.';

  @override
  String teilenEntwickelt(int prozent) {
    return 'Developing the photo from the original … $prozent %';
  }

  @override
  String teilenEntwickeltVon(int nummer, int anzahl, int prozent) {
    return 'Developing photo $nummer of $anzahl from the original … $prozent %';
  }

  @override
  String teilenNurGespeichert(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n photos came in their saved development (at most 4096 px): the development could not be rendered from the original, for example because the original, a mask or the colour table is missing.',
      one:
          '1 photo came in its saved development (at most 4096 px): the development could not be rendered from the original, for example because the original, a mask or the colour table is missing.',
    );
    return '$_temp0';
  }

  @override
  String teilenNurGespeichertWeil(String grund) {
    return 'The photo came in its saved development (at most 4096 px). $grund';
  }

  @override
  String get teilenGrundMaske => 'A mask is missing.';

  @override
  String get teilenGrundFarbtabelle => 'The colour table is missing.';

  @override
  String get teilenGrundOriginal => 'The original is missing.';

  @override
  String get teilenGrundNichtLesbar => 'The server cannot read the original.';

  @override
  String get teilenGrundZuGross => 'The original is too large.';

  @override
  String get teilenGrundZeit => 'Rendering took too long.';

  @override
  String get teilenGrundFremd =>
      'The development does not come from the sliders, for example from darktable.';

  @override
  String get abgabeTitel => 'For another app';

  @override
  String abgabeFuer(String app) {
    return 'For $app';
  }

  @override
  String get abgabeOhneOrt => 'Without location';

  @override
  String get abgabeOhneOrtHinweis =>
      'Photos as JPEG with your edits, videos as MP4. Photos keep their date and camera, never the location.';

  @override
  String get abgabeOriginalHinweis =>
      'As recorded, with location. Photos from a private zone without location, videos from there not at all.';

  @override
  String get abgabeNurOhneOrt =>
      'This app only takes certain formats: photos come as JPEG, videos as MP4, both without location.';

  @override
  String abgabeUebergeben(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Hand over $n',
      one: 'Hand over 1',
    );
    return '$_temp0';
  }

  @override
  String abgabeLaedt(int nr, int von) {
    return 'Loading $nr of $von …';
  }

  @override
  String get abgabeWandelt => 'The server is converting the video …';

  @override
  String abgabeTeils(int geladen, int von) {
    return '$geladen of $von are ready, the others did not come from the server. Hand over just these?';
  }

  @override
  String abgabeHeikelText(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n photos may be sensitive – for example without clothes or children in swimwear. Whoever receives the files can pass them on.',
      one:
          '1 photo may be sensitive – for example without clothes or a child in swimwear. Whoever receives the file can pass it on.',
    );
    return '$_temp0';
  }

  @override
  String get abgabeNichtAngemeldet =>
      'Photo Vault is not connected to a server on this device. Open the app and sign in, then the photos from your archive are available here.';

  @override
  String get abgabeOhneNetz =>
      'The server cannot be reached. The photos from your archive come from there: connect to the internet or your home network and try again.';

  @override
  String get abgabeErneut => 'Try again';

  @override
  String get abgabeNichtsPassend => 'This app takes neither photos nor videos.';

  @override
  String get albumOfflineSpeichern => 'Keep offline on this device';

  @override
  String get albumOfflineAufheben => 'Stop keeping offline';

  @override
  String albumOfflineFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items are available offline.',
      one: '1 item is available offline.',
    );
    return '$_temp0';
  }

  @override
  String get albumOfflineMobilTitel => 'Not on Wi-Fi';

  @override
  String albumOfflineMobilText(String groesse) {
    return 'About $groesse of this album is still missing on this device. Download it now over mobile data, or wait until the device is on Wi-Fi?';
  }

  @override
  String get albumOfflineMobilJetzt => 'Download now';

  @override
  String get albumOfflineMobilSpaeter => 'Download on Wi-Fi';

  @override
  String get albumOfflineImWlan =>
      'The album will be downloaded once the device is on Wi-Fi.';

  @override
  String get albumOfflineEntfernt =>
      'The album is no longer kept permanently on this device.';

  @override
  String get albumOfflineFehler =>
      'Not fully downloaded yet. The device will continue when the server is reachable.';

  @override
  String get eigenOidcTitel => 'Sign-in through the provider';

  @override
  String eigenOidcVerknuepft(String anbieter) {
    return 'Linked with $anbieter';
  }

  @override
  String get eigenOidcNicht =>
      'Not linked – signing in then works with the password only.';

  @override
  String get eigenOidcVerknuepfen => 'Link';

  @override
  String get eigenOidcLaeuft =>
      'Sign in with the provider – Photo Vault is waiting …';

  @override
  String get eigenOidcFertig =>
      'Linked. From now on you can also sign in through the provider.';

  @override
  String get eigenOidcAbgelehnt => 'Not linked – cancelled or declined.';

  @override
  String get eigenOidcZeitUm =>
      'Not linked – no answer came back from the provider.';

  @override
  String get eigenOidcVergeben =>
      'This provider account already belongs to another account.';

  @override
  String get eigenOidcSeite => 'Done – back to Photo Vault.';

  @override
  String get variantenBilden => 'Stack as variants';

  @override
  String get variantenHauptWaehlen => 'Choose main version';

  @override
  String get variantenHauptText =>
      'The main version stays visible in overviews. All versions are kept in full.';

  @override
  String get variantenSchonGestapelt =>
      'At least one photo already belongs to a stack. Dissolve it first.';

  @override
  String variantenGebildet(int anzahl) {
    return '$anzahl versions stacked as variants';
  }

  @override
  String get variantenRueckgaengig => 'Undo';

  @override
  String get variantenEinzeln => 'Show variants separately';

  @override
  String variantenEinzelnFrage(int anzahl) {
    return 'Show the $anzahl versions separately again? No file is deleted.';
  }

  @override
  String albumOfflineBelegt(String groesse) {
    return 'Offline on this device · $groesse · new photos follow only over Wi-Fi';
  }

  @override
  String get syncUebersicht => 'Changes and conflicts';

  @override
  String get kammerTitel => 'Staging';

  @override
  String kammerAusgewaehlt(int anzahl) {
    return '$anzahl selected';
  }

  @override
  String get kammerFreigeben => 'Approve';

  @override
  String get kammerVerwerfen => 'Discard';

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
  String get kammerNichtErreichbar => 'Server not reachable';

  @override
  String kammerFehler(String fehler) {
    return 'Staging: $fehler';
  }

  @override
  String get kammerServerAlt =>
      'The server does not know staging yet. Update it to the new version.';

  @override
  String get kammerAbschliessen => 'Finish review';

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
  String get kammerKeineVorschau => 'No preview';

  @override
  String get kammerAblehnen => 'Reject';

  @override
  String get kammerLeer => 'Staging is empty.';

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
  String syncZuEntscheiden(int anzahl) {
    String _temp0 = intl.Intl.pluralLogic(
      anzahl,
      locale: localeName,
      other: '$anzahl changes are waiting for your decision',
      one: 'One change is waiting for your decision',
    );
    return '$_temp0';
  }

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
  String get startfehlerTitel => 'The library could not be opened';

  @override
  String get startfehlerText =>
      'The app encountered an error during startup. The technical details can help diagnose it.';

  @override
  String get startfehlerNeuerTitel => 'This library is newer than this version';

  @override
  String get startfehlerNeuerText =>
      'A newer version of the app last upgraded the copy of the library. This version will not open it, so nothing is downgraded. Please update the app.';

  @override
  String get startfehlerErneut => 'Try again';

  @override
  String get fotosWaehlen => 'Choose photos';

  @override
  String fotosHinzufuegen(int n) {
    return 'Add ($n)';
  }

  @override
  String get fotosKeinZugriff =>
      'Without access to your photos nothing can be chosen.';

  @override
  String get fotosEinstellungen => 'Settings';

  @override
  String get sicherungSofort => 'Instantly in the background';

  @override
  String get sicherungSofortNochNie =>
      'On. iOS decides when new photos go to the server without the app open; it has not started the backup yet.';

  @override
  String get sicherungSofortBeimLaden =>
      'Off while “In the background only while charging” is on.';

  @override
  String get sicherungSofortZugriff => 'Needs access to all photos.';

  @override
  String get sicherungSofortSystem => 'Needs iOS 26.5 or later.';

  @override
  String get sicherungSofortServer =>
      'The server does not accept photos this way yet; it needs an update.';

  @override
  String get sicherungSofortFehler => 'The system refused to turn this on.';

  @override
  String get sicherungSofortAndroid =>
      'New photos go to the server within seconds when network and battery allow it.';

  @override
  String sicherungSofortZuletzt(String zeit, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n files',
      one: 'One file',
      zero: 'No file',
    );
    return 'Last started by iOS: $zeit. $_temp0 backed up in the background.';
  }

  @override
  String get sicherungSofortAndroidGedrosselt =>
      'New photos go to the server when network and battery allow it. If you rarely open the app, Android may hold this back for about 30 minutes.';

  @override
  String get sicherungSofortAkku => 'Don\'t hold back';

  @override
  String get entwMaskenHinweis =>
      'Only the computer can render masks: They are missing from the image here.';

  @override
  String get entwMaskenFrage =>
      'The masks of this photo will then be missing from the saved image, on all devices. Save anyway?';

  @override
  String get sucheFilterHerkunft => 'Source';

  @override
  String get sucheFilterHerkunftKamera => 'From a camera';

  @override
  String get sucheFilterHerkunftEmpfangen => 'Received';

  @override
  String get sucheFilterOhneAlbum => 'Not in an album';

  @override
  String get ortSetzen => 'Set place';

  @override
  String get ortAendern => 'Change place';

  @override
  String get ortEntfernen => 'Remove place';

  @override
  String get ortKeiner => 'No place';

  @override
  String get ortSuchenBeispiel => 'e.g. Goslar or Paris, France';

  @override
  String get ortKeinTreffer => 'No place found.';

  @override
  String get ortKeinVerzeichnis => 'The server has no place directory.';

  @override
  String get ortKeineVerbindung => 'Searching for places needs the server.';

  @override
  String get auswahlOrt => 'Place';

  @override
  String get auswahlSchlagwort => 'Tag';

  @override
  String get auswahlFarbe => 'Color';

  @override
  String auswahlFarbeFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Changed the color label of $n items',
      one: 'Changed the color label of 1 item',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKiBeschreibung => 'AI text';

  @override
  String auswahlKiBeschreibungFertig(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Used the AI description for $n items',
      one: 'Used the AI description for 1 item',
    );
    return '$_temp0';
  }

  @override
  String get auswahlKiBeschreibungKeine =>
      'None of the items without a description of their own has an AI description.';

  @override
  String get auswahlTitelbild => 'Cover';

  @override
  String auswahlTitelbildFertig(String album) {
    return 'Set the cover of “$album”';
  }

  @override
  String get auswahlAusAlbum => 'Remove';

  @override
  String auswahlAusAlbumFertig(int n, String album) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Removed $n items from “$album”',
      one: 'Removed 1 item from “$album”',
    );
    return '$_temp0';
  }

  @override
  String ortFuerAufnahmen(int n) {
    return 'Set place for $n items';
  }

  @override
  String get kontoDatenschutz => 'Privacy policy';

  @override
  String get kontoLizenzen => 'Licenses';

  @override
  String get kontoLoeschen => 'Delete account';

  @override
  String get kontoLoeschenHinweis =>
      'Deletes your account on the server; the library follows after 30 days.';

  @override
  String kontoLoeschenText(String name, int tage) {
    return 'Your account “$name” is deleted right away, and all its devices are signed out. Photo Vault keeps your photos, videos and details on the server aside for $tage more days – the server\'s administrator can back them up during that time – and then deletes them for good. The items in this device\'s photo library stay where they are.';
  }

  @override
  String get kontoLoeschenName => 'Type the account name to confirm';

  @override
  String get kontoLoeschenKnopf => 'Delete account permanently';

  @override
  String get kontoLoeschenFalsch => 'Password or code is wrong.';

  @override
  String get kontoLoeschenLetzterVerwalter =>
      'This is the last administrator of this server. Create another administrator account first.';

  @override
  String get streckeTitel => 'Record route';

  @override
  String get streckeErklaerung =>
      'For photos from a camera without GPS: the phone records your route, even in your pocket. Once saved, the route goes to the server as a track. On the computer, “Locate from GPX or timeline” → “Choose a recorded track” then places the camera photos along the route by their capture time.';

  @override
  String get streckeStarten => 'Start recording';

  @override
  String get streckeFortsetzen => 'Resume';

  @override
  String get streckeAnhalten => 'Pause';

  @override
  String get streckeSpeichern => 'Finish and save';

  @override
  String get streckeVerwerfen => 'Discard';

  @override
  String get streckeVerwerfenFrage => 'Discard recording?';

  @override
  String get streckeVerwerfenText => 'The recorded points will be lost.';

  @override
  String get streckeLaeuft => 'Recording';

  @override
  String get streckeAngehalten => 'Paused – the points are kept';

  @override
  String streckeStand(String km, int punkte, String dauer) {
    return '$km km · $punkte points · $dauer';
  }

  @override
  String streckeFehler(String fehler) {
    return 'Location stopped working: $fehler';
  }

  @override
  String get streckeZuKurz =>
      'Too short to save – a route needs at least two points.';

  @override
  String streckeGespeichert(String km) {
    return 'Route saved ($km km). It goes to the server with the next sync.';
  }

  @override
  String streckeName(String beginn) {
    return 'Route from $beginn';
  }

  @override
  String get streckeKeineErlaubnis =>
      'Without access to your location the app cannot record a route.';

  @override
  String get streckeErlaubnisAbgelehnt =>
      'Location access is denied. Allow it in the device settings.';

  @override
  String get streckeOrtungAus =>
      'Location services are turned off on this device.';

  @override
  String get streckeEinstellungen => 'Settings';

  @override
  String get streckeMitteilungTitel => 'Recording route';

  @override
  String get streckeMitteilungText => 'For your camera photos';

  @override
  String get streckeAkku =>
      'Recording uses battery. Finish it when you stop taking photos.';

  @override
  String get streckeNichtGespeichert =>
      'The route could not be saved. It stays here, paused – please try again.';

  @override
  String get streckeDateiUnvollstaendig =>
      'The route could not be stored completely on the phone (storage full?). If the app is closed now, part of it will be missing – save it soon.';
}
