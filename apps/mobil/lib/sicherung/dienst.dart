import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kern/abgleich/abgleich.dart' show Abgleichszustand;
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:kern/db/database.dart';

import '../benachrichtigungen.dart';
import '../lokal/ungesichert.dart';
import 'freigabe.dart';
import 'hintergrund.dart';
import 'kamerarolle.dart';
import 'lauf.dart';
import 'photo_manager_rolle.dart';
import 'serien.dart';
import 'sofort.dart';
import 'stand.dart';
import 'telefonloeschung.dart';
import 'uebernahme.dart';
import 'weiterlaufen.dart';

/// Ob die App die Fotos lesen darf.
enum Zugriff { unbekannt, erlaubt, teilweise, verweigert }

/// Die Sicherung der Kamerarolle, solange die App offen ist – und das
/// Einplanen für danach (siehe `hintergrund.dart`).
///
/// Läuft beim Start, beim Zurückkehren in die App und wenn neue Fotos
/// dazukommen. Geht die App unter Android mit offener Arbeit in den
/// Hintergrund, übernimmt ein Vordergrunddienst ([imHintergrund]); unter
/// iOS läuft ein vom Nutzer angestossener Lauf weiter ([Weiterlaufen]).
class Sicherungsdienst extends ChangeNotifier {
  Sicherungsdienst({
    required Directory ordner,
    required Uri server,
    required String token,
    this._kopie,
    Heimnetz? heimnetz,
    @visibleForTesting Kamerarolle Function(List<String> alben)? rolle,
    @visibleForTesting Future<bool> Function(Sicherungseinstellungen e)? netz,
    @visibleForTesting
    Future<List<Telefonalbum>> Function(List<String> alben)? telefonalben,
    @visibleForTesting Weiterlaufen? weiterlaufen,
  }) : _stand = Sicherungsstand.oeffne(ordner),
       _heimnetz = heimnetz,
       _verbindung = Serververbindung(server, token, heimnetz: heimnetz),
       _rolle = rolle ?? ((alben) => PhotoManagerRolle(alben: alben)),
       _netzPasst = netz ?? netzPasst,
       _telefonalben = telefonalben ?? PhotoManagerRolle.albenMitEintraegen,
       _weiter = weiterlaufen ?? (Platform.isIOS ? Weiterlaufen() : null) {
    // Die Zeit des Systems ist um, oder der Nutzer hat die Sicherung in
    // dessen Anzeige beendet (#707).
    _weiter?.beiAblauf = () => _abbruch = true;
  }

  final Sicherungsstand _stand;
  final Serververbindung _verbindung;

  /// Vor jedem Lauf zuerst die Heimadresse (#699).
  final Heimnetz? _heimnetz;

  /// Die Kopie der Bibliothek, um gesicherte Serien zu stapeln.
  final AppDatabase? _kopie;
  final Kamerarolle Function(List<String> alben) _rolle;
  final Future<bool> Function(Sicherungseinstellungen e) _netzPasst;
  final Future<List<Telefonalbum>> Function(List<String> alben) _telefonalben;

  /// Unter iOS: weitersichern ausserhalb der App (#707); sonst `null`.
  final Weiterlaufen? _weiter;

  /// Wie oft ein laufender Lauf nachsieht, ob das Netz noch passt.
  @visibleForTesting
  static Duration netzpruefung = const Duration(seconds: 15);

  /// Woher ein laufender Lauf sofort erfährt, dass das Netz wechselt
  /// (#595, siehe [netzwechselVomTelefon]).
  @visibleForTesting
  static Stream<Object?> Function() netzwechsel = netzwechselVomTelefon;

  Sicherungseinstellungen get einstellungen => _stand.einstellungen;

  Zugriff zugriff = Zugriff.unbekannt;

  bool get laeuft => _laeuft;
  var _laeuft = false;
  var _abbruch = false;

  /// Wie weit der laufende Lauf ist.
  Fortschritt? fortschritt;

  /// Was auf dem Telefon liegt und noch nicht auf dem Server – für die
  /// Zeitleiste (Issue #127); `null`, solange noch nicht nachgesehen.
  List<LokaleAufnahme>? ungesichert;

