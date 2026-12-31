import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';

import 'kamerarolle.dart';
import 'sicherungsmeldung.dart';
import 'stand.dart';
import 'tempo.dart';

/// Ein Durchgang der Sicherung: was in der Kamerarolle noch nicht sicher
/// ist, zum Server.
///
/// Je Gruppe von Einträgen: Dateien bereitstellen, Prüfsummen rechnen, den
/// Server fragen, was er davon schon hat (`POST /api/v1/pruefsummen`), und
/// nur den Rest hochladen. Nach einem Umzug vom Rechner liegt meist das
/// meiste schon dort; Lesen kostet am Telefon Sekunden, Hochladen Stunden.
///
/// Ein abgebrochener Upload geht beim nächsten Lauf an der Stelle weiter,
/// die der Server hat (der Ort steht im [Sicherungsstand]). Ohne Netz endet
/// der Lauf; das ist kein Fehler des Eintrags.
///
/// **Ist der Server voll oder gerade nicht bereit, hört der Lauf auf
/// (#531).** Vorher galt jede Antwort ausser 415 als Fehlschlag der
/// einen Datei: Mit 507 (Speicher voll), 429 oder 502–504 stellte der Lauf
/// so die ganze Kamerarolle bereit – unter iOS samt Downloads aus iCloud –,
/// rechnete alle Prüfsummen, zählte bei jedem Foto einen Fehlschlag (nach
/// dreien zwölf Stunden Pause) und meldete der Sofortsicherung trotzdem
/// „geschafft“; die verwarf darauf ihre Warteschlange. Jetzt fragt der Lauf vor dem ersten Bereitstellen
/// nach dem Speicher des Servers, wiederholt 429 und 502–504 wie
/// `ladeBeharrlich` am Rechner (mit `Retry-After`) und hört danach auf,
/// ohne einem Eintrag etwas anzulasten. Warum, steht im [Laufbericht]
/// ([Laufabbruch]).
class Sicherungslauf {
  Sicherungslauf({
    required this.rolle,
    required this.verbindung,
    required this.stand,
    required this.wer,
    this.stueck = 32 * 1024 * 1024,
    this.gruppe = 20,
    this.gruppeBytes = 256 * 1024 * 1024,
    this.nurLokal = false,
    this.bereitstellFrist = const Duration(minutes: 10),
    this.stillstand = const Duration(minutes: 30),
    @visibleForTesting this.pruefTakt = const Duration(seconds: 1),
    @visibleForTesting this.wiederholung = TusHochladen.wiederholungsabstaende,
    this.laengstesWarten = const Duration(minutes: 2),
    @visibleForTesting this.uhr,
  });

  final Kamerarolle rolle;
  final Serververbindung verbindung;
  final Sicherungsstand stand;

  /// Wer läuft (`app`, `hintergrund`) – für die Sperre.
  final String wer;

  /// Grösse der Stücke beim Hochladen (siehe [TusHochladen]): die
  /// grösste. Bei langsamem Upload werden sie kleiner (#708).
  final int stueck;

  /// Eins für den ganzen Lauf: Die Grösse der Stücke, die es an der
  /// Geschwindigkeit misst, gilt so auch für die nächste Datei.
  late final _tus = TusHochladen(verbindung, stueck: stueck);

  /// Wie viele Einträge auf einmal geprüft werden …
  final int gruppe;

  /// … und wie viel Platz ihre Dateien dabei höchstens belegen. Android
  /// und iOS stellen jedes Original als Kopie im Zwischenspeicher bereit;
  /// zwanzig Videos zu je zwei Gigabyte lägen sonst gleichzeitig dort.
  final int gruppeBytes;

  /// Nur, was schon auf dem Telefon liegt ([Rolleneintrag.lokal]); der Rest
  /// bleibt offen, ohne als Fehlschlag zu zählen. Für die kurze
  /// Auffrischung unter iOS: Ein Download aus iCloud passt nicht in ihre
  /// halbe Minute.
  final bool nurLokal;

  /// So lange darf das Bereitstellen eines Eintrags ohne Fortschritt
  /// dauern; danach gilt er als gescheitert, und es geht mit dem nächsten
  /// weiter (wie bei den Bildern einer Serie).
  final Duration bereitstellFrist;

  /// Geht es so lange gar nicht voran, verlängert der Lauf seine Sperre
  /// nicht mehr und hört auf: Ein anderer Lauf soll nicht für immer
  /// warten. Der letzte Riegel – Bereitstellen ([bereitstellFrist]) und
  /// jedes Stück beim Hochladen haben eigene Fristen.
  final Duration stillstand;

  /// Wie oft das Warten auf das Bereitstellen nachsieht, ob es aufhören
  /// soll.
  final Duration pruefTakt;

  /// Wie lange vor dem ersten, zweiten … neuen Versuch gewartet wird, wenn
  /// der Server gerade nicht kann (429, 502–504) – wie `ladeBeharrlich`
  /// am Rechner. Danach hört der Lauf auf ([Laufabbruch.serverWeg]).
  final List<Duration> wiederholung;

  /// Verlangt der Server mit `Retry-After` länger als das, wartet der Lauf
  /// nicht, sondern hört auf; der nächste Lauf versucht es wieder.
  final Duration laengstesWarten;

  /// Die Uhr für die Geschwindigkeit im [Fortschritt] (für Tests).
  final DateTime Function()? uhr;

  /// Seit wann die Sperre beim Hochladen zuletzt verlängert wurde.
  final _gesperrt = Stopwatch()..start();

  /// Wann es zuletzt voranging (siehe [stillstand]).
  DateTime _voran = DateTime.now();
  void _geht() => _voran = DateTime.now();

