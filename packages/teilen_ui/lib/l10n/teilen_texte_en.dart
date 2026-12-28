// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'teilen_texte.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class TeilenTexteEn extends TeilenTexte {
  TeilenTexteEn([String locale = 'en']) : super(locale);

  @override
  String get erinnerungenLadeFehler =>
      'Memories could not be loaded. Please check memory controls and try again.';

  @override
  String get erinnerungsfilterDefekt =>
      'The saved exclusions cannot be read. Automatic memories remain blocked. Saving replaces the exclusions with the selection shown here.';

  @override
  String get beschriftungZurueck => 'Previous suggestions';

  @override
  String get beschriftungWeiter => 'More suggestions';

  @override
  String get geteiltMitMir => 'Shared with me';

  @override
  String geteiltVon(String name) {
    return 'by $name';
  }

  @override
  String geteiltAlbumVon(String name) {
    return 'Shared by $name';
  }

  @override
  String geteiltBeigetragenVon(String name) {
    return 'Contributed by $name';
  }

  @override
  String get geteiltHinzufuegen => 'Add photos';

  @override
  String get geteiltVerlassen => 'Stop showing';

  @override
  String geteiltVerlassenFrage(String name, String besitzer) {
    return 'Stop showing “$name”? The photos stay with $besitzer; only $besitzer can share it again.';
  }

  @override
  String get geteiltNichtMehr => 'This album is no longer shared with you.';

  @override
  String geteiltLaedtHoch(int i, int n) {
    return 'Uploading $i of $n …';
  }

  @override
  String geteiltHinzugefuegt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items added',
      one: '1 item added',
    );
    return '$_temp0';
  }

  @override
  String get geteiltNurAnsehen => 'You can no longer add to this album.';

  @override
  String get geteiltSpeicherVoll => 'The server storage is full.';

  @override
  String geteiltFehler(String name) {
    return '“$name” failed.';
  }

  @override
  String get geteiltOffline => 'The server cannot be reached right now.';

  @override
  String get geteiltLeer => 'The album is empty.';

  @override
  String get uebernehmen => 'Save to my library';

  @override
  String get uebernehmenAlle => 'Save all to my library';

  @override
  String get uebernehmenLaeuft => 'Saving to your library …';

  @override
  String uebernommen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n saved to your library',
      one: 'Saved to your library',
    );
    return '$_temp0';
  }

  @override
  String uebernommenSchonDa(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n already in your library',
      one: 'Already in your library',
    );
    return '$_temp0';
  }

  @override
  String uebernehmenWartet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n videos are still being prepared – please try again shortly',
      one: 'A video is still being prepared – please try again shortly',
    );
    return '$_temp0';
  }

  @override
  String get uebernehmenVoll => 'Storage is full.';

  @override
  String uebernehmenFehler(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n failed',
      one: 'One failed',
    );
    return '$_temp0';
  }

  @override
  String get geteiltEntfernen => 'Remove from album';

  @override
  String geteiltEntfernenFrage(String name) {
    return 'Remove your contribution “$name” from the album? If it is in no other album, it goes to the owner\'s trash.';
  }

  @override
  String get geteiltEntfernt => 'Removed from the album';

  @override
  String get kontenTeilen => 'Share with accounts';

  @override
  String kontenTeilenTitel(String titel) {
    return 'Share “$titel” with accounts';
  }

  @override
  String get kontenTeilenHinweis =>
      'Other accounts on this server see the album under “Shared with me” – in the browser and on the phone.';

  @override
  String get kontenBeitragenHinweis =>
      'Anyone allowed to contribute adds photos and videos directly to this album. They go into your library.';

  @override
  String get kontenAnsehen => 'View';

  @override
  String get kontenBeitragen => 'Contribute';

  @override
  String get kontenOhneOrt => 'Without location';

  @override
  String get kontenMitOrt => 'With location';

  @override
  String get kontenOrtHinweis =>
      '“With location”: the originals can be downloaded unchanged, including where they were taken. “Without location”: all photos come without location details; capture time and camera remain.';

  @override
  String get kontenNiemand => 'Not shared with anyone.';

  @override
  String get kontenKeineAnderen => 'There is no other account on this server.';

  @override
  String get kontenTeilenKnopf => 'Share';

  @override
  String get familiengruppen => 'Family groups';

  @override
  String get familiengruppenHinweis =>
      'Combine accounts into groups – such as “Family” or “Grandparents” – and share albums and your library with the whole group. Anyone who joins sees everything the group sees right away; anyone who leaves no longer does. Only the account that creates a group can see it.';

  @override
  String get familiengruppenKeine => 'No groups yet.';

  @override
  String get familiengruppenVerwalten => 'Manage groups …';

  @override
  String get familiengruppeNeu => 'New group, e.g. “Family”';

  @override
  String get familiengruppeAnlegen => 'Create';

  @override
  String get familiengruppeName => 'Group name';

  @override
  String get familiengruppeUmbenennen => 'Rename';

  @override
  String familiengruppeNameVergeben(String name) {
    return 'A group named “$name” already exists.';
  }

  @override
  String get familiengruppeLoeschen => 'Delete group';

  @override
  String familiengruppeLoeschenFrage(String name) {
    return 'Delete the group “$name”? Its members will no longer see what you shared with the group.';
  }

  @override
  String get familiengruppeNiemand => 'No one in this group yet.';

  @override
  String get familiengruppeAufnehmen => 'Add';

  @override
  String familiengruppeMitgliedEntfernen(String name) {
    return 'Remove $name from the group';
  }

  @override
  String familiengruppeSieht(String was) {
    return 'Sees: $was';
  }

  @override
  String get familiengruppeSiehtNichts =>
      'Sees nothing yet – share an album or your library with the group.';

  @override
  String familiengruppeAlbum(String name) {
    return '“$name”';
  }

  @override
  String get familiengruppeBibliothek => 'the whole library';

  @override
  String familiengruppeMitglieder(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String familiengruppeUeber(String gruppe) {
    return 'via “$gruppe”';
  }

  @override
  String familiengruppeTitel(String gruppe) {
    return 'Group “$gruppe”';
  }

  @override
  String get familiengruppeTeilen => 'Share with group';

  @override
  String get familiengruppeTeilenHinweis =>
      'Shared with a family group, every member sees the album – including anyone who joins later.';

  @override
  String get abbrechen => 'Cancel';

  @override
  String get entfernen => 'Remove';

  @override
  String get schliessen => 'Close';

  @override
  String get neueBeitraegeTitel => 'New in your shared albums';

  @override
  String neueBeitraegeAlbum(String name, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '“$name”: $n new items',
      one: '“$name”: 1 new item',
    );
    return '$_temp0';
  }

  @override
  String neueBeitraegeVon(String namen) {
    return 'from $namen';
  }

  @override
  String get neuesTitel => 'News from the family';

  @override
  String get neuesAllesGesehen => 'Mark all as seen';

  @override
  String get neuesNeuGeteilt => 'Newly shared with you';

  @override
  String get neuesNeuFreigegeben => 'Newly shared with you';

  @override
  String get neuesZeitkapsel => 'Time capsule opened';

  @override
  String neuesFotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n new photos',
      one: '1 new photo',
    );
    return '$_temp0';
  }

  @override
  String neuesKommentare(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n comments',
      one: '1 comment',
    );
    return '$_temp0';
  }

  @override
  String neuesGefaellt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n likes',
      one: '1 like',
    );
    return '$_temp0';
  }

  @override
  String neuesBeschriftungen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n caption suggestions',
      one: '1 caption suggestion',
    );
    return '$_temp0';
  }

  @override
  String neuesVon(String namen, String tag) {
    return 'from $namen · $tag';
  }

  @override
  String neuesKommentar(String name, String text) {
    return '$name: “$text”';
  }

  @override
  String neuesMarke(int n) {
    return '$n new';
  }

  @override
  String neuesWeitere(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Show $n more',
      one: 'Show 1 more',
    );
    return '$_temp0';
  }

  @override
  String partnerBibliothekVon(String name) {
    return 'Library of $name';
  }

  @override
  String get partnerGanzeBibliothek => 'Whole library';

  @override
  String get partnerNichtMehr => 'This library is no longer shared with you.';

  @override
  String partnerVerlassenFrage(String name) {
    return 'Stop showing the library of $name? Only $name can share it again.';
  }

  @override
  String get bibliothekTeilen => 'Share library';

  @override
  String get bibliothekTeilenTitel => 'Share library';

  @override
  String get bibliothekTeilenHinweis =>
      'Accounts listed here see your library under “Shared with me” – all of it, or only from a date on and with certain people; without locked items and trash, view only.';

  @override
  String get kommentare => 'Comments';

  @override
  String get kommentarSchreiben => 'Write a comment …';

  @override
  String get kommentarSenden => 'Send';

  @override
  String get kommentarEntfernen => 'Remove comment';

  @override
  String get kommentarEntfernenFrage => 'Remove this comment?';

  @override
  String get kommentareKeine => 'No comments yet.';

  @override
  String get kommentarZuFoto => 'on a photo';

  @override
  String get kommentarFehler => 'That did not work. Please try again later.';

  @override
  String get fehlerAllgemein => 'That did not work.';

  @override
  String get kommentareHinweis =>
      'Everyone the album is shared with sees the comments.';

  @override
  String get gefaelltMir => 'Like';

  @override
  String gefaelltNamen(String namen) {
    return 'Liked by $namen';
  }

  @override
  String get speichern => 'Save';

  @override
  String get automatischFuellen => 'Fill automatically';

  @override
  String automatischTitel(String name) {
    return 'Fill “$name” automatically';
  }

  @override
  String get automatischHinweis =>
      'Photos of the chosen people go into this album by themselves – also ones on which they are recognized only later. What you take out stays out.';

  @override
  String get automatischAus => 'Stop filling automatically';

  @override
  String get automatischAusGemacht =>
      'The album no longer fills itself. What is in it stays.';

  @override
  String automatischDazu(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Added $n items',
      one: 'Added one item',
      zero: 'Nothing new added',
    );
    return '$_temp0';
  }

  @override
  String get regelEine => 'One of them';

  @override
  String get regelAlle => 'All together';

  @override
  String get regelMindestensEine => 'Choose at least one person.';

  @override
  String get regelHoechstens => 'At most 20 people.';

  @override
  String regelPersonenFehlen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n chosen people no longer exist.',
      one: 'One chosen person no longer exists.',
    );
    return '$_temp0';
  }

  @override
  String regelMit(String namen) {
    return 'with $namen';
  }

  @override
  String regelZusammen(String namen) {
    return '$namen together';
  }

  @override
  String regelAb(String tag) {
    return 'from $tag';
  }

  @override
  String get aufgenommenAb => 'Taken from';

  @override
  String get jedesDatum => 'any date';

  @override
  String get personSuchen => 'Search person';

  @override
  String get keinePersonGefunden => 'No person found.';

  @override
  String get keinePersonenMitNamen => 'No named people yet.';

  @override
  String get partnerEinschraenken => 'Restrict';

  @override
  String partnerWasSieht(String name) {
    return 'What $name sees';
  }

  @override
  String partnerEinschraenkenHinweis(String name) {
    return 'Without a choice, $name sees your whole library. With people, only photos showing at least one of them – for every file, not just the list.';
  }

  @override
  String get partnerGanz => 'The whole library';

  @override
  String get partnerInZeitleiste => 'Show in my timeline';

  @override
  String get partnerInZeitleisteFern =>
      'Show in the timeline (phone and browser)';

  @override
  String get partnerEingeschraenkt => 'Only part of the library';

  @override
  String get nachlass => 'Legacy contact';

  @override
  String get nachlassHinweis =>
      'A legacy contact can request access to your library – for instance if something happens to you. If you do not object within the waiting period, they then see your whole library under “Shared with me”, to view and download only. The request shows in the browser, on the phone and on the computer.';

  @override
  String get nachlassMeine => 'Your legacy contacts';

  @override
  String get nachlassFuerMich => 'You are the legacy contact for';

  @override
  String get nachlassKeine => 'Nobody named yet.';

  @override
  String get nachlassBenennen => 'Name';

  @override
  String get nachlassAblehnen => 'Decline';

  @override
  String get nachlassVerlangen => 'Request access';

  @override
  String get nachlassZurueckziehen => 'Withdraw request';

  @override
  String nachlassFristTage(int n) {
    return '$n days waiting period';
  }

  @override
  String nachlassOffen(String tag) {
    return 'requests access – granted on $tag unless you object';
  }

  @override
  String nachlassHatZugang(String tag) {
    return 'has access since $tag';
  }

  @override
  String nachlassDuHastZugang(String tag) {
    return 'Access since $tag – under “Shared with me”';
  }

  @override
  String nachlassVerlangenFrage(String name, int tage) {
    return 'Request access to the library of $name? $name sees the request and can object for $tage days. After that you see the whole library, to view and download only.';
  }

  @override
  String nachlassAnfrage(String name, String tag) {
    return '$name requests access to your library (legacy contact). Unless you object, $name gets it on $tag.';
  }

  @override
  String get collage => 'Collage';

  @override
  String get collageVorlage => 'Layout';

  @override
  String get collageFormat => 'Format';

  @override
  String get collageAbstand => 'Spacing';

  @override
  String get collageEcken => 'Corners';

  @override
  String get collageHintergrund => 'Background';

  @override
  String get collageReihenfolge => 'Order';

  @override
  String get collageReihenfolgeHinweis =>
      'A tap moves a photo to the front – with “Large left” and “Large on top” it becomes the large one.';

  @override
  String get collageRaster => 'Grid';

  @override
  String get collageReihe => 'Side by side';

  @override
  String get collageStapel => 'Stacked';

  @override
  String get collageGrossLinks => 'Large left';

  @override
  String get collageGrossOben => 'Large on top';

  @override
  String get collageQuadrat => 'Square';

  @override
  String get collageQuer => '3:2';

  @override
  String get collageHoch => '2:3';

  @override
  String get collageStory => '9:16';

  @override
  String get collageGespeichert =>
      'Collage saved – it is in the timeline next to its photos.';

  @override
  String get collageZweiBisNeun => 'A collage needs 2 to 9 photos.';

  @override
  String get erinnerungsfilterTitel => 'Filter memories';

  @override
  String get erinnerungsfilterHinweis =>
      'Exclude selected people, albums and dates from automatic memories. This selection applies to all connected devices.';

  @override
  String get erinnerungPersonen => 'People';

  @override
  String get erinnerungAlben => 'Albums';

  @override
  String get erinnerungZeiten => 'Dates';

  @override
  String get erinnerungEintragFehlt => 'No longer available';

  @override
  String get erinnerungZeitraumEntfernen => 'Remove date range';

  @override
  String get erinnerungZeitraumHinzufuegen => 'Add date range';

  @override
  String get erinnerungsfilterFehler => 'The filters could not be saved.';

  @override
  String get erinnerungsfilterSpeichern => 'Save';

  @override
  String get beschriftungTitel => 'Caption suggestions';

  @override
  String get beschriftungHinweis =>
      'Suggest people, places or an approximate capture year. The owner reviews and applies the details.';

  @override
  String get beschriftungFehler =>
      'The action could not be completed. Refresh the list and check for changed details or ambiguous people.';

  @override
  String get beschriftungPerson => 'Person';

  @override
  String get beschriftungOrt => 'Place';

  @override
  String get beschriftungJahr => 'Approximate capture year';

  @override
  String get beschriftungGesichtWaehlen => 'Choose a face in the photo';

  @override
  String beschriftungGesicht(int anzahl) {
    return 'Face $anzahl';
  }

  @override
  String get beschriftungVorschlagen => 'Send suggestion';

  @override
  String beschriftungAktuell(String wert) {
    return 'Current value $wert';
  }

  @override
  String get beschriftungAngenommen => 'Accepted';

  @override
  String get beschriftungAbgelehnt => 'Rejected';

  @override
  String get beschriftungOffen => 'Pending';

  @override
  String get beschriftungAblehnen => 'Reject';

  @override
  String get beschriftungAnnehmen => 'Accept';

  @override
  String get beschriftungFoto => 'Review photo';

  @override
  String get beschriftungAktualisieren => 'Refresh';

  @override
  String get beschriftungPersonAutomatisch => 'Matching or new person';

  @override
  String get erinnerungsfilterZeitbezug =>
      'The saved date ranges need an explicit time reference. Saving confirms them using this device’s time zone. Automatic memories remain blocked until then.';

  @override
  String get beschriftungWeiterePersonen => 'More people with the same name';

  @override
  String get zeitkapselTitel => 'Time capsule';

  @override
  String zeitkapselOeffnetAm(String datum) {
    return 'This time capsule opens on $datum.';
  }

  @override
  String zeitkapselVon(String name, String datum) {
    return 'Time capsule from $name · from $datum';
  }

  @override
  String zeitkapselBis(String datum) {
    return 'Time capsule: visible from $datum';
  }

  @override
  String get zeitkapselSofort => 'Visible now';

  @override
  String get zeitkapselTagWaehlen => 'Only from a date …';

  @override
  String get zeitkapselWann => 'Visible from when?';

  @override
  String get zeitkapselHinweis =>
      'Time capsule: until the chosen day the account only sees that the album exists and when it opens – for an 18th birthday, say.';
}