  /// Sieht nach, was noch nicht gesichert ist – nach jedem Lauf und wenn
  /// Fotos dazukommen. Ohne Sicherung oder Zugriff: nichts.
  ///
  /// Gezählt wird, was ein Lauf sichern würde: bei gewählten Alben nur
  /// deren Fotos, bei ausgeschaltetem „Videos sichern“ keine Videos. Sonst
  /// stand neben „Jetzt sichern“ die ganze Mediathek als „nur auf dem
  /// Telefon“, und der Knopf lud sie nie hoch und sagte trotzdem „Alles
  /// ist gesichert.“ (#437).
  ///
  /// **Nie zwei auf einmal (#595).** Ein Lauf, das Ändern der Einstellungen
  /// und das Ziehen in der Zeitleiste stossen sie an. Liefen zwei volle
  /// Auflistungen nebeneinander, konnte die ältere zuletzt schreiben, und
  /// schon Gesichertes stand wieder als „nur auf dem Telefon“ da. Kommt
  /// eine Anfrage während einer Zählung, folgt genau eine weitere – sie
  /// sieht dann den neuesten Stand.
  Future<void> zaehleUngesicherte() {
    if (_zaehlung case final laeuft?) {
      _nochmalZaehlen = true;
      return laeuft;
    }
    return _zaehlung = _zaehleBisRuhig().whenComplete(() => _zaehlung = null);
  }

  Future<void>? _zaehlung;
  var _nochmalZaehlen = false;

  Future<void> _zaehleBisRuhig() async {
    do {
      _nochmalZaehlen = false;
      await _zaehleEinmal();
    } while (_nochmalZaehlen && !_beendet);
  }

  Future<void> _zaehleEinmal() async {
    final e = einstellungen;
    if (!e.an || (zugriff != Zugriff.erlaubt && zugriff != Zugriff.teilweise)) {
      ungesichert = const [];
    } else {
      try {
        final alle = await _rolle(e.alben).eintraege(videos: e.videos);
        // Nach dem Abmelden ist der Stand geschlossen (#595): bekannt()
        // würfe dann einen StateError, den niemand fängt.
        if (_beendet) return;
        ungesichert = nochNichtGesichert(alle, _stand.bekannt().erledigt);
        await _stapleSerien(alle);
        if (_beendet) return;
        await _uebernimm(alle);
      } on MissingPluginException {
        return; // in Tests ohne Telefon
      }
    }
    if (!_beendet) notifyListeners();
  }

  /// Der Stapel ist Beiwerk: Scheitert er, zählt der Rest trotzdem, und
  /// beim nächsten Mal geht es von selbst weiter.
  ///
  /// Nie zwei auf einmal: Ein Lauf endet mit einer Zählung, und ein Ziehen
  /// am Bildschirm kann gleichzeitig eine anstossen – beide schickten
  /// sonst denselben Stapel.
  Future<void> _stapleSerien(List<Rolleneintrag> alle) async {
    final kopie = _kopie;
    if (kopie == null || _beendet || _stapelt) return;
    _stapelt = true;
    try {
      await Serienstapel(stand: _stand, db: kopie).bilde(alle);
    } on Exception catch (f) {
      debugPrint('Serien stapeln: $f');
    } finally {
      _stapelt = false;
    }
  }

  var _stapelt = false;

  /// Favoriten und Alben des Telefons übernehmen (#542) – Beiwerk wie der
  /// Stapel, nie zwei auf einmal.
  Future<void> _uebernimm(List<Rolleneintrag> alle) async {
    final kopie = _kopie;
    if (kopie == null || _beendet || _uebernimmt) return;
    final e = einstellungen;
    if (!e.favoritenUebernehmen &&
        e.albenUebernehmen.isEmpty &&
        _stand.ritualfotos().isEmpty) {
      return;
    }
    _uebernimmt = true;
    try {
      await Uebernahme(
        stand: _stand,
        db: kopie,
      ).fuehreAus(alle, await _telefonalben(e.albenUebernehmen));
    } on Exception catch (f) {
      debugPrint('Favoriten und Alben übernehmen: $f');
    } finally {
      _uebernimmt = false;
    }
  }

  var _uebernimmt = false;

  /// Ein Foto der Ritualkamera (#725): Nach der Sicherung gehört es ins
  /// Album [album]. Stösst gleich einen Lauf an.
  void merkeRitualfoto(String lokal, String album, DateTime zeit) {
    if (_beendet) return;
    _stand.merkeRitualfoto(lokal, album, zeit);
    unawaited(sichere());
  }

  /// Die Ritualfotos, die noch auf ihr Album warten – für die Erinnerung:
  /// Wer heute schon fotografiert hat, wird nicht mehr erinnert, auch wenn
  /// das Foto noch nicht auf dem Server ist.
  List<({String lokal, String album, DateTime zeit})> get offeneRitualfotos =>
      _beendet ? const [] : _stand.ritualfotos();

