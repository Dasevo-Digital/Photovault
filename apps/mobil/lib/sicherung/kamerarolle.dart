import 'dart:async';
import 'dart:io';

/// Die Fotos und Videos auf dem Telefon, so weit die Sicherung sie braucht.
///
/// Eine Schnittstelle statt `photo_manager` direkt: Der Lauf der Sicherung
/// (siehe `Sicherungslauf`) lässt sich so mit Dateien aus einem Ordner
/// gegen einen echten Server prüfen, ohne Telefon.
abstract class Kamerarolle {
  /// Alle Einträge der gewählten Alben, der neueste zuerst – damit das
  /// Frischeste zuerst sicher ist.
  Future<List<Rolleneintrag>> eintraege({required bool videos});

  /// Gibt Platz frei, den das Bereitstellen der Dateien gekostet hat
  /// (iOS kopiert jedes Original erst in einen Zwischenspeicher).
  Future<void> aufraeumen();

  /// Löscht Einträge vom Telefon (siehe `Speicherfreigabe`); das System
  /// fragt den Nutzer dabei selbst. Gibt zurück, wie viele gingen.
  Future<int> loesche(List<String> ids);

  /// Welche von [ids] noch auf dem Telefon liegen und die App löschen darf;
  /// was im Papierkorb der Galerie liegt, zählt nicht (#729). Bilder einer
  /// Serie gehören nicht dazu: Was iOS mit den übrigen macht, wenn das
  /// Titelbild geht, sagt es nicht zu (#314).
  Future<List<String>> vorhanden(List<String> ids);
}

/// Ein Eintrag der Kamerarolle: ein Foto, ein Video oder ein Live Photo.
class Rolleneintrag {
  const Rolleneintrag({
    required this.id,
    required this.geaendert,
    required this.aufgenommen,
    required this.video,
    required this.dateien,
    this.lokal,
    this.quelle,
    this.bearbeitetesVideo,
    this.bearbeitetAmTelefon,
    this.kennzeichen,
    this.zeitlupe = false,
    this.serie,
    this.serientitel = false,
    this.serienauswahl = false,
    this.favorit = false,
  });

  /// Die Kennung auf dem Telefon (MediaStore bzw. Fotomediathek).
  final String id;

  /// Ändert sich, wenn der Eintrag bearbeitet wurde.
  final DateTime geaendert;

  final DateTime aufgenommen;
  final bool video;

  /// Die Dateien, die zum Server gehen – beim Live Photo das Bild und das
  /// Video, sonst eine. Lädt sie bei Bedarf (iCloud); `null`, wenn das
  /// nicht geht. Über die [Bereitstellung] meldet die Rolle, dass es
  /// vorangeht, und der Lauf kann abbrechen (#437).
  final Future<List<Rollendatei>?> Function(Bereitstellung b) dateien;

  /// Ob das Original schon auf dem Telefon liegt (und nicht erst aus iCloud
  /// käme); `null`, wenn die Rolle es nicht weiss.
  final Future<bool> Function()? lokal;

  /// Ob dieses Video auf dem Telefon bearbeitet wurde oder eine Zeitlupe
  /// ist. Solche bleiben beim Freigeben auf dem Telefon: Was die Fotos-App
  /// abspielt, ist nicht das Original.
  final Future<bool> Function()? bearbeitetesVideo;

  /// Ob es eine Zeitlupe vom iPhone ist (#750): im Original ein Clip mit
  /// 120 oder 240 Bildern je Sekunde, verlangsamt erst beim Abspielen. Für
  /// sie geht auch die Fassung zum Server, die Fotos abspielt
  /// ([Rollendatei.teil] `bearbeitet`); fehlt sie dort noch, holt der Lauf
  /// sie nach.
  final bool zeitlupe;

  /// Ob der Eintrag gerade eine Bearbeitung trägt (unter iOS
  /// `hasAdjustments`); `null`, wenn die Rolle es nicht weiss (#595).
  ///
  /// iOS ändert den Änderungsstand ([geaendert]) auch, wenn man ein Foto zum
  /// Favoriten macht, es ausblendet oder die Fotos-App es analysiert. Ohne
  /// Bearbeitung ist dann nichts Neues zu sichern: Der Lauf trägt nur den
  /// neuen Stand nach, statt das Original wieder bereitzustellen (unter
  /// Umständen aus iCloud), zu hashen und beim Server nachzufragen.
  final Future<bool> Function()? bearbeitetAmTelefon;