  /// Läuft, bis alles sicher ist, [abbrechen] ja sagt oder das Netz fehlt.
  /// Wirft [Gesperrt], wenn schon ein anderer Lauf arbeitet.
  Future<Laufbericht> laufe({
    bool Function()? abbrechen,
    void Function(Fortschritt)? meldung,
  }) async {
    if (!stand.sperre(wer)) throw const Gesperrt();
    _geht();
    // Ein Stück über langsames Netz oder ein Original aus iCloud kann länger
    // dauern als die Sperre gilt. Ohne diesen Takt übernahm der andere Lauf
    // sie, und beide arbeiteten am selben Upload. Verlängert wird aber nur,
    // solange es vorangeht (#437): Hing ein Download, hielt der Takt die
    // Sperre für immer, und jeder andere Lauf endete mit [Gesperrt].
    var verloren = false;
    final puls = Timer.periodic(const Duration(seconds: 30), (_) {
      if (DateTime.now().difference(_voran) > stillstand ||
          !stand.sperre(wer)) {
        verloren = true;
      }
    });
    bool halt() => verloren || (abbrechen?.call() ?? false);
    var hochgeladen = 0, vorhanden = 0, fehlgeschlagen = 0, abgelehnt = 0;
    var gesamt = 0, sicher = 0;
    var vollstaendig = false;
    Laufabbruch? abbruch;
    var offen = <Rolleneintrag>[];
    final tempo = Uploadtempo(uhr: uhr);
    void melde({String? datei, int? bytes, int? von, double? vorbereitet}) {
      if (meldung == null) return;
      if (datei != null && bytes != null) tempo.melde(datei, bytes);
      meldung(
        Fortschritt(
          gesamt: gesamt,
          sicher: sicher,
          hochgeladen: hochgeladen,
          vorhanden: vorhanden,
          fehlgeschlagen: fehlgeschlagen,
          datei: datei,
          bytes: bytes,
          von: von,
          tempo: datei == null ? null : tempo.bytesJeSekunde,
          vorbereitet: vorbereitet,
        ),
      );
    }

    try {
      final e = stand.einstellungen;
      final eintraege = await rolle.eintraege(videos: e.videos);
      final bekannt = stand.bekannt();
      final mitFassung = stand.videofassungErledigt();
      for (final x in eintraege) {
        final ms = x.geaendert.millisecondsSinceEpoch;
        final damals = bekannt.erledigt[x.id];
        // Eine Zeitlupe, gesichert ohne die Fassung, die Fotos abspielt
        // (#750): Bis 3.90 ging nur ihr Clip zum Server, und sie lief dort
        // in Echtzeit. Sie kommt noch einmal dran; den Clip hat der Server
        // schon, er geht nicht wieder hoch. Nicht in einer kurzen
        // Auffrischung (#768): Das Rendern passt nicht in ihre Sekunden.
        final nachholen =
            damals != null &&
            x.zeitlupe &&
            !nurLokal &&
            !mitFassung.contains(x.id) &&
            await _nimmtVideofassungen();
        if (nachholen && damals == ms) {
          _nurFassung.add(x.id);
          if (stand.gesichert(x.id)?.pruefsumme case final clip?) {
            _clip[x.id] = clip;
          }
        }
        if (damals == ms && !nachholen) {
          sicher++;
        } else if (damals != null &&
            !nachholen &&
            await _nurAngabenGeaendert(x)) {
          if (await _nachtragen(x)) {
            sicher++;
          } else {
            offen.add(x);
          }
        } else if (bekannt.abgelehnt[x.id] == ms) {
          fehlgeschlagen++;
          abgelehnt++;
        } else if (bekannt.pausiert.contains(x.id)) {
          fehlgeschlagen++;
        } else {
          offen.add(x);
        }
      }
      gesamt = eintraege.length;
      melde();

      // Bevor eine einzige Datei bereitsteht (#531): Ist der Server voll
      // oder nicht zu erreichen, kostete jede weitere nur Zeit, Akku und
      // unter iOS Downloads aus iCloud.
      if (offen.isNotEmpty && !halt()) await _pruefeServer();

      var i = 0;
      while (i < offen.length) {
        if (halt() || !stand.sperre(wer)) break;
        final bereit = <Rolleneintrag, List<(Rollendatei, String)>>{};
        final ergebnis = <String, _Erfolg>{};
        var bytes = 0;
        try {
          while (i < offen.length &&
              bereit.length + ergebnis.length < gruppe &&
              bytes < gruppeBytes) {
            // Vor jedem Eintrag, nicht erst vor der Gruppe (#437): Bis zu
            // zwanzig Einträge bereitzustellen kann Minuten dauern, und
            // „Aus“, der Verlust des WLANs oder die Frist der Aufgabe
            // griffen erst danach.
            if (halt()) throw const Abgebrochen();
            _halteSperre();
            final x = offen[i++];
            if (nurLokal &&
                (!await (x.lokal?.call() ?? Future.value(true)) ||
                    !await _ohneFassungSicher(x))) {
              continue;
            }
            final d = await _bereitstellen(
              x,
              ergebnis,
              halt,
              vorbereitet: (anteil) => melde(vorbereitet: anteil),
            );
            _geht();
            if (d == null) continue;
            bereit[x] = d;
            for (final (f, _) in d) {
              bytes += await f.datei.length();
            }
          }
          await _sichere(bereit, ergebnis, abbrechen: halt, melde: melde);
        } finally {
          // Auch wenn der Lauf mitten in der Gruppe endet (#531): Was bis
          // dahin sicher ist, gehört in den Bericht.
          for (final r in ergebnis.values) {
            switch (r) {
              case _Erfolg.hochgeladen:
                hochgeladen++;
                sicher++;
              case _Erfolg.vorhanden:
                vorhanden++;
                sicher++;
              case _Erfolg.fehlgeschlagen:
                fehlgeschlagen++;
              case _Erfolg.abgelehnt:
                fehlgeschlagen++;
                abgelehnt++;
            }
          }
          melde();
          // Nur mit der Sperre: Der Zwischenspeicher gehört allen Läufen,
          // und wer sie übernommen hat, lädt gerade aus ihm hoch.
          if (stand.sperre(wer)) await rolle.aufraeumen();
        }
      }
      vollstaendig = sicher + fehlgeschlagen >= gesamt;
      // Nur nach einem ganzen Lauf (#776): Was dann nicht mehr in der Rolle
      // steht, gibt es am Telefon nicht mehr (oder es wird nicht gesichert).
      if (vollstaendig) {
        stand.vergissVideofassungFehlerAusser({
          for (final x in eintraege) x.id,
        });
      }
    } on Abgebrochen {
      // Die Zeit ist um; der Upload geht beim nächsten Mal weiter.
    } on _SperreVerloren {
      // Ein anderer Lauf arbeitet jetzt; was offen ist, sichert er.
    } on KeineVerbindung {
      // Ohne Netz geht es beim nächsten Lauf weiter. Ob das Telefon kein
      // Netz hat oder nur der Server fehlt, weiss der Aufrufer.
      abbruch = Laufabbruch.serverWeg;
    } on _ServerVoll catch (v) {
      abbruch = v.kontingent
          ? Laufabbruch.kontingentVoll
          : Laufabbruch.serverVoll;
    } on _ServerWeg {
      abbruch = Laufabbruch.serverWeg;
    } finally {
      puls.cancel();
      stand.gibFrei(wer);
    }
    final bericht = Laufbericht(
      ende: DateTime.now(),
      gesamt: gesamt,
      offen: gesamt - sicher - fehlgeschlagen,
      hochgeladen: hochgeladen,
      vorhanden: vorhanden,
      fehlgeschlagen: fehlgeschlagen,
      abgelehnt: abgelehnt,
      vollstaendig: vollstaendig,
      abbruch: abbruch,
    );
    stand.letzterLauf = bericht;
    // Für die Übersicht des Verwalters (#760); stört den Lauf nie.
    await meldeSicherungsstand(verbindung, bericht);
    return bericht;
  }