  /// Legt gesicherte Ritualfotos in ihr Album, sobald die Kopie sie kennt –
  /// ohne die Kamerarolle aufzulisten. Läuft, wenn sich die Bibliothek
  /// ändert, denn das Foto kommt oft erst nach dem Lauf mit dem Abgleich.
  Future<void> uebernimmRitualfotos() async {
    final kopie = _kopie;
    if (kopie == null || _beendet || _uebernimmt) return;
    if (_stand.ritualfotos().isEmpty) return;
    _uebernimmt = true;
    try {
      await Uebernahme(stand: _stand, db: kopie).ritualfotos();
    } on Exception catch (f) {
      debugPrint('Ritualfotos übernehmen: $f');
    } finally {
      _uebernimmt = false;
    }
  }

  /// Warum gerade nicht gesichert wird, obwohl etwas offen ist.
  Wartegrund? wartet;

  /// [wartet] – oder, wenn die App selbst nicht wartet, warum der letzte
  /// Lauf (auch einer im Hintergrund) am Server aufhörte (#531).
  Wartegrund? get wartegrund =>
      wartet ??
      (_laeuft
          ? null
          : switch (_stand.letzterLauf?.abbruch) {
              Laufabbruch.serverVoll => Wartegrund.serverVoll,
              Laufabbruch.kontingentVoll => Wartegrund.kontingentVoll,
              Laufabbruch.serverWeg => Wartegrund.server,
              null => null,
            });

  /// Der letzte Fehler, der den ganzen Lauf beendete.
  Object? fehler;

  /// Ob der Server dieses Telefon abgemeldet hat – gemeldet vom Abgleich
  /// (siehe [meldeAbgemeldet]) oder vom letzten Lauf. Die Sicherungsseite
  /// sagt es auch bei ausgeschalteter Sicherung: Dann gibt es keinen Lauf,
  /// der scheitern könnte, und sie schwieg.
  bool get abgemeldet =>
      _vomServerAbgemeldet ||
      switch (fehler) {
        Serverfehler(abgemeldet: true) => true,
        _ => false,
      };
  var _vomServerAbgemeldet = false;

  /// Was der Abgleich über die Anmeldung weiss (die Sitzung reicht es
  /// weiter).
  void meldeAbgemeldet(bool ja) {
    if (ja == _vomServerAbgemeldet) return;
    _vomServerAbgemeldet = ja;
    if (!_beendet) notifyListeners();
  }

  /// Wie es um den Abgleich steht (die Sitzung reicht jede Meldung weiter).
  void meldeAbgleich(Abgleichszustand? z) {
    final vorher = freigabeMoeglich;
    _abgleich = z;
    if (vorher != freigabeMoeglich && !_beendet) notifyListeners();
    meldeAbgemeldet(z?.abgemeldet ?? false);
  }

  Abgleichszustand? _abgleich;

  /// Ob „Speicher freigeben“ gerade angeboten wird (#425): nur, solange der
  /// Abgleich läuft – der Server antwortet, dieses Telefon ist angemeldet,
  /// und das Schema passt. Steht er still, lässt sich nicht verlässlich
  /// prüfen, was auf dem Server noch liegt. Die eigentliche Bestätigung
  /// gibt der Server selbst ([Speicherfreigabe.kandidaten]).
  bool get freigabeMoeglich => switch (_abgleich) {
    final z? =>
      z.erreichbar && !z.ungeklaert && !z.abgemeldet && !z.schemaAnders,
    null => false,
  };

  /// Siehe [Sicherungsstand.gesichertAls].
  ({String lokal, int geaendert, String? pruefsumme})? gesichertAls(
    String aufnahme,
  ) => _stand.gesichertAls(aufnahme);

  Laufbericht? get letzterLauf => _stand.letzterLauf;
  Map<String, String> get fehlgeschlagen => _stand.fehler;
  int get abgelehnt => _stand.anzahlAbgelehnt;
  Map<String, String> get abgelehntGruende => _stand.abgelehnteGruende;

  Timer? _nachAenderung;
  DateTime _gemeldet = DateTime(0);
  var _beendet = false;