  /// Das Kennzeichen der Bearbeitung, wie es jetzt ist, ohne eine Datei zu
  /// laden (#772): bei einem Video wie [Bereitstellung.videofassung]
  /// (`zeitlupe:…`, `bearbeitet:…`), bei einem bearbeiteten Foto
  /// `bearbeitet:…`; `null`, wenn der Eintrag keine Bearbeitung trägt.
  /// Wirft, wenn es sich nicht feststellen lässt. Fehlt es (`null` als
  /// Funktion), weiss die Rolle es nicht.
  ///
  /// Ist es gleich dem gesicherten, hat sich nur der Änderungsstand
  /// geändert (Favorit, Album, Analyse der Fotos-App): Bis dahin lud der
  /// Lauf das Original eines bearbeiteten Eintrags dafür wieder, unter iOS
  /// aus iCloud, und rechnete seine Prüfsumme.
  final Future<String?> Function()? kennzeichen;

  /// Der Eintrag der Plattform dahinter (`AssetEntity`) – für Miniaturen
  /// in der Zeitleiste; `null` in einer Rolle aus Dateien.
  final Object? quelle;

  /// Die Kennung der Serie, zu der dieser Eintrag gehört (#314).
  final String? serie;

  /// Ob er das Titelbild seiner Serie ist – das, was die Fotos-App zeigt.
  final bool serientitel;

  /// Ob jemand dieses Bild in der Fotos-App aus der Serie ausgewählt hat.
  /// Es steht dort dann als eigenes Foto und kommt nicht in den Stapel.
  final bool serienauswahl;

  /// Ob er auch in der Fotos-App als eigenes Bild zu sehen ist. Nur solche
  /// gehören zwischen die Fotos der Zeitleiste.
  bool get eigenesBild => serie == null || serientitel || serienauswahl;

  /// Ob er auf dem Telefon ein Favorit ist (#542).
  final bool favorit;

  /// Die Serie, in deren Stapel er gehört; `null` für Ausgewählte.
  String? get stapelserie => serienauswahl ? null : serie;
}

/// Ein Album der Fotos-App mit den Kennungen seiner Einträge – für die
/// Übernahme in ein Album der Bibliothek (#542).
class Telefonalbum {
  const Telefonalbum({
    required this.id,
    required this.name,
    required this.eintraege,
  });

  final String id;
  final String name;
  final Set<String> eintraege;
}

/// Eine Datei eines Eintrags.
class Rollendatei {
  const Rollendatei({
    required this.teil,
    required this.name,
    required this.datei,
  });

  /// `bild` oder `video` – unterscheidet die Hälften eines Live Photos im
  /// Sicherungsstand. `bearbeitet` ist die in der Fotos-App bearbeitete
  /// Fassung des Bildes (#271) oder des Videos, etwa einer Zeitlupe
  /// (#750); der Server legt sie über das Original.
  final String teil;

  /// Der Name auf dem Server. Bei einem Live Photo tragen beide Hälften
  /// denselben Stamm (`IMG_1234.HEIC`, `IMG_1234.MOV`); daran erkennt der
  /// Server das Paar.
  final String name;

  final File datei;
}

/// Das Bereitstellen der Dateien eines Eintrags (#437): Ein Original, das
/// nur in iCloud liegt, oder ein grosses Video kann lange brauchen, und ein
/// Download, der nie zurückkommt, hielt den Lauf samt Sperre für immer.
/// Die Rolle meldet hier, dass es vorangeht ([geht]), und trägt ein, wie
/// sich ein laufender Abruf abbrechen lässt ([beiAbbruch]); der Lauf bricht
/// ab, wenn er aufhören soll oder es zu lange nicht vorangeht.
class Bereitstellung {
  Bereitstellung({
    this.bekannteVideofassung,
    this.videofassungen = true,
    this.nurFassung = false,
    this.beiFortschritt,
    this.vorDerFassung,
  });

  /// Nur die Fassung eines Videos, ohne sein Original (#780): Der Clip
  /// einer schon gesicherten Zeitlupe liegt am Server, und der Lauf kennt
  /// seine Prüfsumme aus dem Stand. Bis dahin lud die Rolle ihn trotzdem
  /// zuerst – mit „iPhone-Speicher optimieren“ aus iCloud –, nur damit der
  /// Lauf ihn hashen konnte. [vorDerFassung] bekommt dann keine Datei.
  final bool nurFassung;