  /// Ob der Server Platz hat und antwortet (#531). Wirft [_ServerVoll] oder
  /// [_ServerWeg]; ein Server, der die Frage nicht kennt (404) oder sonst
  /// nicht beantwortet, wird wie bisher einfach versucht.
  Future<void> _pruefeServer() async {
    final Serverspeicher? s;
    try {
      s = await Serverspeicher.hole(verbindung);
    } on KeineVerbindung {
      throw const _ServerWeg();
    } on Serverfehler catch (f) {
      if (f.abgemeldet) rethrow;
      if (f.status == 507) {
        throw _ServerVoll(kontingent: Serverspeicher.kontingentVoll(f));
      }
      if (_serverWeg(f)) throw const _ServerWeg();
      return;
    }
    if (s?.voll ?? false) throw const _ServerVoll();
    if (s?.konto?.voll ?? false) throw const _ServerVoll(kontingent: true);
  }

  /// Ob der Server (oder ein Proxy davor) nur gerade nicht kann: zu viele
  /// Anfragen, nicht bereit, nicht erreichbar. Ein neuer Versuch später
  /// hat Aussicht; der Datei ist nichts anzulasten.
  static bool _serverWeg(Serverfehler f) =>
      const {429, 502, 503, 504}.contains(f.status);

  /// Nach [f] und dem [versuch]-ten vergeblichen Anlauf: warten und es noch
  /// einmal versuchen – oder, wenn es nichts mehr bringt, den Lauf beenden.
  /// 507 beendet ihn sofort. Wirft [f] selbst weiter, wenn er nicht am
  /// Server liegt, sondern an der Datei oder am Recht.
  Future<void> _nachServerfehler(
    Serverfehler f,
    int versuch,
    bool Function()? halt,
  ) async {
    if (f.abgemeldet) throw f;
    if (f.status == 507) {
      throw _ServerVoll(kontingent: Serverspeicher.kontingentVoll(f));
    }
    if (!TusHochladen.voruebergehend(f)) throw f;
    final warten = versuch < wiederholung.length
        ? TusHochladen.wartezeit(f, wiederholung[versuch])
        : null;
    if (warten == null || warten > laengstesWarten) {
      // 408, 425 und 500 können an der Datei liegen und treffen nur sie.
      if (_serverWeg(f)) throw const _ServerWeg();
      throw f;
    }
    await _schlafe(warten, halt);
  }

  /// Wartet [dauer], hört aber auf ([Abgebrochen]), sobald [halt] es
  /// verlangt – eine kurze Auffrischung unter iOS hat nur Sekunden.
  Future<void> _schlafe(Duration dauer, bool Function()? halt) async {
    final ende = DateTime.now().add(dauer);
    while (true) {
      if (halt?.call() ?? false) throw const Abgebrochen();
      final rest = ende.difference(DateTime.now());
      if (rest <= Duration.zero) return;
      await Future<void>.delayed(rest < pruefTakt ? rest : pruefTakt);
    }
  }

  /// Verlängert die Sperre – oder hört auf, wenn ein anderer Lauf sie
  /// inzwischen hält.
  ///
  /// **Warum vor jedem Eintrag und nicht je Gruppe.** Die Sperre gilt zwei
  /// Minuten. Eine Gruppe darf bis zu 256 MB umfassen und braucht im
  /// Mobilfunknetz leicht länger; dann nahm der andere Lauf (App oder
  /// Hintergrund) die abgelaufene Sperre, leerte am Ende seiner Gruppe den
  /// gemeinsamen Zwischenspeicher von photo_manager – und dem ersten
  /// fehlten mitten im Hochladen die Dateien. Auf dem Telefon scheiterten
  /// so 19 Einträge in derselben Millisekunde mit „Cannot retrieve length
  /// of file“, und jeder Fehlschlag zählte zur Pause nach dreien.
  void _halteSperre() {
    if (!stand.sperre(wer)) throw const _SperreVerloren();
  }