  static const _option = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.common,
      mediaLocation: true,
    ),
  );

  /// Nach dem Öffnen der Kopie: Zugriff prüfen (ohne zu fragen), Aufgabe
  /// einplanen, sichern.
  Future<void> starte() async {
    if (!einstellungen.an) return;
    try {
      var stand = await PhotoManager.getPermissionState(requestOption: _option);
      // Android 7 bis 9 (#729): Seit das Manifest das Schreibrecht nennt,
      // meldet photo_manager ohne es „verweigert“ – auch bei einer
      // Sicherung, die bisher lief. Es gehört zur selben Gruppe wie das
      // Lesen; ist das erteilt, gibt das System es ohne Dialog dazu.
      if (stand == PermissionState.denied &&
          (await PhotoManagerRolle.androidVersion() ?? 99) <= 28) {
        stand = await PhotoManager.requestPermissionExtend(
          requestOption: _option,
        );
      }
      zugriff = _zugriffAus(stand);
      benachrichtigungen = await benachrichtigungenErlaubt();
      await _plane(einstellungen);
      _beobachte();
    } on MissingPluginException {
      return; // in Tests ohne Telefon
    }
    notifyListeners();
    unawaited(sichere());
  }

  static Zugriff _zugriffAus(PermissionState s) => switch (s) {
    PermissionState.authorized => Zugriff.erlaubt,
    PermissionState.limited => Zugriff.teilweise,
    PermissionState.notDetermined => Zugriff.unbekannt,
    _ => Zugriff.verweigert,
  };

  /// Schaltet die Sicherung ein; fragt dafür nach dem Zugriff. Gibt
  /// zurück, ob sie läuft.
  Future<bool> schalteEin() async {
    zugriff = _zugriffAus(
      await PhotoManager.requestPermissionExtend(requestOption: _option),
    );
    if (zugriff == Zugriff.verweigert || zugriff == Zugriff.unbekannt) {
      notifyListeners();
      return false;
    }
    // Ab Android 13 ein Laufzeitrecht (#731); ohne es bleibt die
    // Benachrichtigung des Vordergrunddiensts unsichtbar.
    benachrichtigungen = await frageNachBenachrichtigungen();
    await setze(einstellungen.mit(an: true));
    _beobachte();
    unawaited(sichere(vomNutzer: true));
    return true;
  }

  Future<void> schalteAus() async {
    _abbruch = true;
    _beobachteNicht();
    ungesichert = const [];
    await setze(einstellungen.mit(an: false));
  }

  Future<void> setze(Sicherungseinstellungen e) async {
    final vorher = _stand.einstellungen;
    final andereAuswahl =
        !listEquals(e.alben, vorher.alben) ||
        e.videos != vorher.videos ||
        (e.favoritenUebernehmen && !vorher.favoritenUebernehmen) ||
        e.albenUebernehmen.any((a) => !vorher.albenUebernehmen.contains(a));
    // Wer ein Album abwählt und später wieder wählt, bekommt ein frisches.
    for (final a in vorher.albenUebernehmen) {
      if (!e.albenUebernehmen.contains(a)) _stand.vergissAlbum(a);
    }
    _stand.einstellungen = e;
    await _plane(e);
    notifyListeners();
    // Was „nur auf dem Telefon“ zählt, hängt an den gewählten Alben und
    // daran, ob Videos mitgehen.
    if (andereAuswahl && e.an) unawaited(zaehleUngesicherte());
  }

  /// Ob neue Fotos auch ohne offene App gleich zum Server gehen (#308).
  Sofortstand sofort = Sofortstand.aus;

  /// Was die Erweiterung unter iOS zuletzt getan hat.
  Sofortbericht? sofortbericht;

  /// Android: Ob die App von der Akku-Optimierung ausgenommen ist.
  bool akkuAusgenommen = true;

  /// Ob die App Benachrichtigungen zeigen darf (#731). Ohne sie lädt der
  /// Vordergrunddienst unter Android weiter, sein Stand erscheint aber
  /// nirgends; die Sicherung zeigt dann einen Hinweis.
  bool benachrichtigungen = true;

  /// Android: Fragt nach der Ausnahme von der Akku-Optimierung.
  Future<void> nimmVomAkkuAus() async {
    akkuAusgenommen = await akkuFreigeben();
    if (!_beendet) notifyListeners();
  }

  Future<void> _plane(Sicherungseinstellungen e) async {
    await planeSicherung(e);
    // Fragt den Server; darauf soll die Sicherung nicht warten. Beim
    // Abmelden muss es dagegen geschehen sein, bevor die Verbindung geht.
    if (e.an) {
      unawaited(_stelleSofort(e));
    } else {
      await _stelleSofort(e);
    }
  }

  Future<void> _stelleSofort(Sicherungseinstellungen e) async {
    final kann = await _serverKannSofort(e);
    // Beim Warten auf den Server kann sich die Einstellung geändert haben,
    // oder der Nutzer hat sich abgemeldet (das ändert sie nicht).
    if (e.an && (_beendet || _abgemeldet || !einstellungen.an)) return;
    sofort = await stelleSofort(e.an ? einstellungen : e, serverKann: kann);
    await _ladeSofortbericht();
  }

  /// Ohne Antwort des Servers gilt die letzte; schlimmstenfalls scheitern
  /// ein paar Aufträge, und die App holt die Fotos nach.
  Future<bool> _serverKannSofort(Sicherungseinstellungen e) async {
    if (!Platform.isIOS || !e.an) return _serverKann;
    try {
      final z = await _verbindung.hole('api/v1/zustand');
      _serverKann = (z['funktionen'] as Map?)?['sofort'] != null;
    } on Exception catch (f) {
      debugPrint('Zustand des Servers nicht gelesen: $f');
    }
    return _serverKann;
  }

  var _serverKann = true;
  var _abgemeldet = false;

  Future<void> _ladeSofortbericht() async {
    sofortbericht = await leseSofortbericht();
    akkuAusgenommen = await akkuFrei();
    if (!_beendet) notifyListeners();
  }

  /// Die Auswahl der Fotos ändern (iOS: „Ausgewählte Fotos“).
  Future<void> auswahlAendern() async {
    await PhotoManager.presentLimited();
    unawaited(sichere());
  }

  Future<void> oeffneEinstellungen() => PhotoManager.openSetting();

  /// Speicher auf dem Telefon freigeben – mit der Kopie [db] und dem
  /// Server als Beleg, dass die Aufnahmen dort noch da sind.
  Speicherfreigabe freigabe(AppDatabase db) => Speicherfreigabe(
    stand: _stand,
    rolle: _rolle(einstellungen.alben),
    db: db,
    verbindung: _verbindung,
    telefonalben: _telefonalben,
  );

  /// Räumt die Kopien weg, die photo_manager ausserhalb eines Laufs
  /// bereitgestellt hat – etwa für Beiträge zu geteilten Alben (#437).
  /// Sonst blieben sie liegen, bis der nächste Lauf aufräumt, bei
  /// ausgeschalteter Sicherung bis das System es tut.
  ///
  /// Nur mit der Sperre: Der Zwischenspeicher gehört allen Läufen, und wer
  /// sie hält, lädt womöglich gerade aus ihm hoch. Der räumt danach selbst
  /// auf.
  Future<void> raeumeFotokopienAuf() async {
    if (_beendet || _laeuft) return;
    const wer = 'aufraeumen';
    if (!_stand.sperre(wer, dauer: const Duration(minutes: 1))) return;
    try {
      await _rolle(const []).aufraeumen();
    } on MissingPluginException {
      // in Tests ohne Telefon
    } finally {
      if (!_beendet) _stand.gibFrei(wer);
    }
  }

  /// Aufnahmen auch aus der Fotomediathek löschen (#205) – über alle
  /// Alben, nicht nur die gesicherten.
  Telefonloeschung loeschung(AppDatabase db) =>
      Telefonloeschung(stand: _stand, rolle: _rolle(const []), db: db);

  /// [aufnahme] liegt jetzt als [lokal] auf dem Telefon – mit „Aufs Gerät“
  /// dorthin gelegt (#540). So gilt das Foto als gesichert (der Server hat
  /// es ja), und ein zweites „Aufs Gerät“ erkennt es.
  void merkeAufsTelefon(String lokal, DateTime geaendert, String aufnahme) {
    if (_beendet) return;
    _stand.erledige(lokal, geaendert, ausgang: 'vorhanden', aufnahme: aufnahme);
  }

  /// Wie viele gesicherte Zeitlupen ohne ihre verlangsamte Fassung sind,
  /// weil sie dreimal scheiterte (#752).
  int get zeitlupenOhneFassung => _stand.zeitlupenOhneFassung;

  /// Die Fassungen dieser Zeitlupen gleich noch einmal versuchen.
  void versucheZeitlupenErneut() {
    _stand.vergissVideofassungFehler();
    notifyListeners();
    unawaited(sichere(vomNutzer: true));
  }

  /// Was scheiterte, noch einmal versuchen.
  void versucheFehlerErneut() {
    _stand.vergissFehler();
    notifyListeners();
    unawaited(sichere(vomNutzer: true));
  }

  /// „Jetzt sichern“ von Hand (#204): anders als [sichere] still nie.
  ///
  /// Der Knopf stand in der Zeitleiste neben „N Aufnahmen nur auf dem
  /// Telefon“, und ein Tipp darauf tat oft sichtbar nichts. [sichere]
  /// kehrt aus gutem Grund wortlos zurück, wenn es von selbst läuft –
  /// ohne Zugriff, ohne WLAN bei „Nur im WLAN“ (die Vorgabe), während
  /// eines Laufs im Hintergrund –, und überspringt, was dreimal scheiterte
  /// (zwölf Stunden Pause) oder was der Server abgelehnt hat. Gezählt
  /// wurden beide in der Zeitleiste trotzdem. Wer von Hand tippt, will
  /// es jetzt: Darum hier das Pausierte noch einmal versuchen, nach dem
  /// Zugriff fragen und sagen, wie es ausging.
  ///
  /// **Was der Server abgelehnt hat, nicht.** Bis 0.19 vergass jeder Tipp
  /// auch diese Ablehnungen, und jede solche Datei ging ganz noch einmal
  /// hoch – ein kaputtes Video bei jedem Tipp, mit [mobil] über Mobilfunk –,
  /// nur um wieder abgelehnt zu werden. Sie zählen im Bericht weiter als
  /// gescheitert („Details“ führt zur Sicherungsseite), und dort holt
  /// „Erneut versuchen“ ([versucheFehlerErneut]) sie zurück, wenn der Grund
  /// behoben ist.
  ///
  /// [mobil] sichert dieses eine Mal auch ohne WLAN.
  Future<Sicherungsantwort> sichereJetzt({bool mobil = false}) async {
    if (!einstellungen.an) return Sicherungsantwort.aus;
    if (_laeuft) {
      // Der Tipp gilt auch dem Lauf, der schon arbeitet (#707).
      unawaited(_weiter?.beginne());
      return Sicherungsantwort.laeuft;
    }
    if (zugriff != Zugriff.erlaubt && zugriff != Zugriff.teilweise) {
      zugriff = _zugriffAus(
        await PhotoManager.requestPermissionExtend(requestOption: _option),
      );
      notifyListeners();
      if (zugriff != Zugriff.erlaubt && zugriff != Zugriff.teilweise) {
        return Sicherungsantwort.keinZugriff;
      }
      _beobachte();
    }
    _stand.vergissVoruebergehendeFehler();
    final vorher = _stand.letzterLauf?.ende;
    await sichere(mobil: mobil, vomNutzer: true);
    return switch (wartet) {
      Wartegrund.wlan => Sicherungsantwort.wartetWlan,
      Wartegrund.netz => Sicherungsantwort.wartetNetz,
      Wartegrund.hintergrund => Sicherungsantwort.imHintergrund,
      Wartegrund.serverVoll => Sicherungsantwort.serverVoll,
      Wartegrund.kontingentVoll => Sicherungsantwort.kontingentVoll,
      Wartegrund.server => Sicherungsantwort.serverWeg,
      null when fehler != null => Sicherungsantwort.fehler,
      // Kein neuer Bericht: Es lief schon einer, der den Tipp mitnimmt.
      null when _stand.letzterLauf?.ende == vorher => Sicherungsantwort.laeuft,
      null => Sicherungsantwort.fertig,
    };
  }

  /// Zurück in der App: Hat der Nutzer den Zugriff inzwischen in den
  /// Einstellungen des Telefons geändert, gilt das gleich – auch bei
  /// ausgeschalteter Sicherung. Sonst blieb „Kein Zugriff auf die Fotos“
  /// stehen, bis jemand den Schalter noch einmal antippte; [sichere] fragt
  /// nur bei eingeschalteter Sicherung nach.
  Future<void> zurueckInDerApp() async {
    unawaited(_weiter?.zurueck());
    // Vielleicht in den Einstellungen des Systems erlaubt (#731).
    if (!benachrichtigungen) {
      benachrichtigungen = await benachrichtigungenErlaubt();
      if (benachrichtigungen && !_beendet) notifyListeners();
    }
    if (!einstellungen.an &&
        (zugriff == Zugriff.verweigert || zugriff == Zugriff.teilweise)) {
      try {
        final neu = _zugriffAus(
          await PhotoManager.getPermissionState(requestOption: _option),
        );
        if (neu != zugriff && !_beendet) {
          zugriff = neu;
          notifyListeners();
        }
      } on MissingPluginException {
        return; // in Tests ohne Telefon
      }
    }
    await sichere();
  }

  /// Ein Lauf, wenn die Sicherung an ist, der Zugriff erlaubt ist, das Netz
  /// passt und nicht schon einer läuft. [mobil] lässt „Nur im WLAN“ dieses
  /// eine Mal aus (siehe [sichereJetzt]).
  ///
  /// [vomNutzer]: Er hat ihn angestossen („Jetzt sichern“, Einschalten).
  /// Unter iOS läuft so ein Lauf auch ausserhalb der App weiter
  /// ([Weiterlaufen], #707) – das System erlaubt das nur auf einen Wunsch
  /// des Nutzers hin, nicht für jeden Lauf, den die App selbst beginnt.
  ///
  /// **Kommt ein Anstoss, während schon einer läuft** – eine neue Meldung
  /// der Fotomediathek, die Rückkehr in die App –, folgt danach gleich ein
  /// weiterer Lauf. Vorher fiel er weg: Der laufende kannte nur die Fotos
  /// von seinem Beginn, und wer drei Fotos nacheinander aus Nachrichten
  /// speicherte, fand das zweite und dritte erst nach dem nächsten Öffnen
  /// der App oder in der Nacht auf dem Server.
  Future<void> sichere({bool mobil = false, bool vomNutzer = false}) async {
    final e = einstellungen;
    if (_beendet || !e.an) return;
    unawaited(_ladeSofortbericht());
    if (_laeuft) {
      _nochmal = true;
      if (vomNutzer) unawaited(_weiter?.beginne());
      return;
    }
    if (zugriff != Zugriff.erlaubt && zugriff != Zugriff.teilweise) {
      // Android beendet die App nicht, wenn der Nutzer den Zugriff in den
      // Einstellungen erteilt; zurück in der App stand sonst weiter „kein
      // Zugriff“.
      try {
        zugriff = _zugriffAus(
          await PhotoManager.getPermissionState(requestOption: _option),
        );
      } on MissingPluginException {
        return; // in Tests ohne Telefon
      }
      if (zugriff != Zugriff.erlaubt && zugriff != Zugriff.teilweise) return;
      notifyListeners();
    }
    final netz = mobil ? e.mit(nurWlan: false) : e;
    if (!await _netzPasst(netz)) {
      wartet = e.nurWlan ? Wartegrund.wlan : Wartegrund.netz;
      notifyListeners();
      return;
    }
    _laeuft = true;
    _abbruch = false;
    wartet = null;
    fehler = null;
    notifyListeners();
    if (vomNutzer) unawaited(_weiter?.beginne());
    await _heimnetz?.pruefe();
    // WorkManager hält an, wenn das Netz nicht mehr passt, die offene App
    // nicht: Sie lud nach dem Verlassen des WLANs über Mobilfunk weiter.
    var netzWeg = false;
    Future<void> pruefeNetz() async {
      if (!await _netzPasst(netz)) netzWeg = true;
    }

    final netzwaechter = Timer.periodic(netzpruefung, (_) => pruefeNetz());
    final wechsel = beobachteNetz(netzwechsel, pruefeNetz);
    try {
      final beginn = DateTime.now();
      final bericht =
          await Sicherungslauf(
            rolle: _rolle(e.alben),
            verbindung: _verbindung,
            stand: _stand,
            wer: 'app',
          ).laufe(
            abbrechen: () => _abbruch || _beendet || netzWeg,
            meldung: _melde,
          );
      // Nur wenn wirklich nichts mehr fehlt (#531): Die Sofortsicherung
      // schickt danach nichts mehr, was vor [beginn] entstand.
      if (bericht.geschafft) unawaited(meldeGeschafft(beginn));
      wartet = switch (bericht.abbruch) {
        _ when netzWeg => e.nurWlan ? Wartegrund.wlan : Wartegrund.netz,
        Laufabbruch.serverVoll => Wartegrund.serverVoll,
        Laufabbruch.kontingentVoll => Wartegrund.kontingentVoll,
        // Fehlt das Netz des Telefons, liegt es nicht am Server.
        Laufabbruch.serverWeg when !await _netzPasst(netz) =>
          e.nurWlan ? Wartegrund.wlan : Wartegrund.netz,
        Laufabbruch.serverWeg => Wartegrund.server,
        null => null,
      };
    } on Gesperrt {
      wartet = Wartegrund.hintergrund;
      // Der Lauf im Hintergrund kennt nur die Fotos von seinem Beginn;
      // ist er fertig, nimmt dieser die übrigen mit.
      _nochmal = true;
      _nachAenderung?.cancel();
      _nachAenderung = Timer(const Duration(minutes: 1), sichere);
    } on Exception catch (f) {
      // Auch was der Lauf nicht kennt, etwa ein TLS-Fehler hinter einem
      // Anmeldeportal: Sonst sagte „Jetzt sichern“ gar nichts.
      fehler = f;
    } finally {
      netzwaechter.cancel();
      kuendigeNetz(wechsel);
      unawaited(_weiter?.ende());
      _laeuft = false;
      fortschritt = null;
      if (_beendet) {
        _schliesse();
      } else {
        notifyListeners();
        unawaited(zaehleUngesicherte());
        // Wartet der Server, bringt ein Lauf gleich danach nichts.
        if (_nochmal &&
            wartet != Wartegrund.hintergrund &&
            wartet != Wartegrund.serverVoll &&
            wartet != Wartegrund.kontingentVoll &&
            wartet != Wartegrund.server) {
          _nochmal = false;
          unawaited(sichere());
        }
      }
    }
  }

  /// Ein Anstoss kam, während ein Lauf arbeitete (siehe [sichere]).
  var _nochmal = false;

  void _melde(Fortschritt f) {
    fortschritt = f;
    _weiter?.melde(f);
    // Höchstens fünfmal je Sekunde neu zeichnen – die Stücke eines
    // Videos kommen schneller.
    final jetzt = DateTime.now();
    if (f.datei == null || jetzt.difference(_gemeldet).inMilliseconds > 200) {
      _gemeldet = jetzt;
      if (!_beendet) notifyListeners();
    }
  }

  /// Die App geht in den Hintergrund: unter Android an den
  /// Vordergrunddienst übergeben, wenn noch etwas offen ist; unter iOS
  /// weiterlaufen, solange das System es erlaubt (#707).
  Future<void> imHintergrund() async {
    if (!_laeuft) return;
    if (!Platform.isAndroid) {
      await _weiter?.verlassen();
      return;
    }
    _abbruch = true;
    await uebergib(einstellungen);
  }

  // Die Rückgabe des Plugins abfangen, nicht nur den Aufruf: Ein Fehler
  // im unbeobachteten Future (in Tests ohne Telefon: kein Plugin) fiel
  // sonst später irgendwo anders herunter.
  void _beobachte() {
    PhotoManager.addChangeCallback(_geaendert);
    unawaited(PhotoManager.startChangeNotify().then((_) {}, onError: (_) {}));
  }

  void _beobachteNicht() {
    PhotoManager.removeChangeCallback(_geaendert);
    unawaited(PhotoManager.stopChangeNotify().then((_) {}, onError: (_) {}));
  }

  /// Ein neues Foto: kurz warten (eine Serie kommt in Schüben), dann
  /// sichern.
  void _geaendert(MethodCall _) {
    _nachAenderung?.cancel();
    _nachAenderung = Timer(const Duration(seconds: 3), sichere);
  }

  /// Abmelden: nichts mehr im Hintergrund. War die Sicherung nie an, ist
  /// auch nichts eingeplant.
  Future<void> streicheAufgaben() async {
    if (!einstellungen.an) return;
    _abgemeldet = true;
    await _plane(const Sicherungseinstellungen());
  }

  @override
  void dispose() {
    _beendet = true;
    _abbruch = true;
    _nachAenderung?.cancel();
    if (einstellungen.an) {
      try {
        _beobachteNicht();
      } on MissingPluginException {
        // in Tests ohne Telefon
      }
    }
    // Ein laufender Lauf schreibt noch in den Stand; er schliesst ihn,
    // wenn er aufhört.
    if (!_laeuft) _schliesse();
    super.dispose();
  }

  void _schliesse() {
    _verbindung.schliesse();
    _stand.schliesse();
  }
}