  /// Wie weit das Bereitstellen ist, 0 bis 1 – soweit die Rolle es weiss,
  /// etwa beim Rendern der Fassung einer Zeitlupe (#770).
  final void Function(double anteil)? beiFortschritt;

  /// Ob der Server die Fassung eines Videos über sein Original legt (#750,
  /// `funktionen.videobearbeitung` in `/api/v1/zustand`). Ein älterer
  /// nähme sie als eigenes Video auf; dann holt die Rolle sie gar nicht.
  final bool videofassungen;

  /// Das Kennzeichen der Videofassung, die schon zum Server ging (#750,
  /// siehe [videofassung]); ist es noch dasselbe, holt die Rolle sie nicht
  /// noch einmal. [vorDerFassung] kann es setzen.
  String? bekannteVideofassung;

  /// Läuft mit dem Original eines Videos, bevor die Rolle seine Fassung
  /// rendert (#769): Der Lauf fragt den Server, welche schon über dem Clip
  /// liegt, und setzt [bekannteVideofassung]. `false`: keine Fassung holen.
  /// Mit [nurFassung] ohne Datei (`null`): Die Prüfsumme des Clips steht im
  /// Stand.
  final Future<bool> Function(File? original)? vorDerFassung;

  /// Das Kennzeichen der Fassung, die die Fotos-App von diesem Video
  /// abspielt – einer Zeitlupe oder einer Bearbeitung (#750); von der Rolle
  /// eingetragen. Es ändert sich nur mit der Bearbeitung. Die Fassung muss
  /// die Rolle erst rendern, und dabei kommen jedes Mal andere Bytes
  /// heraus: Ohne das Kennzeichen läge nach jedem neuen Änderungsstand
  /// (Favorit, Analyse der Fotos-App) eine weitere Variante auf dem Server.
  String? videofassung;

  /// Ob sich die Fassung nicht holen liess; das Original geht trotzdem.
  bool videofassungGescheitert = false;

  /// Das Kennzeichen der Bearbeitung eines Fotos (#772, siehe
  /// [Rolleneintrag.kennzeichen]); von der Rolle eingetragen, bevor sie die
  /// Dateien lädt – kommt die Bearbeitung erst danach, gälte sonst ein
  /// Kennzeichen, dessen Datei nie zum Server ging.
  String? kennzeichen;

  final _abbrecher = <Future<void> Function()>[];
  final _nachErledigt = <Future<void> Function()>[];
  var _abgebrochen = false;
  var _zuletzt = DateTime.now();

  /// Wann es zuletzt voranging (oder wann es begann).
  DateTime get zuletzt => _zuletzt;

  bool get abgebrochen => _abgebrochen;

  /// Es geht voran – etwa ein Stück des Downloads aus iCloud.
  void geht() => _zuletzt = DateTime.now();

  /// So lässt sich ein laufender Abruf abbrechen. Ist schon abgebrochen,
  /// geschieht es gleich.
  void beiAbbruch(Future<void> Function() abbrechen) {
    if (_abgebrochen) {
      unawaited(abbrechen().catchError((_) {}));
    } else {
      _abbrecher.add(abbrechen);
    }
  }

  /// Bricht ab, was eingetragen ist.
  void brichAb() {
    if (_abgebrochen) return;
    _abgebrochen = true;
    for (final a in _abbrecher) {
      unawaited(a().catchError((_) {}));
    }
    _abbrecher.clear();
  }

  /// So gibt die Rolle frei, was sie für diesen Eintrag über den Lauf
  /// hinaus aufhebt (#768): die gerenderte Fassung einer Zeitlupe. Sie
  /// bleibt liegen, bis der Eintrag sicher ist – sonst begänne ihr Upload
  /// nach jeder Unterbrechung von vorn, mit neu gerenderten Bytes.
  void nachErledigt(Future<void> Function() freigeben) =>
      _nachErledigt.add(freigeben);

  /// Der Eintrag ist sicher (oder endgültig abgelehnt).
  Future<void> erledigt() async {
    final liste = [..._nachErledigt];
    _nachErledigt.clear();
    for (final f in liste) {
      try {
        await f();
      } on Object {
        // Was liegen bleibt, räumt die Rolle später nach Alter ab.
      }
    }
  }
}