  /// Ob sich an einem schon gesicherten Eintrag nur Angaben geändert haben
  /// (#595): Er trägt keine Bearbeitung – oder noch dieselbe, mit der er
  /// gesichert ist (#772, [Rolleneintrag.kennzeichen]). Weiss die Rolle es
  /// nicht oder geht die Frage schief, wird er wie bisher neu angesehen.
  Future<bool> _nurAngabenGeaendert(Rolleneintrag x) async {
    final bekannt = stand.kennzeichen(x.id);
    final frage = x.kennzeichen;
    var zurueck = false;
    // Nur ein Kennzeichen, wie es die Rolle liefert, und keins, das nichts
    // unterscheidet: Ein bearbeitetes Video ohne Angaben dazu hiesse nach
    // jeder Bearbeitung gleich.
    if (frage != null &&
        bekannt != null &&
        (bekannt.startsWith('zeitlupe:') ||
            bekannt.startsWith('bearbeitet:')) &&
        bekannt != 'bearbeitet:ohne') {
      try {
        final jetzt = await frage();
        if (jetzt == bekannt) return true;
        // In Fotos zurückgesetzt (#773): Eine Zeitlupe trägt danach keine
        // Bearbeitung mehr, spielt aber mit der Standardstelle – eine
        // andere Fassung. Bis dahin trug der Lauf nur das Datum nach, und
        // der Server zeigte weiter die alte Zeitlupenstelle.
        if (x.zeitlupe && jetzt != null) return false;
        // Ein Foto oder gewöhnliches Video ohne Bearbeitung (#779): Neues
        // gibt es nicht, am Server liegt aber noch sie oben.
        zurueck =
            jetzt == null && !x.zeitlupe && bekannt.startsWith('bearbeitet:');
      } on Object {
        // Wie ohne Kennzeichen.
      }
    }
    final bearbeitet = x.bearbeitetAmTelefon;
    if (bearbeitet == null) return false;
    try {
      if (await bearbeitet()) return false;
      if (zurueck) _zurueckgesetzt.add(x.id);
      return true;
    } on Object {
      return false;
    }
  }

  /// Gesicherte Fotos und gewöhnliche Videos, deren Bearbeitung in Fotos
  /// zurückgesetzt wurde (#779, siehe [_nurAngabenGeaendert]).
  final _zurueckgesetzt = <String>{};

  /// Solche, deren Original erst bereitstehen muss, mit der Prüfsumme der
  /// bisherigen Hauptversion am Server (siehe [_nachtragen], [_sichere]).
  final _zurueckOhneOriginal = <String, String>{};

  /// Trägt den neuen Änderungsstand von [x] nach, an dem sich nur Angaben
  /// geändert haben (#595). `false`, wenn er erst bereitstehen muss.
  ///
  /// War seine Bearbeitung in Fotos zurückgesetzt (#779), macht der Server
  /// das Original wieder zur Hauptversion (`POST /api/v1/hauptversion`,
  /// Fähigkeit `hauptversion`). Bis dahin trug der Lauf nur das Datum
  /// nach, und am Server blieb die Bearbeitung oben, während Fotos das
  /// Original zeigte. Die Prüfsumme des Originals merkt sich der Stand erst
  /// seitdem ([Sicherungsstand.original]); fehlt sie, kommt der Eintrag
  /// einmal dran wie ein neuer, und das Original wird geladen und gehasht.
  /// Ohne Antwort des Servers geschieht nichts, der nächste Lauf fragt
  /// wieder; ein Server ohne die Fähigkeit bekommt wie bisher nur das Datum.
  Future<bool> _nachtragen(Rolleneintrag x) async {
    final von = _zurueckgesetzt.remove(x.id)
        ? stand.gesichert(x.id)?.pruefsumme
        : null;
    if (von != null) {
      final funktionen = await _funktionen();
      if (funktionen == null) return true;
      if (funktionen['hauptversion'] != null) {
        final auf = stand.original(x.id);
        if (auf == null) {
          _zurueckOhneOriginal[x.id] = von;
          return false;
        }
        final neu = await _hauptversion(von, auf);
        stand.bearbeitungZurueckgesetzt(
          x.id,
          x.geaendert,
          aufnahme: neu,
          pruefsumme: neu == null ? null : auf,
        );
        return true;
      }
    }
    stand.nurStandNachtragen(x.id, x.geaendert);
    return true;
  }

  /// Bittet den Server, im Variantenstapel wieder das Original [auf] zur
  /// Hauptversion zu machen, wo gerade die Datei [von] oben liegt (#779).
  /// Die Kennung, die es dort trägt; `null`, wenn er nichts tat (kein
  /// solcher Stapel, oben inzwischen eine andere Fassung, gesperrt oder im
  /// Papierkorb). Kann er gerade nicht, endet der Lauf ([KeineVerbindung],
  /// [_ServerWeg]); der nächste versucht es wieder.
  Future<String?> _hauptversion(String von, String auf) async {
    try {
      final antwort = await verbindung.schicke('api/v1/hauptversion', {
        'von': von,
        'auf': auf,
      });
      return antwort['aufnahme'] as String?;
    } on Serverfehler catch (f) {
      if (f.abgemeldet) rethrow;
      if (_serverWeg(f)) throw const _ServerWeg();
      return null;
    }
  }

  /// Ob [x] in einer kurzen Auffrischung ([nurLokal]) ohne seine Fassung
  /// gehen darf (#768): ein Foto, ein unbearbeitetes Video – und der Clip
  /// einer Zeitlupe, die noch nie ging; ihre Fassung holt der nächste lange
  /// Lauf nach. Ein bearbeitetes Video oder eine schon gesicherte Zeitlupe
  /// stünde danach ohne ihre Fassung als erledigt im Stand; sie bleiben dem
  /// nächsten langen Lauf.
  Future<bool> _ohneFassungSicher(Rolleneintrag x) async {
    if (!x.video) return true;
    if (x.zeitlupe) {
      return stand.gesichert(x.id) == null && stand.videofassung(x.id) == null;
    }
    final bearbeitet = x.bearbeitetesVideo;
    if (bearbeitet == null) return true;
    try {
      return !await bearbeitet();
    } on Object {
      return false;
    }
  }

  /// Ein angefangener Upload dieses Teils mit anderer Prüfsumme kommt nie
  /// mehr zu Ende (#768) – etwa der einer Fassung, die neu gerendert werden
  /// musste. Bis dahin lag er bis zu zwei Tage am Server und zählte dort
  /// zur Grenze des Kontos; jetzt wird er verworfen.
  Future<void> _verwirfAnderen(String lokal, String teil, String summe) async {
    final alt = stand.orte(lokal)[teil];
    if (alt != null && alt.pruefsumme != summe) await _tus.verwirf(alt.ort);
  }

  /// Was von [lokal] noch angefangen ist und in diesem Lauf nicht zu Ende
  /// kam ([fertig]: die Teile, die hochgingen), braucht es nicht mehr,
  /// sobald der Eintrag erledigt ist (#768).
  Future<void> _verwirfUebrige(String lokal, Set<String> fertig) async {
    for (final MapEntry(key: teil, value: l) in stand.orte(lokal).entries) {
      if (!fertig.contains(teil)) await _tus.verwirf(l.ort);
    }
  }

