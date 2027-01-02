import 'package:package_info_plus/package_info_plus.dart';
import 'package:abgleich_ui/fotokammer_dienst.dart';
import 'package:kern/abgleich/papierkorb.dart';
import 'package:kern/abgleich/fallschluessel.dart';
import 'lokal/fallschluesselablage.dart';
import 'app_sperre.dart';
import 'rituale/ritualkanal.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/dateibeschaffung.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/kalender.dart' show holeTermine;
import 'package:kern/services/herkunft.dart' show uebernommeneQuellen;
import 'package:kern/services/kalendertermine.dart' show Tagestitel, Termin;
import 'package:kern/abgleich/kachelumleitung.dart';
import 'package:kern/abgleich/sicherung.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/abgleich/zwischenspeicher.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/listengliederung.dart';
import 'package:kern/services/listenspalten.dart';
import 'package:kern/services/rasterstufen.dart';
import 'package:kern/services/sortierung.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/suchlauf.dart';
import 'package:kern/services/neuester_stand.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'abgabe/holen.dart' show raeumeAbgabenAuf;
import 'bilder.dart' show Kachelvorrat;
import 'gemeinsam.dart';
import 'kachelnetz.dart';
import 'offline_alben.dart';
import 'partnerfotos.dart';
import 'seiten/als_jpeg.dart' show raeumeJpegKopienAuf;
import 'seiten/erstelltes_video.dart' show raeumeErstellteVideosAuf;
import 'seiten/strecke.dart' show verwirfStrecke;
import 'sicherung/dienst.dart';
import 'sicherung/gedaechtnis.dart';
import 'sicherung/hintergrund.dart'
    show beobachteNetz, kuendigeNetz, netzwechselVomTelefon;
import 'sicherung/netz.dart';
import 'sicherung/photo_manager_rolle.dart';
import 'sprache.dart';

enum Sitzungszustand { laedt, abgemeldet, bereit, fehler }

/// Wie die App Videos über Mobilfunk abspielt (#726) – in den
/// Einstellungen gewählt, nur für dieses Telefon. Im WLAN gilt immer
/// [normal] (siehe [Sitzung.videosJetzt]).
enum VideosMobil {
  /// Die kleine Fassung des Servers: rund 720p mit 2 Mbit/s, eine Minute
  /// etwa 15 MB.
  sparsam,

  /// Das Original, nur ein schweres in der leichten Fassung des Servers
  /// (`istSchweresVideo`).
  normal,

  /// Immer das Original.
  original,
}

/// Die Verbindung des Telefons mit seinem Server und die Kopie der
/// Bibliothek darauf.
///
/// Das Telefon hält wie der verbundene Desktop eine Kopie der Bibliothek
/// (siehe `Abgleich` im Kern): Zeitleiste, Alben, Personen, Karte und die
/// Suche im Text laufen hier, ohne Netz und ohne Wartezeit. Bilder kommen
/// vom Server, wenn sie gebraucht werden, und bleiben dann hier liegen.
/// Änderungen (Favorit, Papierkorb, Album) gehen als Befehle zum Server,
/// auch nach einer Zeit ohne Verbindung.
class Sitzung extends ChangeNotifier {
  Sitzung({Future<Directory> Function()? ordner})
    : _ordner = ordner ?? vorgabeOrdner;

  final Future<Directory> Function() _ordner;