enum Wartegrund {
  wlan,
  netz,
  hintergrund,

  /// Der Server hat keinen Platz mehr (#531).
  serverVoll,

  /// Das Konto hat seine Speichergrenze erreicht (#698).
  kontingentVoll,

  /// Der Server ist nicht zu erreichen oder nicht bereit (#531).
  server,
}

/// Wie „Jetzt sichern“ ausging (siehe [Sicherungsdienst.sichereJetzt]).
enum Sicherungsantwort {
  /// Gelaufen – wie weit, steht in [Sicherungsdienst.letzterLauf].
  fertig,

  /// Die Sicherung ist ausgeschaltet.
  aus,

  /// Die App darf die Fotos nicht lesen.
  keinZugriff,

  /// „Nur im WLAN“, und es gibt keines.
  wartetWlan,

  /// Gar kein Netz.
  wartetNetz,

  /// Ein Lauf im Hintergrund hält gerade die Sperre.
  imHintergrund,

  /// Der Server ist voll; der Lauf hörte auf (#531).
  serverVoll,

  /// Das Konto hat seine Grenze erreicht; der Lauf hörte auf (#698).
  kontingentVoll,

  /// Der Server war nicht zu erreichen oder nicht bereit (#531).
  serverWeg,

  /// Es lief schon einer.
  laeuft,

  /// Der Server hat abgebrochen (siehe [Sicherungsdienst.fehler]).
  fehler,
}