  /// Ob der Server die Fassung eines Videos über sein Original legt (#750)
  /// – einmal je Lauf gefragt, erst wenn es darauf ankommt. Ein Server bis
  /// 3.90 kann es nicht: Er nähme eine Zeitlupe als eigenes Video neben
  /// ihren Clip. Ohne Antwort gilt nein; der nächste Lauf fragt wieder.
  Future<bool> _nimmtVideofassungen() async =>
      (await _funktionen())?['videobearbeitung'] != null;

  /// `funktionen` aus `/api/v1/zustand`, einmal je Lauf; `null` ohne
  /// Antwort.
  Future<Map?> _funktionen() => _zustand ??= () async {
    try {
      final z = await verbindung.hole('api/v1/zustand');
      return z['funktionen'] as Map?;
    } on KeineVerbindung {
      return null;
    } on Serverfehler catch (f) {
      if (f.abgemeldet) rethrow;
      return null;
    }
  }();
  Future<Map?>? _zustand;

  /// Was der Server vor dem Rendern über die Fassung eines Videos sagte
  /// (#769): die Aufnahme, die sie trägt, und ihre Prüfsumme.
  final _amServer = <String, ({String? aufnahme, String? pruefsumme})>{};

  /// Vor dem Rendern der Fassung von [x] (#769): Liegt dieselbe schon über
  /// dem Clip am Server – etwa von vor dem Neueinrichten –, rendert die
  /// Rolle sie nicht. Bis 1.6.1 kannte das nur der Stand des Telefons, und
  /// ein neu eingerichtetes renderte jede Zeitlupe noch einmal und legte
  /// sie als weitere Variante darüber. Fehlt der Clip einer nachgeholten
  /// Zeitlupe am Server, braucht sie keine Fassung (#765). Ohne Antwort
  /// oder bei einem älteren Server wie bisher; die Prüfsumme des Clips
  /// steht dann in [vorab] für danach. Ohne [clip] (#780) gilt die aus dem
  /// Stand ([_clip]).
  Future<bool> _vorDerFassung(
    Rolleneintrag x,
    Bereitstellung b,
    File? clip,
    Map<String, String> vorab,
  ) async {
    try {
      if ((await _funktionen())?['videofassung'] == null) return true;
      final summe = clip == null
          ? _clip[x.id]
          : vorab[clip.path] = await _pruefsumme(clip.path);
      if (summe == null) return true;
      b.geht();
      final antwort = await verbindung.schicke('api/v1/pruefsummen', {
        'pruefsummen': [summe],
        'videofassungen': [summe],
      });
      final da = (antwort['vorhanden'] as Map?)?.containsKey(summe) ?? false;
      if (_nurFassung.contains(x.id) && !da) return false;
      if ((antwort['videofassungen'] as Map?)?[summe] case {
        'kennzeichen': final String kennzeichen,
        'aufnahme': final String? aufnahme,
        'pruefsumme': final String? pruefsumme,
      }) {
        b.bekannteVideofassung = kennzeichen;
        _amServer[x.id] = (aufnahme: aufnahme, pruefsumme: pruefsumme);
      }
    } on Object {
      // Wie bisher: rendern; der Server erkennt sie am Kennzeichen.
    }
    return true;
  }

  /// Was die Rolle beim Bereitstellen über die Fassung eines Videos sagte
  /// (#750), je Eintrag – gemerkt wird es erst, wenn er sicher ist.
  final _fassungen = <String, Bereitstellung>{};

  /// Schon gesicherte Zeitlupen, die nur noch wegen ihrer Fassung
  /// drankommen (#765). Für sie geht nur die Fassung, und nur, wenn der
  /// Server ihren Clip hat ([_sichere]).
  final _nurFassung = <String>{};

  /// Die Prüfsumme des Clips solcher Zeitlupen, wie sie im Stand steht
  /// (#780): Ohne Fassung gesichert, ist die Datei, die die Aufnahme am
  /// Server wurde, der Clip. Mit ihr fragt der Lauf den Server (#765, #769),
  /// und die Rolle lädt den Clip nicht ([Bereitstellung.nurFassung]). Bis
  /// dahin kam er dafür noch einmal, mit „iPhone-Speicher optimieren“ aus
  /// iCloud. Fehlt sie (ein Stand von vor 0.20), wie bisher.
  final _clip = <String, String>{};

  /// Die Dateien eines Eintrags samt Prüfsummen; `null` (und ein
  /// vermerkter Fehlschlag), wenn sie sich nicht bereitstellen lassen.
  /// Wirft [Abgebrochen], wenn [halt] es unterwegs verlangt.
  ///
  /// [vorbereitet] erfährt, wie weit es ist, soweit die Rolle es meldet
  /// (#770) – für die Anzeige des Systems unter iOS 26, die sonst während
  /// des Renderns einer Zeitlupe stillstand.
  Future<List<(Rollendatei, String)>?> _bereitstellen(
    Rolleneintrag x,
    Map<String, _Erfolg> aus,
    bool Function() halt, {
    void Function(double anteil)? vorbereitet,
  }) async {
    try {
      final vorab = <String, String>{};
      late final Bereitstellung b;
      b = Bereitstellung(
        bekannteVideofassung: stand.videofassung(x.id),
        // Eine kurze Auffrischung (#768) kam an einer neuen Zeitlupe nie
        // vorbei, und weil alle Teile vor dem Hochladen bereitstehen
        // müssen, ging nicht einmal ihr Clip. Er geht jetzt allein; die
        // Fassung holt der nächste lange Lauf nach.
        videofassungen: x.video && !nurLokal && await _nimmtVideofassungen(),
        nurFassung: _clip.containsKey(x.id),
        beiFortschritt: vorbereitet,
        vorDerFassung: (clip) => _vorDerFassung(x, b, clip, vorab),
      );
      final d = await _warte(x, halt, b);
      if (b.videofassung != null ||
          b.videofassungGescheitert ||
          b.kennzeichen != null) {
        _fassungen[x.id] = b;
      }
      // Nur die Fassung (#780): Braucht es keine, bleibt nichts.
      if (d == null || (d.isEmpty && !b.nurFassung)) {
        _scheitert(x, 'Datei nicht verfügbar', aus);
        return null;
      }
      return [
        for (final f in d)
          (f, vorab[f.datei.path] ?? await _pruefsumme(f.datei.path)),
      ];
    } on Abgebrochen {
      rethrow;
    } on _ZuLange {
      _halteSperre();
      _scheitert(x, 'Datei kam nicht rechtzeitig', aus);
      return null;
    } on FileSystemException catch (f) {
      _halteSperre();
      _scheitert(x, f.message, aus);
      return null;
    } on Exception catch (f) {
      // photo_manager meldet ein Original, das sich nicht holen lässt, als
      // PlatformException. Bis 3.58 endete damit der ganze Lauf, ohne
      // Vermerk, und jeder weitere am selben Foto.
      _halteSperre();
      _scheitert(x, '$f', aus);
      return null;
    }
  }