  /// Wo die Kopie liegt – auch die Hintergrundaufgabe der Sicherung
  /// findet sie dort.
  static Future<Directory> vorgabeOrdner() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'bibliothek'),
  );

  Sitzungszustand _zustand = Sitzungszustand.laedt;
  Sitzungszustand get zustand => _zustand;

  Verbindungsdatei? verbindung;
  late AppDatabase db;
  late StoragePaths paths;
  OfflineAlben? offlineAlben;
  Abgleich? abgleich;

  /// Die Fotokammer des Servers (#350); `null` ohne Verbindung.
  Fotokammerdienst? get fotokammer {
    final a = abgleich;
    if (a == null) return null;
    final k = _fotokammer;
    if (k != null && identical(k.verbindung, a.verbindung)) return k;
    return _fotokammer = Fotokammerdienst(
      a.verbindung,
      abgleichen: () async {
        try {
          await a.empfange();
        } on Object {
          // Der nächste Abgleich holt es nach.
        }
      },
    );
  }

  Fotokammerdienst? _fotokammer;

  /// Einmal je Verbindung: wie viele Fotos warten, und ob eine Erinnerung
  /// dran ist. [beende] setzt es zurück – nach dem Ummelden ist es eine
  /// andere Kammer.
  var _kammerGeprueft = false;
  final kammerErinnerung = ValueNotifier<({int anzahl, int tage})?>(null);

  Future<void> _pruefeKammer() async {
    final a = abgleich;
    final d = fotokammer;
    if (a == null || d == null) return;
    await d.aktualisiere();
    // Inzwischen abgemeldet oder an einem anderen Server: Die Zahl gehört
    // nicht mehr zu dieser Sitzung.
    if (!identical(abgleich, a)) return;
    kammerErinnerung.value = d.faelligeErinnerung();
  }

  /// Wie weit das Holen der Bibliothek beim Anmelden ist ([verbinde]):
  /// empfangene und gesamte Bytes und der wievielte Versuch. `null`, wenn
  /// gerade nichts geholt wird. Die Kopie ist schnell 100 MB gross; ohne
  /// Anzeige sah man minutenlang nur „Die Bibliothek kommt vom Server …“
  /// und wusste nicht, ob überhaupt etwas ankommt.
  final abzug =
      ValueNotifier<({int erhalten, int? gesamt, int versuch, int von})?>(null);

  /// Zählt hoch, wenn der Server Änderungen abgelehnt hat (#340): Sie sind
  /// dann hier schon zurückgedreht, und ohne Hinweis wären sie einfach weg.
  final neueFaelle = ValueNotifier<int>(0);

  /// Wie viele es beim letzten Mal waren.
  int letzteNeueFaelle = 0;
  Abgleichszustand? abgleichszustand;

  /// Die Sicherung der Kamerarolle (siehe `sicherung/`).
  Sicherungsdienst? sicherung;

  /// Der Weg zum Server im Heimnetz (#699) – für alle Verbindungen dieser
  /// Sitzung, auch die der Sicherung.
  Heimnetz? heimnetz;
  StreamSubscription<bool>? _heimnetzAbo;
  StreamSubscription<Object?>? _netzAbo;

  /// Woher die Sitzung von einem Netzwechsel erfährt – für Tests
  /// ersetzbar.
  @visibleForTesting
  static Stream<Object?> Function() netzwechsel = netzwechselVomTelefon;

  /// Ob die Anfragen gerade über das Heimnetz gehen; `null`, solange der
  /// Server keine Heimadresse meldet.
  bool? get imHeimnetz {
    final h = heimnetz;
    return h == null || h.heim == null ? null : h.imHeimnetz;
  }

  /// Fragt den Server nach seiner Heimadresse und merkt sie sich in der
  /// Verbindungsdatei und für Widget und Teilen (#699).
  Future<void> lerneHeimnetz() async {
    final a = abgleich;
    final h = heimnetz;
    final v = verbindung;
    if (a == null || h == null || v == null) return;
    try {
      if (!await h.lerne(a.verbindung)) return;
      if (!identical(abgleich, a)) return;
      verbindung = await v.mitHeimadresse(h.heim).schreibe(await _ordner());
      unawaited(Gemeinsam.setze(v.server, v.token, heim: h.heim));
      notifyListeners();
    } on Object catch (f) {
      // Kein Netz oder ein älterer Server: beim nächsten Mal.
      debugPrint('Heimadresse nicht gelernt: $f');
    }
  }

  /// Fotos von Partnern, die dieses Konto in seiner Zeitleiste sehen will
  /// (#299) – vom Server, nicht aus der Kopie.
  final partnerfotos = ValueNotifier<List<Partnerfoto>>(const []);
  String? _partnerstand;
  List<Partnerfoto> _allePartnerfotos = const [];

  /// Holt [partnerfotos] neu; ohne Netz bleibt, was da ist.
  ///
  /// Was dieses Konto schon in seine Bibliothek übernommen hat (#700),
  /// steht als eigenes Foto in der Zeitleiste und fällt hier heraus –
  /// auch, wenn sich die Liste des Partners nicht geändert hat.
  Future<void> ladePartnerfotos() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await holePartnerfotos(a.verbindung, bekannt: _partnerstand);
      if (!identical(abgleich, a)) return;
      _partnerstand = neu.stand;
      if (neu.fotos case final f?) _allePartnerfotos = f;
      partnerfotos.value = ohneUebernommene(
        _allePartnerfotos,
        await uebernommeneQuellen(a.db),
      );
    } on Object {
      // Kein Netz oder ein älterer Server.
    }
  }

  /// Die Namen der Tage aus dem Familienkalender (#763) – Termine mit
  /// Fotos vom Server, eigene und die von Partnern, die sie mitgeben.
  /// Eingerichtet werden die Kalender am Rechner oder im Browser.
  final tagestitel = ValueNotifier<Tagestitel>(Tagestitel.leer);
  List<Termin> _termine = const [];

  /// Holt die Termine neu; ohne Netz oder bei einem älteren Server bleibt,
  /// was da ist. Die Suche in der Kopie findet sie danach über den Titel.
  Future<void> ladeTermine() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await holeTermine(a.verbindung);
      if (!identical(abgleich, a) || listEquals(neu, _termine)) return;
      _termine = List.unmodifiable(neu);
      db.kalendertermine = _termine;
      tagestitel.value = Tagestitel(_termine);
    } on Object {
      // Kein Netz oder ein älterer Server.
    }
  }

  StreamSubscription<Abgleichszustand>? _abo;

  /// Löscht endgültig aus dem Papierkorb (#296) – [ids] oder ohne sie
  /// alles darin. Das macht der Server; die Kopie hier erfährt es über den
  /// Abgleich, der dabei auch die geholten Dateien wegräumt.
  Future<int> endgueltigLoeschen([List<String>? ids]) async {
    final a = abgleich;
    if (a == null) throw StateError('pv_nicht_verbunden');
    final n = await leereServerpapierkorb(a.verbindung, ids: ids);
    a.jetzt();
    return n;
  }

  /// Warum die Kopie nicht aufging ([Sitzungszustand.fehler]).
  String? startfehler;

  /// Öffnet die Kopie, wenn es eine gibt; sonst geht es zur Anmeldung.
  Future<void> starte() async {
    unawaited(raeumeJpegKopienAuf());
    unawaited(raeumeErstellteVideosAuf());
    final ordner = await _ordner();
    if (await ordner.exists()) unawaited(Gemeinsam.ohneBackup(ordner.path));
    final v = await Verbindungsdatei.lies(ordner);
    if (v == null ||
        !await File(p.join(ordner.path, 'library.sqlite')).exists()) {
      _setze(Sitzungszustand.abgemeldet);
      return;
    }
    try {
      await _oeffne(ordner, v);
    } catch (e) {
      // `main` ruft starte ohne `await` auf: Ohne diesen Zustand bliebe
      // der Ladekreis stehen, etwa vor einer Kopie, die eine neuere
      // Fassung der App schon aufgestuft hat (NeuereBibliothek).
      startfehler = '$e';
      _setze(Sitzungszustand.fehler);
    }
  }

  /// Nach einem [startfehler] noch einmal versuchen.
  Future<void> erneutStarten() async {
    startfehler = null;
    _setze(Sitzungszustand.laedt);
    await starte();
  }

  /// Nach der Anmeldung: holt die Bibliothek vom Server und öffnet sie.
  Future<void> verbinde({
    required Uri server,
    required String konto,
    required String geraet,
    required String token,
  }) async {
    final ordner = await _ordner();
    // Der Verlauf gehörte zur alten Kopie (#764).
    _zuletzt = null;
    if (await ordner.exists()) {
      await _bewahreSicherung(ordner);
      await ordner.delete(recursive: true);
    }
    await ordner.create(recursive: true);
    await Gemeinsam.ohneBackup(ordner.path);
    final s = Serververbindung(server, token);
    abzug.value = (erhalten: 0, gesamt: null, versuch: 1, von: 1);
    try {
      await Abgleich.holeAbzug(
        s,
        File(p.join(ordner.path, 'library.sqlite')),
        fortschritt: (erhalten, gesamt) {
          final vorher = abzug.value;
          // Je Viertelmegabyte, nicht je Stück: Sonst baute die Anzeige
          // für 100 MB über tausend Mal neu auf.
          if (vorher != null &&
              erhalten - vorher.erhalten < 256 * 1024 &&
              erhalten != gesamt) {
            return;
          }
          abzug.value = (
            erhalten: erhalten,
            gesamt: gesamt,
            versuch: vorher?.versuch ?? 1,
            von: vorher?.von ?? 1,
          );
        },
        neuerVersuch: (versuch, von) => abzug.value = (
          erhalten: 0,
          gesamt: null,
          versuch: versuch,
          von: von,
        ),
      );
    } finally {
      s.schliesse();
      abzug.value = null;
    }
    final v = Verbindungsdatei(
      server: server,
      konto: konto,
      geraet: geraet,
      token: token,
    );
    await v.schreibe(ordner);
    // Dasselbe Konto wie vor dem Abmelden: Die Sicherung macht dort weiter,
    // wo sie war, statt still aus zu sein (#431).
    try {
      Sicherungsgedaechtnis.neben(
        ordner,
      ).stelleWiederHer(ordner, server: server, konto: konto);
    } on Object catch (f) {
      debugPrint('Sicherungsstand nicht zurückgelegt: $f');
    }
    await _oeffne(ordner, v);
  }

  /// Hebt den Stand der Sicherung auf, bevor [ordner] gelöscht wird
  /// (siehe [Sicherungsgedaechtnis]). Darf das Abmelden nie aufhalten.
  Future<void> _bewahreSicherung(Directory ordner) async {
    try {
      final v = await Verbindungsdatei.lies(ordner);
      if (v == null) return;
      Sicherungsgedaechtnis.neben(
        ordner,
      ).bewahre(ordner, server: v.server, konto: v.konto);
    } on Object catch (f) {
      debugPrint('Sicherungsstand nicht aufgehoben: $f');
    }
  }

  Future<void> _oeffne(Directory ordner, Verbindungsdatei v) async {
    db = await AppDatabase.open(ordner);
    paths = await StoragePaths.oeffne(
      Directory(p.join(ordner.path, 'library')),
    );
    offlineAlben = await OfflineAlben.oeffne(
      File(p.join(ordner.path, 'offline_alben.json')),
    );
    final heim = heimnetz = Heimnetz(v.heimadresse);
    _heimnetzAbo = heim.wechsel.listen((_) => notifyListeners());
    // Bei jedem Netzwechsel zuerst die Heimadresse (#699).
    _netzAbo = beobachteNetz(netzwechsel, heim.pruefe);
    if (v.heimadresse != null) unawaited(heim.pruefe());
    final s = Serververbindung(v.server, v.token, heimnetz: heim);
    try {
      s.clientFassung = (await PackageInfo.fromPlatform()).version;
    } on Object {
      /* Alte oder nicht native Prüfumgebungen melden keine Fassung. */
    }

    final a = Abgleich(
      db,
      s,
      fallschluessel: await Fallschluessel.lade(
        db,
        Fallschluesselablage(
          Directory(p.join(ordner.path, 'private_schluessel')),
        ),
      ),
      ablage: paths,
    );
    await a.richteEin();
    richteMiniaturenvorratEin(Dateibeschaffung(paths, s)..binde());
    _abo = a.zustand.listen((z) {
      final vorher = abgleichszustand;
      abgleichszustand = z;
      sicherung?.meldeAbgleich(z);
      if (vorher != null && z.faelle > vorher.faelle) {
        letzteNeueFaelle = z.faelle - vorher.faelle;
        neueFaelle.value++;
      }
      if (z.erreichbar && !_kammerGeprueft) {
        _kammerGeprueft = true;
        unawaited(_pruefeKammer());
      }
      // Ob der Server die Kacheln holt (#180), bei jeder Rückkehr des
      // Servers neu: Wer offline gestartet ist, bliebe sonst bis zum Ende
      // des Prozesses ohne Karte (das Telefon holt sie nie selbst, #469),
      // und nach einem Wechsel auf einen älteren Server hielte es ihn für
      // fähig.
      // Antwortet der Server darauf mit einem Fehler, nicht bei jeder
      // weiteren Meldung gleich wieder, sondern höchstens einmal je Minute
      // (#382).
      final jetzt = DateTime.now();
      final faellig =
          _fassungVersucht == null ||
          jetzt.difference(_fassungVersucht!) >= const Duration(minutes: 1);
      if (z.erreichbar &&
          (vorher?.erreichbar == false || (!_fassungGeholt && faellig))) {
        _fassungVersucht = jetzt;
        unawaited(holeServerfassung());
      }
      if (vorher == null ||
          vorher.erreichbar != z.erreichbar ||
          vorher.ungeklaert != z.ungeklaert ||
          vorher.ausstehend != z.ausstehend ||
          vorher.faelle != z.faelle ||
          vorher.serverOhneKonfliktpruefung != z.serverOhneKonfliktpruefung ||
          vorher.abgemeldet != z.abgemeldet ||
          vorher.serverSchema != z.serverSchema) {
        notifyListeners();
      }
    });
    // Ging die App schon beim Öffnen in den Hintergrund, ruht der
    // Abgleich von Anfang an (siehe [ruheImHintergrund]).
    if (_imHintergrund) a.ruhe();
    a.starte();
    verbindung = v;
    abgleich = a;
    // Vor der Verbindung: Das Widget zeichnet danach gleich in ihr.
    _teileSprache(v.sprache);
    // Widget und Teilen-Erweiterung sprechen selbst mit dem Server.
    unawaited(Gemeinsam.setze(v.server, v.token, heim: v.heimadresse));
    final d = sicherung = Sicherungsdienst(
      ordner: ordner,
      server: v.server,
      token: v.token,
      kopie: db,
      heimnetz: heim,
    )..meldeAbgleich(abgleichszustand);
    _setze(Sitzungszustand.bereit);
    unawaited(d.starte());
    unawaited(pruefeServerspeicher());
    unawaited(pruefeServersicherung());
    unawaited(holeServerfassung());
    unawaited(ladePartnerfotos());
    unawaited(ladeTermine());
    _uhrZuletzt = DateTime.now();
    if (!_imHintergrund) _starteUhr();
    unawaited(pflegeOfflineUndZwischenspeicher());
    _ersteMiniaturen?.cancel();
    _ersteMiniaturen = Timer(miniaturenNachStart, () {
      _ersteMiniaturen = null;
      unawaited(fuelleMiniaturen());
    });
  }

  /// Wie lange der Vorrat der Miniaturen nach dem Öffnen wartet (#641) –
  /// für Tests ersetzbar.
  ///
  /// **Warum.** Gleich nach dem Öffnen laufen Zeitleiste, Abgleich und die
  /// Auflistung der Kamerarolle an. Der erste Lauf des Vorrats nach einem
  /// Start sieht jede Miniatur auf der Platte nach (siehe
  /// [Vorrat.imIsolatAb]) und holt, was fehlt; er konkurrierte mit allem
  /// davon um Rechenzeit und Akku, obwohl er nichts zeigt, was das Raster
  /// nicht ohnehin selbst holt, sobald es im Bild ist.
  Duration miniaturenNachStart = const Duration(seconds: 30);
  Timer? _ersteMiniaturen;

  /// Ob die App gerade nicht zu sehen ist (siehe [ruheImHintergrund]).
  bool _imHintergrund = false;

  /// Wann die 15-Minuten-Uhr zuletzt geschlagen hat (oder die Sitzung
  /// aufging).
  DateTime? _uhrZuletzt;

  /// Ob die 15-Minuten-Uhr läuft – für Prüfungen.
  @visibleForTesting
  bool get uhrLaeuft => _speicherUhr?.isActive ?? false;

  void _starteUhr() {
    _speicherUhr?.cancel();
    _speicherUhr = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _uhrSchlaegt(),
    );
  }

  void _uhrSchlaegt() {
    _uhrZuletzt = DateTime.now();
    unawaited(pruefeServerspeicher());
    unawaited(pruefeServersicherung());
    unawaited(pflegeOfflineUndZwischenspeicher());
    unawaited(fuelleMiniaturen());
    unawaited(ladePartnerfotos());
    unawaited(ladeTermine());
    unawaited(heimnetz?.pruefe());
  }

  /// Die App ist nicht mehr zu sehen (#437): Der Abgleich ruht – keine
  /// wartende Abfrage, die alle 25 s das Funkmodul weckt –, und die
  /// 15-Minuten-Uhr steht. Unter Android lief beides im Hintergrund
  /// weiter, solange der Prozess nicht eingefroren war, auch während jeder
  /// Sicherungsaufgabe. Gesendet wird weiter.
  void ruheImHintergrund() {
    _imHintergrund = true;
    abgleich?.ruhe();
    _speicherUhr?.cancel();
    _speicherUhr = null;
  }

  /// Wieder zu sehen: Der Abgleich fragt gleich, und was die Uhr in der
  /// Zwischenzeit versäumt hat, kommt sofort.
  void weckeInDerApp() {
    _imHintergrund = false;
    final a = abgleich;
    if (a == null) return;
    // Unterwegs kann sich das Netz geändert haben, ohne dass die
    // ruhende App davon erfuhr (#699).
    unawaited(heimnetz?.pruefe());
    a.wecke();
    if (_speicherUhr == null) {
      final zuletzt = _uhrZuletzt;
      if (zuletzt == null ||
          DateTime.now().difference(zuletzt) >= const Duration(minutes: 15)) {
        _uhrSchlaegt();
      }
      _starteUhr();
    }
  }

  /// Vorschauen und Originale, die das Telefon vom Server geholt hat.
  Zwischenspeicher get zwischenspeicher => Zwischenspeicher(paths);

  /// Die Grenze in MB; 0 heisst ohne Grenze.
  int get zwischenspeicherGrenzeMb =>
      verbindung?.zwischenspeicherMb ?? Zwischenspeicher.vorgabeMb;

  /// Hält den Zwischenspeicher unter seiner Grenze.
  Future<void> pflegeZwischenspeicher() async {
    final mb = zwischenspeicherGrenzeMb;
    if (mb <= 0 || abgleich == null) return;
    final behalten = await offlineAlben?.geschuetztePfade(db) ?? <String>{};
    await zwischenspeicher.begrenze(mb * 1024 * 1024, behalten: behalten);
  }

  Future<void>? _offlinePflege;

  /// Wie Videos über Mobilfunk spielen (#726), wie in den Einstellungen
  /// gewählt.
  VideosMobil get videosMobil =>
      VideosMobil.values.asNameMap()[verbindung?.videosMobil] ??
      VideosMobil.normal;

  Future<void> setzeVideosMobil(VideosMobil w) async {
    final v = verbindung;
    if (v == null || w == videosMobil) return;
    verbindung = v.mitVideosMobil(w == VideosMobil.normal ? null : w.name);
    await verbindung!.schreibe(await _ordner());
    notifyListeners();
  }

  /// Ob der Betrachter HDR-Fotos mit Gain Map hell zeigt (#669) – nur auf
  /// diesem Gerät; Vorgabe an.
  bool get hdrAnzeigen => verbindung?.hdrAnzeigen ?? true;

  Future<void> setzeHdrAnzeigen(bool an) async {
    final v = verbindung;
    if (v == null || an == hdrAnzeigen) return;
    verbindung = v.mitHdrAnzeigen(an);
    await verbindung!.schreibe(await _ordner());
    notifyListeners();
  }

  /// Wie ein Video gerade spielt: nach [videosMobil], im WLAN aber normal.
  /// Ein fremder Hotspot und ein WLAN im Datensparmodus zählen wie
  /// Mobilfunk ([imWlan]).
  Future<VideosMobil> videosJetzt() async {
    final w = videosMobil;
    if (w == VideosMobil.normal) return w;
    return await imWlan() ? VideosMobil.normal : w;
  }

  /// Ob das Telefon gerade im WLAN (oder über Ethernet) hängt – für Tests
  /// ersetzbar. Der Hotspot eines anderen Telefons und ein WLAN im
  /// Datensparmodus zählen nicht (#705, siehe [netzlageDesTelefons]).
  Future<bool> Function() imWlan = _imWlan;

  static Future<bool> _imWlan() async =>
      await netzlageDesTelefons() == Netzlage.frei;

  /// Ob die Pflege angeheftete Alben jetzt nachladen darf: nur im WLAN
  /// (#220). Die Pflege läuft alle 15 Minuten von selbst, und neue
  /// Aufnahmen eines Albums können Originale und Videos von Gigabytes sein –
  /// über Mobilfunk käme das ungefragt aufs Datenvolumen. Wer ein Album
  /// ausdrücklich anheftet, bekommt es sofort, auch unterwegs.
  Future<bool> darfOfflineNachladen() async =>
      (offlineAlben?.albumIds.isNotEmpty ?? false) && await imWlan();

  /// Lädt die Miniaturen und Gesichtsausschnitte, die noch fehlen (#539).
  ///
  /// **Warum.** Ohne Netz blieb die Zeitleiste grau: Der Vorrat, den der
  /// Rechner seit Langem füllt, lief am Telefon nie – es holte jede
  /// Miniatur erst, wenn sie im Bild erschien. Jetzt füllt er sich beim
  /// Öffnen und alle 15 Minuten, aber nur im WLAN und solange
  /// [miniaturenOffline] an ist; verlässt das Telefon das WLAN, hört der
  /// Lauf auf. Danach räumt er einmal am Tag Miniaturen gelöschter
  /// Aufnahmen weg.
  Future<void> fuelleMiniaturen() async {
    final vorrat = miniaturenvorrat;
    if (vorrat == null || !await _darfMiniaturenLaden()) return;
    try {
      final geholt = await vorrat.fuelle();
      if (geholt > 0) notifyListeners();
      final zuletzt = _miniaturenAufgeraeumt;
      final jetzt = DateTime.now();
      if (zuletzt == null ||
          jetzt.difference(zuletzt) > const Duration(days: 1)) {
        _miniaturenAufgeraeumt = jetzt;
        await raeumeMiniaturenAuf();
      }
    } on KeineVerbindung {
      // Beim nächsten Mal.
    } on Object catch (f) {
      debugPrint('Miniaturen: $f');
    }
  }

  /// Der Vorrat der Miniaturen dieser Sitzung (siehe [fuelleMiniaturen]).
  Vorrat? miniaturenvorrat;

  /// Richtet [miniaturenvorrat] für [beschaffung] ein.
  void richteMiniaturenvorratEin(Dateibeschaffung beschaffung) =>
      miniaturenvorrat = Vorrat(db, beschaffung, darf: _darfMiniaturenLaden);
  DateTime? _miniaturenAufgeraeumt;

  /// Ob das Telefon im WLAN alle Miniaturen vorhält – gerätebezogen, von
  /// Haus aus an.
  bool get miniaturenOffline => offlineAlben?.miniaturen ?? true;

  /// Weiss das Telefon nicht, wie es verbunden ist, lädt es nichts.
  Future<bool> _darfMiniaturenLaden() async {
    if (!miniaturenOffline || abgleich == null) return false;
    try {
      return await imWlan();
    } on Object {
      return false;
    }
  }

  /// Schaltet den Vorrat ein oder aus. Aus heisst: Miniaturen kommen
  /// wieder erst, wenn sie im Bild erscheinen; was schon da ist, bleibt,
  /// bis [entferneMiniaturen] es löscht.
  Future<void> setzeMiniaturenOffline(bool an) async {
    await offlineAlben?.setzeMiniaturen(an);
    notifyListeners();
    if (an) unawaited(fuelleMiniaturen());
  }

  /// Die Ordner des Vorrats.
  List<Directory> get _miniaturordner => [paths.thumbnailsDir, paths.facesDir];

  /// Wie viele Bytes Miniaturen und Gesichtsausschnitte belegen.
  Future<int> miniaturengroesse() async {
    var summe = 0;
    await for (final f in _miniaturdateien()) {
      try {
        summe += await f.length();
      } on FileSystemException {
        // Zwischen Auflisten und Messen gelöscht.
      }
    }
    return summe;
  }

  Stream<File> _miniaturdateien() async* {
    for (final o in _miniaturordner) {
      try {
        await for (final e in o.list(recursive: true, followLinks: false)) {
          if (e is File) yield e;
        }
      } on FileSystemException {
        // Den Ordner gibt es (noch) nicht.
      }
    }
  }

  /// Die Miniaturen und Ausschnitte, auf die die Kopie zeigt – relativ
  /// zur Bibliothek.
  Future<Set<String>> _gebrauchteMiniaturen() async => {
    for (final z
        in await db
            .customSelect(
              'SELECT thumbnail_relative_path AS p FROM assets '
              'WHERE thumbnail_relative_path IS NOT NULL '
              'UNION SELECT crop_relative_path FROM faces '
              'WHERE crop_relative_path IS NOT NULL '
              'UNION SELECT cover_face_crop_path FROM people '
              'WHERE cover_face_crop_path IS NOT NULL',
            )
            .get())
      _bibliothekspfad(z.read<String>('p')),
  };

  /// Eine ältere Kopie unter Windows kann noch `\\` tragen.
  static String _bibliothekspfad(String relativ) =>
      p.posix.normalize(relativ.replaceAll(r'\', '/'));

  /// Löscht Miniaturen und Ausschnitte, auf die nichts mehr zeigt – etwa
  /// von endgültig gelöschten Aufnahmen. Sie lagen bisher für immer da:
  /// Der Zwischenspeicher begrenzt nur Vorschauen und Originale. Was
  /// jünger als eine Stunde ist, bleibt – der Abgleich kann die Zeile dazu
  /// gerade erst schreiben. Gibt die frei gewordenen Bytes zurück.
  Future<int> raeumeMiniaturenAuf() async => _loescheMiniaturen(
    behalten: await _gebrauchteMiniaturen(),
    aelterAls: DateTime.now().subtract(const Duration(hours: 1)),
  );

  /// Löscht den ganzen Vorrat bis auf die Miniaturen angehefteter Alben.
  /// Was danach im Bild erscheint, kommt wieder vom Server.
  Future<int> entferneMiniaturen() async {
    final frei = await _loescheMiniaturen(
      behalten: {
        for (final x in await offlineAlben?.geschuetztePfade(db) ?? <String>{})
          _bibliothekspfad(x),
      },
    );
    notifyListeners();
    return frei;
  }

  Future<int> _loescheMiniaturen({
    required Set<String> behalten,
    DateTime? aelterAls,
  }) async {
    var frei = 0;
    final weg = <File>[];
    await for (final f in _miniaturdateien()) {
      final relativ = _bibliothekspfad(
        p.relative(f.path, from: paths.root.path),
      );
      if (!behalten.contains(relativ)) weg.add(f);
    }
    for (final f in weg) {
      try {
        final s = await f.stat();
        if (aelterAls != null && !s.modified.isBefore(aelterAls)) continue;
        await f.delete();
        frei += s.size;
      } on FileSystemException {
        // Schon fort.
      }
    }
    return frei;
  }

  /// Hält neue Aufnahmen angehefteter Alben nach und räumt erst danach den
  /// übrigen Cache auf. Ein zweiter Zeitgeber startet keinen parallelen Lauf.
  Future<void> pflegeOfflineUndZwischenspeicher() {
    final laufend = _offlinePflege;
    if (laufend != null) return laufend;
    final lauf = () async {
      try {
        if (await darfOfflineNachladen()) {
          await offlineAlben?.aktualisiere(db, paths, weiter: imWlan);
        }
      } catch (_) {
        // Ohne Server bleibt der bisherige Offline-Stand erhalten. Der
        // nächste Pflegegang versucht nur die noch fehlenden Dateien erneut.
      }
      await pflegeZwischenspeicher();
    }();
    _offlinePflege = lauf;
    return lauf.whenComplete(() {
      if (identical(_offlinePflege, lauf)) _offlinePflege = null;
    });
  }

  bool istAlbumOffline(String albumId) =>
      offlineAlben?.enthaelt(albumId) ?? false;

  /// Zählt jede Änderung der Offline-Alben hoch – damit die Albumseite den
  /// belegten Platz nur dann neu misst (#595).
  int get offlineStand => _offlineStand;
  var _offlineStand = 0;

  /// Ändert die gerätebezogene Offline-Auswahl. Beim Anheften bleibt die
  /// Absicht auch bei einem Verbindungsabbruch gespeichert; der nächste
  /// Pflegegang setzt das unvollständige Herunterladen fort.
  ///
  /// Geladen wird nur im WLAN, ausser mit [auchMobil] (#595): Die Seite
  /// fragt vorher und nennt die Grösse. Verlässt das Telefon das WLAN,
  /// hält das Laden an; der nächste Pflegegang im WLAN macht weiter.
  Future<int> setzeAlbumOffline(
    String albumId,
    bool offline, {
    bool auchMobil = false,
  }) async {
    final alben = offlineAlben;
    if (alben == null) throw StateError('pv_offline_alben_nicht_bereit');
    await alben.setze(albumId, offline);
    _offlineStand++;
    notifyListeners();
    if (!offline) {
      await pflegeZwischenspeicher();
      return 0;
    }
    final anzahl = await alben.holeAlbum(
      db,
      paths,
      albumId,
      weiter: auchMobil ? null : imWlan,
    );
    // Die Anzeige des belegten Platzes (AlbumSeite) rechnet neu.
    _offlineStand++;
    notifyListeners();
    await pflegeZwischenspeicher();
    return anzahl;
  }

  /// Merkt [albumId] als offline vor, ohne jetzt zu laden (#595): Der
  /// nächste Pflegegang im WLAN holt es.
  Future<void> merkeAlbumOffline(String albumId) async {
    final alben = offlineAlben;
    if (alben == null) throw StateError('pv_offline_alben_nicht_bereit');
    await alben.setze(albumId, true);
    _offlineStand++;
    notifyListeners();
  }

  /// Leert nur den entbehrlichen Cache; ausdrücklich angeheftete Alben
  /// bleiben auch bei diesem manuellen Schritt offline verfügbar.
  Future<int> leereZwischenspeicher() async {
    // Die Kacheln vom Server (#595) gehören dazu, ebenso erstellte Flug-
    // und Diashow-Videos (#640) und was die Auswahl an andere Apps gab
    // (#761): Sonst liessen sich deren Hunderte MB in der App nicht
    // freigeben.
    var frei = await raeumeErstellteVideosAuf() + await raeumeAbgabenAuf();
    final kacheln = Kachelvorrat.fuer(paths).ordner;
    try {
      await for (final e in kacheln.list(followLinks: false)) {
        if (e is File) {
          frei += await e.length();
          await e.delete();
        }
      }
    } on FileSystemException {
      // Nichts da oder gerade in Gebrauch.
    }
    return frei +
        await zwischenspeicher.leere(
          behalten: await offlineAlben?.geschuetztePfade(db) ?? <String>{},
        );
  }

  /// Setzt die Grenze (0 = ohne) und räumt gleich auf.
  Future<void> setzeZwischenspeicherGrenze(int mb) async {
    final v = verbindung;
    if (v == null) return;
    verbindung = v.mitZwischenspeicher(mb);
    await verbindung!.schreibe(await _ordner());
    notifyListeners();
    await pflegeZwischenspeicher();
  }

  /// Spalten des Rasters, mit zwei Fingern oder den Knöpfen der
  /// Ansichtsleiste einstellbar (2 bis 6).
  static const spaltenVorgabe = 4;
  int get rasterspalten =>
      verbindung?.rasterspalten ?? _spaltenHier ?? spaltenVorgabe;

  // Ohne Verbindungsdatei (in Tests) gilt die Wahl bis zum Ende.
  int? _spaltenHier;
  int? _sortierungHier;
  int? _formHier;
  bool _nurMonateHier = false;
  bool _listeHier = false;
  int? _gliederungHier;
  String? _spaltenwahlHier;

  Future<void> setzeRasterspalten(int n) async {
    if (n == rasterspalten) return;
    final v = verbindung;
    if (v == null) {
      _spaltenHier = n;
      notifyListeners();
      return;
    }
    verbindung = v.mitRasterspalten(n);
    notifyListeners();
    await verbindung!.schreibe(await _ordner());
  }

  /// Die Ansicht der Zeitleiste (Issue #194), wie am Rechner und im
  /// Browser: Reihenfolge, Form und ob nur nach Monaten gegliedert wird.
  /// Gilt für dieses Gerät.
  Rastersortierung get sortierung => rastersortierung(
    verbindung?.sortierung ?? _sortierungHier ?? rastersortierungVorgabe.index,
  );
  Zeitleistenform get form => zeitleisteForm(
    verbindung?.form ?? _formHier ?? zeitleisteFormVorgabe.index,
  );
  bool get nurMonate => verbindung?.nurMonate ?? _nurMonateHier;

  /// Liste statt Raster (Issue #195), wie am Rechner und im Browser.
  bool get alsListe => verbindung?.liste ?? _listeHier;
  ListenGruppierung get gliederung {
    final i = verbindung?.gliederung ?? _gliederungHier ?? 0;
    return i >= 0 && i < ListenGruppierung.values.length
        ? ListenGruppierung.values[i]
        : ListenGruppierung.monat;
  }

  Listenspaltenwahl get listenspalten =>
      Listenspaltenwahl.ausText(verbindung?.listenspalten ?? _spaltenwahlHier);

  Future<void> setzeAnsicht({
    Rastersortierung? sortierung,
    Zeitleistenform? form,
    bool? nurMonate,
    bool? alsListe,
    ListenGruppierung? gliederung,
    Listenspaltenwahl? listenspalten,
  }) async {
    final v = verbindung;
    if (v == null) {
      _sortierungHier = sortierung?.index ?? _sortierungHier;
      _formHier = form?.index ?? _formHier;
      _nurMonateHier = nurMonate ?? _nurMonateHier;
      _listeHier = alsListe ?? _listeHier;
      _gliederungHier = gliederung?.index ?? _gliederungHier;
      _spaltenwahlHier = listenspalten?.alsText() ?? _spaltenwahlHier;
      notifyListeners();
      return;
    }
    verbindung = v.mitAnsicht(
      sortierung: sortierung?.index,
      form: form?.index,
      nurMonate: nurMonate,
      liste: alsListe,
      gliederung: gliederung?.index,
      listenspalten: listenspalten?.alsText(),
    );
    notifyListeners();
    await verbindung!.schreibe(await _ordner());
  }

  /// Die Sprache der App, wie in den Einstellungen gewählt; `null` heisst:
  /// die des Telefons.
  String? get sprache => verbindung?.sprache;

  Future<void> setzeSprache(String? s) async {
    final v = verbindung;
    if (v == null || s == sprache) return;
    verbindung = v.mitSprache(s);
    await verbindung!.schreibe(await _ordner());
    _teileSprache(s);
    notifyListeners();
  }

  /// Die Wahl gilt auch ausserhalb der App (#733): für Benachrichtigungen
  /// aus diesem Prozess, Widget und Teilen (lib/sprache.dart).
  void _teileSprache(String? s) {
    Sprachregel.gewaehlt = s;
    unawaited(Gemeinsam.setzeSprache(s));
  }

  /// Die App-Sperre dieses Geräts (#376); `null` in Tests ohne sie.
  AppSperre? appSperre;

  /// Wie viele Gastansichten gerade offen sind (#696); der Gastrahmen
  /// zählt sich selbst. Solange eine offen ist, legt die App nichts
  /// darüber: kein Foto aus dem Widget, keinen Hinweis unten, der zur
  /// Fotokammer oder zu den Abgleichsfällen führt. Sie liegen alle auf
  /// demselben Navigator, und darüber wären Leiste, Infoblatt, Teilen und
  /// Löschen wieder erreichbar.
  final gastansichten = ValueNotifier<int>(0);

  bool get inGastansicht => gastansichten.value > 0;

  // ---- Zuletzt angesehen und geteilt (#764) ----

  /// Was dieses Telefon angesehen und geteilt hat – in `zuletzt.json`
  /// neben der Kopie der Bibliothek, die nicht ins Geräte-Backup geht und
  /// nicht abgeglichen wird. Abmelden und eine neue Anmeldung löschen den
  /// Ordner und damit auch den Verlauf.
  Future<Zuletztablage> zuletzt() {
    final da = _zuletzt;
    if (da != null) return da;
    final neu = _zuletzt = () async {
      final a = Zuletztablage(
        File(p.join((await _ordner()).path, 'zuletzt.json')),
      );
      await a.lade();
      return a;
    }();
    // Ein Fehler (kein Ordner) wird nicht festgehalten.
    unawaited(
      neu.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_zuletzt, neu)) _zuletzt = null;
        },
      ),
    );
    return neu;
  }

  Future<Zuletztablage>? _zuletzt;

  /// Was der Server als geteilt meldet, je Verbindung.
  Serverteilungen? _teilungen;
  Serververbindung? _teilungenVon;

  /// [id] stand lange genug im Betrachter ([zuletztAngesehenAb]). Nicht in
  /// der Gastansicht (#696): Was ein Gast ansieht, gehört nicht in den
  /// Verlauf des Besitzers.
  Future<void> merkeAngesehen(String id) async {
    if (inGastansicht) return;
    try {
      await (await zuletzt()).merkeAngesehen(id);
    } on Object catch (f) {
      debugPrint('Zuletzt angesehen: $f');
    }
  }

  /// [ids] gingen über das Teilen-Blatt hinaus.
  Future<void> merkeGeteilt(Iterable<String> ids) async {
    if (inGastansicht) return;
    try {
      await (await zuletzt()).merkeGeteilt(ids);
    } on Object catch (f) {
      debugPrint('Zuletzt geteilt: $f');
    }
  }

  /// Die Liste [art], neu, wenn sich die Bibliothek oder der Verlauf
  /// ändert; „geteilt“ mit den eigenen Links und Albumteilungen vom Server.
  Stream<List<AssetData>> zuletztStrom(Zuletztart art) async* {
    final a = await zuletzt();
    yield* neuesterStand(
      aenderungen: db.zuletztAenderungen(a),
      fenster: const Duration(seconds: 2),
      laden: (_) => ladeZuletzt(
        db,
        art,
        ablage: a,
        vomServer: art == Zuletztart.geteilt ? _vomServer() : null,
      ),
    );
  }

  Future<List<Verlaufseintrag>> Function()? _vomServer() {
    final v = abgleich?.verbindung;
    if (v == null) return null;
    if (!identical(v, _teilungenVon)) {
      _teilungenVon = v;
      _teilungen = Serverteilungen(() => v.hole('api/v1/zuletzt/geteilt'));
    }
    return _teilungen!.eintraege;
  }

  /// Welche Fassung der Server ist (`/api/v1/zustand`), für die Kontoseite.
  String? serverfassung;

  /// Ob der Server die Kartenkacheln holt und vorhält (#180) – aus
  /// demselben `/api/v1/zustand`. Ein Server bis 3.66 kann es nicht, einer
  /// mit abgeschalteten Karten ebenso; dann bleibt die Karte leer, bis auf
  /// das, was schon auf dem Telefon liegt, und sagt das (#469).
  bool kartenUeberServer = false;

  /// Ob der Server den Befehl kennt, der die Bildbeschreibungen auf
  /// Deutsch einschaltet (#520) – erst ab der Fassung danach. Bis dahin
  /// zeigen die Einstellungen den Schalter nicht.
  bool beschreibungenUebersetzenMoeglich = false;

  /// Ob der Server die Jahrescollage „12 Monate“ zeichnet (#687) – er
  /// meldet das als `funktionen.jahresrueckblick`. Ein älterer kennt die
  /// Vorlage nicht; dann bietet der Jahresrückblick sie nicht an.
  bool jahrescollageMoeglich = false;

  /// Ob der Server „JPEG – volle Grösse“ eines entwickelten Fotos aus dem
  /// Original rechnet (#793, `funktionen.entwicklungVoll`). Ein älterer
  /// schickt die gespeicherte Entwicklung mit höchstens 4096 px; dann sagt
  /// die Auswahl der Grösse das.
  bool entwicklungVollMoeglich = false;

  http.Client? _kachelnetz;

  /// Über diesen Client holen Karte und Landschaft ihre Kacheln – **nur**
  /// beim Server, sobald er es kann ([kartenUeberServer]), nie beim
  /// Anbieter (siehe [handyKachelnetz]). Einer für die ganze Sitzung – die
  /// Karte baut ihre Schicht bei jedem Zoomen neu, und ein eigener Client
  /// je Schicht bliebe jedes Mal offen liegen.
  http.Client get kachelnetz => _kachelnetz ??= handyKachelnetz(
    server: () => kartenUeberServer ? abgleich?.verbindung : null,
  );

  /// Ob [holeServerfassung] seit dem Öffnen einmal durchkam.
  var _fassungGeholt = false;
  DateTime? _fassungVersucht;
  Future<void>? _fassungLauf;

  /// Fragt den Server nach Fassung und Fähigkeiten. Läuft schon eine
  /// Abfrage, wartet der Aufruf auf diese, statt eine zweite zu starten.
  Future<void> holeServerfassung() {
    final laufend = _fassungLauf;
    if (laufend != null) return laufend;
    late final Future<void> lauf;
    // Nur die eigene Abfrage austragen: Nach dem Abmelden kann schon eine
    // neue laufen (#382).
    lauf = _holeServerfassung().whenComplete(() {
      if (identical(_fassungLauf, lauf)) _fassungLauf = null;
    });
    return _fassungLauf = lauf;
  }

  Future<void> _holeServerfassung() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final z = await a.verbindung.hole('api/v1/zustand');
      // Inzwischen abgemeldet oder an einem anderen Server: Die Antwort
      // gehört nicht mehr zu dieser Sitzung (#382).
      if (!identical(abgleich, a)) return;
      final f = z['fassung'] as String?;
      final c = z['commit'] as String?;
      serverfassung = f == null
          ? null
          : (c == null || c.isEmpty ? f : '$f ($c)');
      kartenUeberServer = serverLiefertKacheln(z);
      final funktionen = z['funktionen'] as Map?;
      beschreibungenUebersetzenMoeglich =
          funktionen?['beschreibungenUebersetzen'] != null;
      jahrescollageMoeglich = funktionen?['jahresrueckblick'] != null;
      entwicklungVollMoeglich = funktionen?['entwicklungVoll'] != null;
      _fassungGeholt = true;
      unawaited(lerneHeimnetz());
      notifyListeners();
    } on KeineVerbindung {
      // Beim nächsten Mal.
    } on Serverfehler {
      // Ebenso.
    }
  }

  /// Die Sicherung des Servers – nur für Verwalter, sonst `null`.
  Serversicherungsstand? serversicherung;

  Future<void> pruefeServersicherung() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await Serversicherungsstand.hole(a.verbindung);
      final vorher = serversicherung;
      serversicherung = neu;
      if (vorher?.stufe != neu?.stufe ||
          vorher?.ende != neu?.ende ||
          vorher?.laeuft != neu?.laeuft ||
          vorher?.letzterErfolg != neu?.letzterErfolg) {
        notifyListeners();
      }
    } on KeineVerbindung {
      // Beim nächsten Mal.
    } on Serverfehler {
      // Ebenso.
    }
  }

  /// Wie es um den Speicher des Servers steht (siehe dort
  /// `Speicherwaechter`); `null`, solange unbekannt.
  Serverspeicher? serverspeicher;
  Timer? _speicherUhr;

  Future<void> pruefeServerspeicher() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await Serverspeicher.hole(a.verbindung);
      final vorher = serverspeicher;
      serverspeicher = neu;
      if (Serverspeicher.anders(vorher, neu)) notifyListeners();
    } on KeineVerbindung {
      // Dann beim nächsten Mal.
    } on Serverfehler {
      // Ebenso.
    }
  }

  /// Das System meldet Speicherdruck (#539): den Vorrat der Bildvektoren
  /// freigeben, den Ähnlichkeit, Duplikate und Suchen mit Kriterien, die
  /// der Server nicht kennt, noch im Speicher halten. Wer ihn wieder
  /// braucht, lädt ihn neu – sonst gab er ihn erst nach drei Minuten Ruhe
  /// frei, und bis dahin konnte iOS die App beenden.
  void gibSpeicherFrei() {
    if (abgleich != null) db.einbettungsvorratLeeren();
  }

  /// Die Suche nach Bildinhalt auf dem Server (#539): Er bettet [text] ein
  /// und rechnet die Rangfolge unter [filter] – zurück kommen die besten
  /// Kennungen, die beste zuerst. `null`, wenn er dafür kein Modell hat.
  ///
  /// **Warum.** Vorher holte das Telefon nur den Suchvektor ([textvektor])
  /// und rechnete die Rangfolge selbst – mit allen Bildvektoren im
  /// Speicher der Oberfläche: 97 MB bei 50.000 Fotos, und die Rechnung
  /// hielt das Bild an. Den Server brauchte es ohnehin.
  Future<List<String>?> inhaltssuche(String text, Suchfilter filter) async {
    final anfrage = Uri(
      queryParameters: {
        'text': text,
        'modus': 'inhalt',
        // Die Zeilen hat das Telefon selbst; es braucht nur die Kennungen.
        'anzahl': '1',
        ...filter.alsParameter,
      },
    ).query;
    try {
      final a = await abgleich!.verbindung.hole('api/v1/suche?$anfrage');
      final kennungen = a['kennungen'];
      if (kennungen is! List) {
        throw Serverfehler(200, 'Antwort ohne Kennungen');
      }
      return [for (final k in kennungen) '$k'];
    } on Serverfehler catch (f) {
      if (f.status == 404) return null;
      rethrow;
    }
  }

  /// Den Text einer Bildsuche vom Server einbetten lassen (siehe dort
  /// `Suchapi`). `null`, wenn der Server dafür kein Modell hat.
  ///
  /// Nur noch für Suchen mit Kriterien, die der Server nicht kennt (siehe
  /// [Suchfilter.ausKriterien]) – sonst [inhaltssuche].
  Future<Float32List?> textvektor(String text) async {
    try {
      final a = await abgleich!.verbindung.schicke('api/v1/suche/text', {
        'text': text,
      });
      return Float32List.fromList([
        for (final w in (a['vektor']! as List)) (w as num).toDouble(),
      ]);
    } on Serverfehler catch (f) {
      if (f.status == 404) return null;
      rethrow;
    }
  }

  /// Gleicht sofort ab – für „nach unten ziehen“.
  Future<void> gleicheAb() async {
    final a = abgleich;
    if (a == null) return;
    await a.sende();
    await a.empfange();
    // Nicht darauf warten: Die Liste kann lang sein.
    unawaited(ladePartnerfotos());
  }

  /// Meldet das Telefon beim Server ab und löscht die Kopie samt aller
  /// geladenen Bilder. Auf dem Server bleibt alles, wie es ist. Was die
  /// Sicherung schon erledigt hat und wie sie eingestellt ist, bleibt für
  /// die nächste Anmeldung bei demselben Konto (#431).
  Future<void> abmelden() async {
    // Zuerst die Strecke (#619): Das Handy hört sofort auf zu orten, und
    // die Aufzeichnung schreibt nicht mehr in die Kopie, die gleich
    // gelöscht wird.
    try {
      await verwirfStrecke();
    } on Object catch (f) {
      debugPrint('Strecke beim Abmelden: $f');
    }
    final a = abgleich;
    if (a != null) {
      try {
        await a.verbindung.schicke('api/v1/abmelden', const {});
      } catch (_) {
        // Ohne Verbindung abgemeldet: Das Token gilt dort weiter, bis es
        // auf einem anderen Gerät oder auf dem Server abgemeldet wird.
      }
      await sicherung?.streicheAufgaben();
      await beende();
    }
    verbindung = null;
    abgleichszustand = null;
    await Gemeinsam.loesche();
    _teileSprache(null);
    // Die Erinnerungen der Rituale gehören zum alten Konto (#725).
    await Ritualkanal.plane(const []).catchError((Object _) {});
    // Kopien zum Teilen und aus der Fotomediathek gehören zum alten Konto
    // (#437), die erstellten Videos mit seinen Fotos und Routen auch
    // (#640), ebenso, was die Auswahl an andere Apps gab (#761).
    await raeumeJpegKopienAuf();
    await raeumeErstellteVideosAuf();
    await raeumeAbgabenAuf();
    try {
      await PhotoManagerRolle().aufraeumen();
    } on Object {
      // Ohne Telefon (Tests) oder ohne Plugin: nichts zu räumen.
    }
    final ordner = await _ordner();
    _zuletzt = null;
    if (await ordner.exists()) {
      await _bewahreSicherung(ordner);
      await ordner.delete(recursive: true);
    }
    _setze(Sitzungszustand.abgemeldet);
  }

  void _setze(Sitzungszustand z) {
    _zustand = z;
    notifyListeners();
  }

  /// Hält den Abgleich an und schliesst die Kopie; die Verbindung bleibt
  /// bestehen, `starte` öffnet sie wieder.
  Future<void> beende() async {
    final a = abgleich;
    if (a == null) return;
    abgleich = null;
    kartenUeberServer = false;
    beschreibungenUebersetzenMoeglich = false;
    jahrescollageMoeglich = false;
    entwicklungVollMoeglich = false;
    // Fassung und Fotokammer gehören zum Server dieser Sitzung (#454):
    // Nach dem Ummelden stand sonst die Fassung des alten auf der
    // Kontoseite, und die Kammer des neuen wurde nie gezählt.
    serverfassung = null;
    _kammerGeprueft = false;
    _fotokammer = null;
    kammerErinnerung.value = null;
    _fassungGeholt = false;
    _fassungVersucht = null;
    // Die neue Sitzung wartet nicht auf die Abfrage der alten (#382).
    _fassungLauf = null;
    partnerfotos.value = const [];
    _allePartnerfotos = const [];
    _partnerstand = null;
    // Die Termine gehören zum Konto dieser Sitzung.
    _termine = const [];
    tagestitel.value = Tagestitel.leer;
    _speicherUhr?.cancel();
    _speicherUhr = null;
    _ersteMiniaturen?.cancel();
    _ersteMiniaturen = null;
    serverspeicher = null;
    serversicherung = null;
    sicherung?.dispose();
    sicherung = null;
    miniaturenvorrat = null;
    await _abo?.cancel();
    kuendigeNetz(_netzAbo);
    _netzAbo = null;
    await _heimnetzAbo?.cancel();
    _heimnetzAbo = null;
    await a.beende();
    a.verbindung.schliesse();
    heimnetz?.schliesse();
    heimnetz = null;
    await db.close();
  }

  @override
  void dispose() {
    unawaited(beende());
    _kachelnetz?.close();
    super.dispose();
  }
}