  /// Wartet auf die Dateien von [x] – aber nicht für immer (#437). Soll
  /// der Lauf aufhören ([halt]), wirft es [Abgebrochen]; geht es länger als
  /// [bereitstellFrist] nicht voran, [_ZuLange]. In beiden Fällen bricht die
  /// Rolle den Abruf ab, soweit sie kann; was danach noch kommt, verfällt.
  Future<List<Rollendatei>?> _warte(
    Rolleneintrag x,
    bool Function() halt,
    Bereitstellung b,
  ) {
    final fertig = Completer<List<Rollendatei>?>();
    late final Timer uhr;
    void ende(Object grund) {
      uhr.cancel();
      b.brichAb();
      if (!fertig.isCompleted) fertig.completeError(grund);
    }

    uhr = Timer.periodic(pruefTakt, (_) {
      if (halt()) {
        ende(const Abgebrochen());
      } else if (DateTime.now().difference(b.zuletzt) > bereitstellFrist) {
        ende(const _ZuLange());
      } else if (b.zuletzt.isAfter(_voran)) {
        // Ein Download aus iCloud, der vorangeht, ist kein Stillstand.
        _voran = b.zuletzt;
      }
    });
    Future.sync(() => x.dateien(b)).then(
      (d) {
        uhr.cancel();
        if (!fertig.isCompleted) fertig.complete(d);
      },
      onError: (Object f, StackTrace s) {
        uhr.cancel();
        if (!fertig.isCompleted) fertig.completeError(f, s);
      },
    );
    return fertig.future;
  }

  /// Sichert, was [bereit] liegt, und trägt das Ergebnis in [aus] ein.
  /// [Abgebrochen], [KeineVerbindung], eine abgelaufene Anmeldung und ein
  /// Server, der voll oder nicht bereit ist (#531), beenden den Lauf;
  /// alles andere trifft nur den einen Eintrag.
  Future<void> _sichere(
    Map<Rolleneintrag, List<(Rollendatei, String)>> bereit,
    Map<String, _Erfolg> aus, {
    required bool Function()? abbrechen,
    required void Function({String? datei, int? bytes, int? von}) melde,
  }) async {
    if (bereit.isEmpty) return;

    // Was der Server schon hat. Ein Server ohne diese Frage nimmt
    // Dubletten beim Import ebenfalls nicht auf; dann eben hochladen.
    var schonDa = <String, String>{};
    for (var versuch = 0; ; versuch++) {
      try {
        final antwort = await verbindung.schicke('api/v1/pruefsummen', {
          'pruefsummen': {
            for (final l in bereit.values)
              for (final (_, s) in l) s,
            // Der Clip, der nicht bereitstand (#780).
            for (final x in bereit.keys) ?_clip[x.id],
          }.toList(),
        });
        schonDa = (antwort['vorhanden']! as Map).cast<String, String>();
        break;
      } on Serverfehler catch (f) {
        if (f.status == 404) break;
        await _nachServerfehler(f, versuch, abbrechen);
      }
    }

    // Der Rest geht hoch.
    for (final MapEntry(key: x, value: liste) in bereit.entries) {
      final fassung = _fassungen.remove(x.id);
      final amServer = _amServer.remove(x.id);
      // Die Prüfsumme des Clips aus dem Stand, wenn er nicht bereitstand
      // (#780).
      final gemerkt = _clip.remove(x.id);
      final clip = liste.any((d) => d.$1.teil == 'video') ? null : gemerkt;
      // In Fotos zurückgesetzt, ohne gemerktes Original (#779).
      final bisher = _zurueckOhneOriginal.remove(x.id);
      _halteSperre();
      // Fehlt der Clip einer nachgeholten Zeitlupe am Server, wurde das
      // Video dort gelöscht und der Papierkorb geleert (#765). Bis 1.6.1
      // ging der Clip dann wieder hoch, die Fassung darüber, und das
      // gelöschte Video war zurück. Jetzt geht nichts, und die Zeitlupe
      // gilt als erledigt; ändert sie sich am Telefon, kommt sie wie jede
      // andere wieder dran.
      if (_nurFassung.remove(x.id) &&
          !schonDa.containsKey(clip) &&
          !liste.any(
            (d) => d.$1.teil == 'video' && schonDa.containsKey(d.$2),
          )) {
        stand.merkeVideofassung(
          x.id,
          fassung?.videofassung ?? _ohneClipAmServer,
        );
        aus[x.id] = _Erfolg.vorhanden;
        continue;
      }
      var hoch = false;
      var endgueltig = false;
      String? aufnahme;
      // Die Prüfsumme der Datei, die [aufnahme] wurde – für den Betrachter
      // (siehe `Geraetefotos`).
      String? sichtbar;
      // Der Clip, der nicht bereitstand (#780), ist, was der Server schon
      // hat – wie sonst der Teil `video` in der Schleife unten.
      if (schonDa[clip] case final da?) (aufnahme, sichtbar) = (da, clip);
      String? abgelehnt;
      // Die Teile, deren Upload in diesem Lauf zu Ende kam (#768).
      final fertig = <String>{};
      // Die Prüfsumme des Originals: Eine bearbeitete Fassung (#271) nennt
      // sie, damit der Server sie über das Original legt – beim Live Photo
      // das Bild, bei einem Video wie einer Zeitlupe das Video (#750).
      final original =
          [
            for (final (f, s) in liste)
              if (f.teil == 'bild') s,
          ].firstOrNull ??
          [
            for (final (f, s) in liste)
              if (f.teil == 'video') s,
          ].firstOrNull ??
          clip;
      // In Fotos zurückgesetzt (#779), aber der Server hat das Original
      // nicht (etwa dort gelöscht): Wie bis dahin geht nichts hoch, nur das
      // Datum und die Prüfsumme des Originals kommen in den Stand.
      if (bisher != null &&
          original != null &&
          !schonDa.containsKey(original) &&
          !liste.any((d) => d.$1.teil == 'bearbeitet')) {
        final vorher = stand.gesichert(x.id);
        await _verwirfUebrige(x.id, const {});
        stand
          ..erledige(
            x.id,
            x.geaendert,
            ausgang: 'vorhanden',
            aufnahme: vorher?.aufnahme,
            serie: x.stapelserie,
            serientitel: x.serientitel,
            pruefsumme: vorher?.pruefsumme,
            original: original,
          )
          ..bearbeitungZurueckgesetzt(x.id, x.geaendert);
        aus[x.id] = _Erfolg.vorhanden;
        continue;
      }
      for (final (f, summe) in liste) {
        // Die Bearbeitung ist, was man sieht – sie nennt die Aufnahme.
        final bearbeitet = f.teil == 'bearbeitet';
        final da = schonDa[summe];
        if (da != null) {
          if (bearbeitet || aufnahme == null) {
            (aufnahme, sichtbar) = (da, summe);
          }
          continue;
        }
        final Map<String, String> kopf;
        try {
          await _verwirfAnderen(x.id, f.teil, summe);
          kopf = await _beharrlich(
            () => _tus.lade(
              f.datei,
              'api/v1/hochladen',
              {
                'filename': f.name,
                'geaendert': '${x.aufgenommen.millisecondsSinceEpoch}',
                'sha256': summe,
                // Ein Original aus der Kamerarolle (#516): Liegt dieselbe
                // Aufnahme mit anderen Bytes schon da, nimmt der Server sie
                // nicht ein zweites Mal auf und nennt die vorhandene.
                'quelle': 'kamerarolle',
                if (bearbeitet && original != null) 'bearbeitungVon': original,
                // Die Aufnahme des Originals, wie der Server sie nannte –
                // auch wenn er es an anderen Bytes erkannt hat und seine
                // Prüfsumme deshalb nicht kennt.
                if (bearbeitet && aufnahme != null)
                  'bearbeitungVonAufnahme': aufnahme,
                // Woran der Server dieselbe Fassung wiedererkennt (#769).
                if (bearbeitet && fassung?.videofassung != null)
                  'videofassung': fassung!.videofassung!,
              },
              fortsetzen: stand.ort(x.id, f.teil, summe),
              angelegt: (ort) => stand.merkeOrt(x.id, f.teil, summe, ort),
              abbrechen: abbrechen,
              fortschritt: (bytes, von) {
                // Ein grosses Video braucht länger als die Sperre gilt. Der
                // Fortschritt kommt jetzt auch innerhalb eines Stücks (#710),
                // mehrmals je Sekunde; die Sperre genügt alle zehn.
                _geht();
                if (_gesperrt.elapsed > const Duration(seconds: 10)) {
                  stand.sperre(wer);
                  _gesperrt.reset();
                }
                melde(datei: f.name, bytes: bytes, von: von);
              },
            ),
            abbrechen,
          );
        } on Serverfehler catch (s) {
          if (s.abgemeldet) rethrow;
          if (s.status == 415) {
            // Der Server kennt das Format nicht und sagt es, bevor ein
            // Byte unterwegs ist – das ändert kein weiterer Versuch.
            abgelehnt = s.text.trim().isEmpty
                ? 'Der Server kennt das Format von ${f.name} nicht'
                : s.text.trim();
            endgueltig = true;
          } else {
            abgelehnt = 'Server: ${s.status}';
          }
          break;
        } on FileSystemException catch (s) {
          // Fehlt die Datei, weil ein anderer Lauf übernommen und den
          // Zwischenspeicher geleert hat, ist das kein Fehlschlag.
          _halteSperre();
          abgelehnt = s.message;
          break;
        }
        fertig.add(f.teil);
        switch (kopf['pv-ausgang']) {
          case 'imported':
            hoch = true;
          case 'duplicateSkipped':
            break;
          default:
            // Der Import scheiterte an der Datei selbst (etwa ein Format,
            // das der Server nicht liest). Noch einmal hochladen hiesse,
            // dasselbe Ergebnis mit derselben Bandbreite zu bezahlen.
            abgelehnt = 'Der Server konnte ${f.name} nicht aufnehmen';
            endgueltig = true;
        }
        if (abgelehnt != null) break;
        final neu = kopf['pv-aufnahme'];
        if (neu != null && (bearbeitet || aufnahme == null)) {
          (aufnahme, sichtbar) = (neu, summe);
        }
      }
      if (abgelehnt != null) {
        if (endgueltig) {
          await _verwirfUebrige(x.id, fertig);
          stand.erledige(
            x.id,
            x.geaendert,
            ausgang: 'abgelehnt',
            grund: abgelehnt,
          );
          await fassung?.erledigt();
          aus[x.id] = _Erfolg.abgelehnt;
        } else {
          _scheitert(x, abgelehnt, aus);
        }
        continue;
      }
      final kennzeichen = fassung?.videofassung;
      if (kennzeichen != null &&
          kennzeichen == fassung?.bekannteVideofassung &&
          !liste.any((d) => d.$1.teil == 'bearbeitet')) {
        // Die Fassung ging schon und blieb dieselbe (#750); sie ist, was
        // man sieht, und nicht der Clip, an dem der Server den Eintrag
        // eben wiedererkannte. Was der Server dazu sagte (#769), gilt vor
        // dem Stand: Ein neu eingerichtetes Telefon hat keinen.
        final vorher = amServer ?? stand.gesichert(x.id);
        if (vorher?.aufnahme != null) {
          (aufnahme, sichtbar) = (vorher!.aufnahme, vorher.pruefsumme);
        }
      }
      // In Fotos zurückgesetzt (#779), und erst jetzt ist die Prüfsumme des
      // Originals bekannt. Tut der Server nichts, bleibt der Stand bei der
      // Aufnahme, die man dort sieht.
      var zurueck = false;
      if (bisher != null &&
          original != null &&
          !liste.any((d) => d.$1.teil == 'bearbeitet')) {
        zurueck = true;
        final neu = await _hauptversion(bisher, original);
        if (neu != null) {
          (aufnahme, sichtbar) = (neu, original);
        } else if (stand.gesichert(x.id) case final vorher?) {
          (aufnahme, sichtbar) = (vorher.aufnahme, vorher.pruefsumme);
        }
      }
      await _verwirfUebrige(x.id, fertig);
      stand.erledige(
        x.id,
        x.geaendert,
        ausgang: hoch ? 'hochgeladen' : 'vorhanden',
        aufnahme: aufnahme,
        serie: x.stapelserie,
        serientitel: x.serientitel,
        pruefsumme: sichtbar,
        kennzeichen: fassung?.kennzeichen,
        original: original,
      );
      if (zurueck) stand.bearbeitungZurueckgesetzt(x.id, x.geaendert);
      if (kennzeichen != null) {
        stand.merkeVideofassung(x.id, kennzeichen);
      } else if (fassung?.videofassungGescheitert ?? false) {
        stand.videofassungGescheitert(x.id);
      }
      await fassung?.erledigt();
      aus[x.id] = hoch ? _Erfolg.hochgeladen : _Erfolg.vorhanden;
    }
  }

  /// Ein Upload mit Wiederholung (#531): Antwortet der Server 429 oder
  /// 502–504, geht es nach einer Pause an der Stelle weiter, die er schon
  /// hat ([lade] holt den Ort jedes Mal frisch aus dem Stand).
  Future<Map<String, String>> _beharrlich(
    Future<Map<String, String>> Function() lade,
    bool Function()? halt,
  ) async {
    for (var versuch = 0; ; versuch++) {
      try {
        return await lade();
      } on Serverfehler catch (s) {
        await _nachServerfehler(s, versuch, halt);
        _halteSperre();
      }
    }
  }

  void _scheitert(Rolleneintrag x, String grund, Map<String, _Erfolg> aus) {
    stand.fehlschlag(x.id, grund);
    aus[x.id] = _Erfolg.fehlgeschlagen;
  }

  /// SHA-256 wie beim Import auf dem Server – in einem eigenen Isolate,
  /// damit ein Video von mehreren Gigabyte die Oberfläche nicht anhält.
  static Future<String> _pruefsumme(String pfad) => Isolate.run(
    () async => (await sha256.bind(File(pfad).openRead()).first).toString(),
  );
}

enum _Erfolg { hochgeladen, vorhanden, fehlgeschlagen, abgelehnt }

/// Das Kennzeichen, das eine nachgeholte Zeitlupe ohne Clip am Server
/// bekommt (#765): Es passt zu keiner Fassung, das Nachholen ist aber
/// erledigt.
const _ohneClipAmServer = 'ohne-clip';

/// Der Server ist voll (507, oder er sagt es vorher selbst) – oder mit
/// [kontingent] nur das Konto (#698).
class _ServerVoll implements Exception {
  const _ServerVoll({this.kontingent = false});

  final bool kontingent;
}

/// Der Server ist nicht zu erreichen oder nicht bereit (429, 502–504),
/// auch nach Wiederholungen.
class _ServerWeg implements Exception {
  const _ServerWeg();
}

/// Ein anderer Lauf (App oder Hintergrund) arbeitet gerade.
class Gesperrt implements Exception {
  const Gesperrt();
}

/// Ein anderer Lauf hat die Sperre unterwegs übernommen (siehe
/// [Sicherungslauf._halteSperre]).
class _SperreVerloren implements Exception {
  const _SperreVerloren();
}

/// Das Bereitstellen ging zu lange nicht voran (siehe
/// [Sicherungslauf.bereitstellFrist]).
class _ZuLange implements Exception {
  const _ZuLange();
}

/// Wie weit ein Lauf ist.
class Fortschritt {
  const Fortschritt({
    required this.gesamt,
    required this.sicher,
    required this.hochgeladen,
    required this.vorhanden,
    required this.fehlgeschlagen,
    this.datei,
    this.bytes,
    this.von,
    this.tempo,
    this.vorbereitet,
  });

  /// Einträge in den gewählten Alben.
  final int gesamt;

  /// Davon sicher (auch aus früheren Läufen).
  final int sicher;

  /// In diesem Lauf hochgeladen bzw. als schon vorhanden erkannt.
  final int hochgeladen;
  final int vorhanden;

  /// Wegen eines Fehlers nicht sicher: vom Server abgelehnt, nach
  /// mehreren Fehlschlägen pausiert oder in diesem Lauf gescheitert.
  final int fehlgeschlagen;

  /// Die Datei, die gerade hochgeht, und wie viel davon.
  final String? datei;
  final int? bytes;
  final int? von;

  /// Wie schnell der Upload gerade geht, in Bytes je Sekunde (gleitender
  /// Mittelwert, siehe [Uploadtempo]); `null`, solange es nichts zu messen
  /// gibt (#710).
  final double? tempo;

  /// Wie weit das Bereitstellen des Eintrags ist, der gerade drankommt, 0
  /// bis 1 – etwa das Rendern einer Zeitlupe (#770); `null`, wenn die Rolle
  /// es nicht meldet.
  final double? vorbereitet;

  /// Wie weit die [datei] ist, 0 bis 1; `null` ohne Datei.
  double? get anteil {
    final b = bytes, v = von;
    if (datei == null || b == null || v == null || v <= 0) return null;
    return (b / v).clamp(0.0, 1.0);
  }

  /// Wie lange der Rest der [datei] beim jetzigen [tempo] noch braucht.
  Duration? get rest {
    final b = bytes, v = von;
    if (datei == null || b == null || v == null) return null;
    return restzeit(b, v, tempo);
  }
}
