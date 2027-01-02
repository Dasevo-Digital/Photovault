import 'anfragegrenzen.dart';
import 'fotokammer.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import 'package:kern/abgleich/kachelumleitung.dart' show serverKartenquellen;
import 'package:kern/auswertung/gesicht_von_hand.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/listenangaben.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/asset_format.dart'
    show assetFormatLabel, bildendung;
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/aufnahmeangaben.dart';
import 'package:kern/services/herkunft.dart';
import 'package:kern/services/bibliothekseinstellungen.dart';
import 'package:kern/services/entwicklungswerte.dart' show ladeFarbtabelle;
import 'package:kern/services/farbtabellen.dart';
import 'package:kern/services/datumsvorschlag.dart';
import 'package:kern/services/develop_color.dart';
import 'package:kern/services/duplikatsuche.dart';
import 'package:kern/services/embedding_similarity.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:kern/services/geometrie.dart' as g;
import 'package:kern/services/collage.dart';
import 'package:kern/services/import_service.dart'
    show Datumsbefund, ImportOutcome;
import 'package:kern/services/jpeg_angaben.dart';
import 'package:kern/services/gesichtsuebersicht.dart' as gesichtsuebersicht;
import 'package:kern/services/kartengruppen.dart';
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/ortsuebersicht.dart';
import 'package:kern/services/lebensbaumansicht.dart';
import 'package:kern/services/lebensbaum_bild.dart';
import 'package:kern/services/reiseuebersicht.dart';
import 'package:kern/services/verwandtschaftsgrad.dart';
import 'package:kern/services/wanderobjekte.dart';
import 'package:kern/services/xmp_lesen.dart' show parseXmpContent;
import 'package:kern/services/rueckblick.dart';
import 'package:kern/services/sortierung.dart';
import 'package:kern/services/stammbaum.dart';
import 'package:kern/services/stammbaumansicht.dart';
import 'package:kern/services/zierbaum.dart';
import 'package:kern/protokoll.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'abgleich_api.dart';
import 'albumregeln.dart';
import 'albumteilungen.dart';
import 'papierkorb.dart';
import 'absender.dart';
import 'anmeldung_api.dart';
import 'apischluessel_api.dart';
import 'belegung.dart';
import 'beschreibung_api.dart';
import 'bibliothek.dart';
import 'bibliotheken.dart';
import 'heimnetz.dart' show Heimnetzweg;
import 'hochladen.dart' show Auszug, Hochladen;
import 'jpeg_fassung.dart';
import 'dateiantwort.dart';
import 'fassung.dart';
import 'fernsehadressen.dart';
import 'freigabe_api.dart';
import 'konten/kontodienst.dart';
import 'kalender_api.dart';
import 'nachlass.dart';
import 'ohne_ort.dart';
import 'ohne_ort_fassung.dart';
import 'konten_api.dart';
import 'gastpruefung.dart';
import 'heikel_api.dart';
import 'gesundheit.dart';
import 'gruppen_api.dart';
import 'neuigkeiten_api.dart';
import 'kartenkacheln.dart';
import 'oidc.dart';
import 'passkey_api.dart';
import 'packen.dart';
import 'rechnen.dart';
import 'package:kern/services/regel_anwenden.dart';

import 'aussensicherung.dart';
import 'aussenziel.dart' show Zielfehler;
import 'immich.dart';
import 'sicherung.dart';
import 'speicher.dart';
import 'teilung_api.dart';
import 'suche_api.dart';
import 'umzug.dart';
import 'videofassung.dart';
import 'darktable.dart';
import 'vollbild.dart';
import 'vollentwicklung.dart';
import 'web.dart';
import 'rueckblick_api.dart';
import 'zeilen_json.dart';
import 'zeitangaben.dart';
import 'zuletzt_api.dart';

/// Welche Fassung der Schnittstelle der Server spricht. Steigt, sobald sich
/// etwas so ändert, dass ein älterer Client es falsch verstünde.
///
/// 2: Konten und Geräte-Tokens statt des einen Schlüssels.
const protokollFassung = 2;

/// Die Schnittstelle unter `/api/v1`.
///
/// Ohne Anmeldung erreichbar sind nur das Lebenszeichen und die Wege der
/// Anmeldung selbst; alles andere braucht das Token eines Geräts und
/// arbeitet dann auf der Bibliothek von dessen Konto.
Handler baueApi({
  required Kontodienst konten,
  required Bibliotheken bibliotheken,
  Absender? absender,
  Oidc? oidc,
  Future<Map<String, Object?>> Function()? beschleunigerZustand,
  Speicherwaechter? speicher,
  Serversicherung? sicherung,
  Aussensicherung? aussensicherung,
  Directory? web,
  Uri? oeffentlich,
  Gastpruefung? gastpruefung,
  http.Client? netz,
  DarktableEntwickler? darktable,
  Kartenkacheln? karte,
  Fernsehadressen? fernsehadressen,
  Heimnetzweg? heimnetz,
  Heikelquelle? heikelpruefung,
  Vollentwicklungen? vollentwicklungen,
}) {
  final von = absender ?? Absender();
  final dt = darktable ?? DarktableEntwickler();
  unawaited(dt.suche());
  final immich = Immichuebernahme(bibliotheken);
  final oberflaeche = web == null
      ? null
      : Webapi(konten, von, ordner: web, kartenBeimAnbieter: karte == null);
  final anmeldung = Anmeldungsapi(konten, von, oidc);
  final passkeys = Passkeyapi(konten, von);
  // Dieselben wie beim Import: Vorrat und Abruf teilen eine Reihe (#394).
  final video = bibliotheken.videofassungen;
  final vollbilder = Vollbilder();
  final api = _Api(
    bibliotheken,
    beschleunigerZustand,
    video,
    netz,
    vollbilder: vollbilder,
    vollentwicklungen: vollentwicklungen ?? Vollentwicklungen(),
    darktable: dt,
    karte: karte != null,
    teilungen: konten.albumteilungen,
    regeln: konten.albumregeln,
    kontoname: (id) => konten.konto(id)?.name,
  );
  // Welche Wasserzeichen die Links eines Kontos tragen, weiss nur der
  // Freigabedienst; das Aufräumen der Fassungen braucht es (#497).
  bibliotheken.lebendeZeichen ??= konten.freigaben.zeichenVon;
  bibliotheken.speicher ??= speicher;
  final belegungen = belegungenVon(bibliotheken, konten);
  final freigabe = Freigabeapi(
    dienst: konten.freigaben,
    bibliotheken: bibliotheken,
    absender: von,
    video: video,
    webOrdner: web,
    oeffentlich: oeffentlich,
    beitraege: konten.beitraege,
    pruefung: gastpruefung,
    speicher: speicher,
    belegungen: belegungen,
    ohneOrtAusliefern: api.dateiAus,
    heikel: heikelpruefung ?? heikelpruefungDerBibliothek,
  );
  // „Zuletzt bearbeitet“ und „Zuletzt geteilt“ (#764).
  final zuletzt = Zuletztapi(
    bibliotheken: bibliotheken,
    freigaben: konten.freigaben,
    teilungen: konten.albumteilungen,
  );
  // Heikle Fotos vor dem Teilen (#727).
  final heikel = Heikelapi(
    bibliotheken,
    konten.freigaben,
    pruefung: heikelpruefung,
  );
  final teilung = Teilungsapi(
    konten: konten,
    bibliotheken: bibliotheken,
    datei: api.dateiAus,
    speicher: speicher,
    belegungen: belegungen,
  );
  final nachlass = Nachlassapi(konten);
  final gruppen = Gruppenapi(konten: konten, bibliotheken: bibliotheken);
  final neuigkeiten = Neuigkeitenapi(
    konten: konten,
    bibliotheken: bibliotheken,
  );
  // Videos auf den Fernseher (#542), siehe [Fernsehadressen].
  final fernsehen = Fernsehapi(
    adressen: fernsehadressen ?? Fernsehadressen(),
    bibliotheken: bibliotheken,
    datei: api.dateiAus,
    angemeldet: (konto, geraet) =>
        konten.konto(konto) != null &&
        konten.geraete(konto).any((g) => g.id == geraet),
  );
  final abgleich = Abgleichsapi(bibliotheken, speicher: speicher);
  final umzug = Umzugsdienst(bibliotheken);
  // Der Familienkalender (#763): Seine Termine braucht auch die Suche
  // (Termintitel) und der Rückblick (Titel der Erinnerungen).
  final kalender = Kalenderapi(konten: konten, bibliotheken: bibliotheken);
  final suche = Suchapi(bibliotheken, termine: kalender.eigeneTermine);
  final rueckblick = Rueckblickapi(
    bibliotheken,
    termine: kalender.eigeneTermine,
  );
  final rechnen = Rechenapi(bibliotheken);
  final kammer = Fotokammerapi(bibliotheken, vollbilder);
  final darktableApi = Darktableapi(bibliotheken, dt);
  final kontenapi = Kontenapi(konten, bibliotheken, von);
  final beschreibungen = Beschreibungsapi(bibliotheken);
  // Die Schnittstelle hinter der Anmeldung; API-Schlüssel laden über
  // denselben Weg hoch (#542).
  late final Handler innen;
  final schluessel = Apischluesselapi(
    konten: konten,
    bibliotheken: bibliotheken,
    absender: von,
    datei: api.dateiAus,
    innen: (r) => innen(r),
  );
  Future<Kontobereich> bereich(Request r) => bibliotheken.fuer(kontoVon(r).id);

  /// Bei vollem Speicher keine neuen Daten (siehe [Speicherwaechter]).
  Handler wennPlatz(Handler h) =>
      (r) => speicher?.voll ?? false ? _speicherVoll() : h(r);

  /// Über der Grenze des Kontos keine neuen Uploads (#698). Die Länge
  /// steht im Kopf [laenge]. Sie ist reserviert, solange die Anfrage läuft,
  /// und zählt nach der Annahme (201) als belegt – so sehen gleichzeitige
  /// Uploads einander (#754). Nennt die Antwort im Kontext `pv.belegt`, was
  /// tatsächlich dazukam, zählt das (#774).
  ///
  /// Ohne Länge gibt es mit einer Grenze 411 (#774): Bis 3.91 reservierte
  /// so eine Anfrage nichts, und `PUT /api/v1/sofort` mit einem Körper in
  /// Stücken (etwa `curl -T -`) kam an der Grenze vorbei, solange die
  /// letzte Messung darunter lag.
  Handler wennKontingent(Handler h, String laenge) => (r) async {
    final konto = kontoVon(r).id;
    final angegeben = int.tryParse(r.headers[laenge] ?? '');
    if (angegeben == null && belegungen.grenzeVon(konto) != null) {
      return _json({'fehler': 'Länge fehlt'}, status: 411);
    }
    final platz = await belegungen.reserviere(konto, angegeben ?? 0);
    if (platz == null) return _json(kontingentVoll(), status: 507);
    try {
      final antwort = await h(r);
      if (antwort.statusCode == 201) {
        platz.angenommen(antwort.context['pv.belegt'] as int?);
      }
      return antwort;
    } finally {
      platz.freigeben();
    }
  };

  final r = Router()
    // Wer die Adresse im Browser öffnet, sah bisher nur „nicht angemeldet“
    // und hielt den Server für kaputt.
    ..get(
      '/',
      (Request _) => oberflaeche == null
          ? schlichteSeite(
              'Der Server läuft. Eine Weboberfläche hat er nicht: Verbunden '
              'wird über die App – am Rechner unter Einstellungen → Server, '
              'auf dem Telefon beim ersten Start – mit dieser Adresse.',
            )
          : schlichteSeite(
              'Der Server läuft. Verbunden wird über die App – am Rechner '
              'unter Einstellungen → Server, auf dem Telefon beim ersten '
              'Start – mit dieser Adresse. Oder im Browser:',
              linkZiel: '/app/',
              linkText: 'Weboberfläche öffnen',
            ),
    )
    ..get(
      '/api/v1/zustand',
      (Request r) => api.zustand(
        konten,
        oidc,
        einrichten: !konten.eingerichtet && von.ausDemHeimnetz(r),
      ),
    )
    ..post('/api/v1/einrichten', anmeldung.einrichten)
    ..get(
      '/api/v1/gesundheit',
      (Request r) => Gesundheit(
        konten: konten,
        bibliotheken: bibliotheken,
        speicher: speicher,
        sicherung: sicherung,
        aussensicherung: aussensicherung,
        oeffentlich: oeffentlich,
      ).antwort(r, von),
    )
    ..get('/api/v1/konten', kontenapi.liste)
    ..post('/api/v1/konten', kontenapi.anlegen)
    ..post('/api/v1/konten/<id>/passwort', kontenapi.passwort)
    ..post(
      '/api/v1/konten/<id>/totp-zuruecksetzen',
      kontenapi.totpZuruecksetzen,
    )
    ..post('/api/v1/konten/<id>/entsperren', kontenapi.entsperren)
    ..delete('/api/v1/konten/<id>', kontenapi.entfernen)
    ..delete('/api/v1/konten/<id>/umzug', kontenapi.umzugVerwerfen)
    ..post('/api/v1/konten/<id>/kontingent', kontenapi.kontingent)
    ..post('/api/v1/anmelden', anmeldung.anmelden)
    ..get(
      '/app',
      (Request _) => oberflaeche == null
          ? Response.notFound('nicht da')
          : Response.found('/app/', headers: {'cache-control': 'no-store'}),
    )
    ..get(
      '/app/',
      (Request r) => oberflaeche?.seite(r) ?? Response.notFound('nicht da'),
    )
    ..get(
      '/app/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name) ?? Response.notFound('nicht da'),
    )
    ..get(
      '/app/leaflet/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'leaflet') ??
          Response.notFound('nicht da'),
    )
    ..get(
      '/app/leaflet/images/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'leaflet/images') ??
          Response.notFound('nicht da'),
    )
    ..get(
      '/app/lebensbaum/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'lebensbaum') ??
          Response.notFound('nicht da'),
    )
    ..get(
      '/app/maplibre/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'maplibre') ??
          Response.notFound('nicht da'),
    )
    ..get(
      '/app/mp4muxer/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'mp4muxer') ??
          Response.notFound('nicht da'),
    )
    ..get(
      '/app/schrift/<name>',
      (Request r, String name) =>
          oberflaeche?.datei(r, name, ordnerName: 'schrift') ??
          Response.notFound('nicht da'),
    )
    ..post(
      '/api/v1/web/anmelden',
      (Request r) => oberflaeche?.anmelden(r) ?? Response.notFound('nicht da'),
    )
    ..post(
      '/api/v1/web/anmelden/totp',
      (Request r) => oberflaeche?.totp(r) ?? Response.notFound('nicht da'),
    )
    ..post(
      '/api/v1/web/abmelden',
      (Request r) => oberflaeche?.abmelden(r) ?? Response.notFound('nicht da'),
    )
    ..get(
      '/api/v1/web/sitzung',
      (Request r) => oberflaeche?.sitzung(r) ?? Response.notFound('nicht da'),
    )
    ..post('/api/v1/anmelden/totp', anmeldung.totp)
    ..post(
      '/api/v1/web/anmelden/passkey',
      (Request r) => oberflaeche?.passkey(r) ?? Response.notFound('nicht da'),
    )
    ..post('/api/v1/anmelden/passkey/optionen', passkeys.anmeldeoptionen)
    ..post('/api/v1/anmelden/passkey', passkeys.anmeldenFuerGeraet)
    ..post('/api/v1/anmelden/passkey/einloesen', passkeys.einloesen)
    ..get('/api/v1/konto/passkeys', passkeys.liste)
    ..post('/api/v1/konto/passkeys/optionen', passkeys.anlegeoptionen)
    ..post('/api/v1/konto/passkeys/ticket', passkeys.ticket)
    ..post('/api/v1/konto/passkeys', passkeys.anlegen)
    ..delete('/api/v1/konto/passkeys/<id>', passkeys.entfernen)
    // API-Schlüssel (#542) – nur mit der Anmeldung eines Geräts oder des
    // Browsers; ein Schlüssel kommt hier nie an (Apischluesselapi.zugang).
    ..get('/api/v1/konto/schluessel', schluessel.liste)
    ..post('/api/v1/konto/schluessel', schluessel.anlegen)
    ..delete('/api/v1/konto/schluessel/<id>', schluessel.widerrufen)
    ..post('/api/v1/passkeys/ticket/optionen', passkeys.ticketoptionen)
    ..post('/api/v1/passkeys/ticket', passkeys.ticketanlegen)
    ..get('/api/v1/anmelden/oidc', anmeldung.oidcStart)
    ..get('/api/v1/anmelden/oidc/zurueck', anmeldung.oidcZurueck)
    ..post('/api/v1/anmelden/oidc/einloesen', anmeldung.oidcEinloesen)
    ..post('/api/v1/abmelden', anmeldung.abmelden)
    ..get('/api/v1/konto', anmeldung.konto)
    ..get('/api/v1/konto/belegung', kontenapi.eigeneBelegung)
    ..post('/api/v1/konto/passwort', anmeldung.passwort)
    ..post('/api/v1/konto/loeschen', kontenapi.selbstLoeschen)
    ..post('/api/v1/konto/wiederherstellungscodes', anmeldung.codes)
    ..post('/api/v1/konto/oidc', anmeldung.oidcVerknuepfen)
    ..get('/api/v1/geraete', anmeldung.geraete)
    ..post('/api/v1/geraete/stand', anmeldung.geraetestand)
    ..delete('/api/v1/geraete/<id>', anmeldung.geraetAbmelden)
    ..get('/api/v1/bibliothek', api.bibliothek)
    ..get('/api/v1/aufnahmen', api.aufnahmen)
    ..get('/api/v1/zeitleiste/monate', api.zeitleistenmonate)
    ..get('/api/v1/ansicht/stand', api.ansichtsstand)
    ..get('/api/v1/aufnahmen/<id>', api.aufnahme)
    ..get('/api/v1/aufnahmen/<id>/angaben', api.angaben)
    // Beschreibung für den Betrachter (#537), KI-Beschreibung übernehmen
    // (#541).
    ..get('/api/v1/aufnahmen/<id>/beschreibungen', beschreibungen.beide)
    ..post('/api/v1/aufnahmen/ki-beschreibungen', beschreibungen.uebernehmen)
    ..post('/api/v1/aufnahmen/<id>/gesichter', api.gesichtAnlegen)
    ..get('/api/v1/aufnahmen/<id>/<art>', api.datei)
    ..post('/api/v1/aufnahmen/<id>/fernsehadresse', fernsehen.ausstellen)
    ..get('/api/v1/fernsehen/<token>/<art>', fernsehen.abrufen)
    ..get('/api/v1/serien/<id>', api.serie)
    ..post('/api/v1/pruefsummen', api.pruefsummen)
    ..post('/api/v1/hauptversion', api.hauptversion)
    ..post('/api/v1/beilage', api.beilage)
    ..get('/api/v1/importplan', api.planstand)
    ..post('/api/v1/importplan', api.importplan)
    ..post('/api/v1/befehle', abgleich.befehle)
    ..get('/api/v1/abgleich/stand', abgleich.stand)
    ..get('/api/v1/abgleich/aenderungen', abgleich.aenderungen)
    ..post('/api/v1/abgleich/zeilen', abgleich.zeilen)
    ..get('/api/v1/abgleich/abzug', abgleich.abzug)
    ..get('/api/v1/dateien/<pfad|.+>', abgleich.datei)
    ..put(
      '/api/v1/dateien/<pfad|.+>',
      wennPlatz((Request r) => abgleich.dateiAblegen(r, r.params['pfad']!)),
    )
    ..post('/api/v1/suche/text', suche.text)
    ..get('/api/v1/suche', suche.suche)
    ..get('/api/v1/datierung', suche.datierung)
    ..get('/api/v1/suche/auswahl', suche.auswahl)
    ..get('/api/v1/intelligente-alben', suche.intelligenteAlben)
    ..post('/api/v1/intelligente-alben', suche.albumMerken)
    ..get('/api/v1/intelligente-alben/<id>', suche.inhaltDesAlbums)
    ..get('/api/v1/reisen', api.reisen)
    ..get('/api/v1/reisen/<id>', api.reiseAufnahmen)
    ..get('/api/v1/aktivitaeten/<id>', api.aktivitaet)
    ..get('/api/v1/spuren', api.spurkennungen)
    ..get('/api/v1/wanderobjekte', api.wanderobjekte)
    // Kartenkacheln über den Server (#180); Stufe und Koordinaten prüft
    // [Kartenkacheln], hier nur, dass es Ziffern sind.
    ..get(
      '/api/v1/karte/<stil>/<z|[0-9]{1,2}>/<x|[0-9]{1,7}>/<y|[0-9]{1,7}>.png',
      (Request r, String stil, String z, String x, String y) =>
          karte?.kachel(r, stil, z, x, y) ?? _kachelBeimAnbieter(stil, z, x, y),
    )
    ..get('/api/v1/orte', api.orte)
    ..get('/api/v1/orte/zelle', api.ortszelle)
    ..get('/api/v1/orte/suche', api.orteSuche)
    ..get('/api/v1/laender', api.laender)
    ..get('/api/v1/laender/aufnahmen', api.amOrt)
    ..get('/api/v1/statistik', api.statistik)
    ..get('/api/v1/einstellungen', api.einstellungen)
    ..get('/api/v1/regeln', api.autoregeln)
    ..post('/api/v1/regeln/<id>/anwenden', api.regelAufVorhandene)
    ..get('/api/v1/entwickeln/<id>', api.entwickeln)
    ..get('/api/v1/stammbaum', api.stammbaum)
    ..get('/api/v1/lebensbaum', api.lebensbaum)
    ..get('/api/v1/duplikate', api.duplikate)
    // Aufräumen (#723): die Listen wie am Rechner. Entschieden wird über
    // die Befehle (aufraeumenBehalten, archivSetzen, inDenPapierkorb).
    ..get('/api/v1/aufraeumen', api.aufraeumen)
    ..get('/api/v1/aufraeumen/<liste>', api.aufraeumliste)
    ..get('/api/v1/aufnahmedaten', api.aufnahmedaten)
    ..post('/api/v1/aufnahmen/liste', api.liste)
    ..get('/api/v1/erinnerungen', api.erinnerungen)
    ..get('/api/v1/rueckblick', rueckblick.rueckblick)
    ..get('/api/v1/jahresrueckblick/<jahr>', rueckblick.jahresrueckblick)
    // Die Aufnahmen des „Tags mit den meisten Aufnahmen“ (#692).
    ..get('/api/v1/jahresrueckblick/tag/<tag>', rueckblick.jahresrueckblickTag)
    // Die Karte „Dein Jahr“ zum Jahresende (#684).
    ..get('/api/v1/jahresende', rueckblick.jahresende)
    // Der Familienkalender (#763) – nicht unter /kalender, das ist die
    // Kalenderansicht der Fotos (#185).
    ..get('/api/v1/familienkalender', kalender.stand)
    ..post('/api/v1/familienkalender/datei', kalender.datei)
    ..post('/api/v1/familienkalender/abo', kalender.abo)
    ..post('/api/v1/familienkalender/einstellungen', kalender.einstellungen)
    ..get('/api/v1/familienkalender/termine', kalender.termine)
    ..post('/api/v1/familienkalender/quellen/<id>', kalender.aendern)
    ..delete('/api/v1/familienkalender/quellen/<id>', kalender.entfernen)
    ..post('/api/v1/familienkalender/quellen/<id>/abrufen', kalender.abrufen)
    ..get('/api/v1/kalender', rueckblick.jahre)
    ..get('/api/v1/kalender/<jahr>', rueckblick.monate)
    ..get('/api/v1/kalender/<jahr>/<monat>', rueckblick.monat)
    ..get('/api/v1/papierkorb', api.papierkorb)
    ..post('/api/v1/papierkorb/leeren', api.papierkorbLeeren)
    // Collagen (#301) – die fertige ist ein neues Foto.
    ..post('/api/v1/collage', wennPlatz(api.collage))
    ..get('/api/v1/alben', api.alben)
    ..get('/api/v1/alben/<id>', api.album)
    // Alben zwischen Konten teilen (#105).
    ..get('/api/v1/konten/andere', teilung.andereKonten)
    ..get('/api/v1/kontobeitraege', teilung.neueBeitraege)
    // Neues von der Familie (#721).
    ..get('/api/v1/neuigkeiten', neuigkeiten.liste)
    ..post('/api/v1/neuigkeiten/gesehen', neuigkeiten.gesehen)
    // Partnerfreigabe (#293).
    ..get('/api/v1/partner', teilung.partner)
    ..put('/api/v1/partner/<konto>', teilung.partnerSetzen)
    ..delete('/api/v1/partner/<konto>', teilung.partnerEntfernen)
    ..delete('/api/v1/partner/von/<konto>', teilung.partnerVerlassen)
    // In der eigenen Zeitleiste zeigen (#299).
    ..put('/api/v1/partner/von/<konto>/zeitleiste', teilung.partnerZeitleiste)
    // Familiengruppen (#724): verwalten nur der Besitzer.
    ..get('/api/v1/gruppen', gruppen.liste)
    ..post('/api/v1/gruppen', gruppen.anlegen)
    ..put('/api/v1/gruppen/<id>', gruppen.umbenennen)
    ..delete('/api/v1/gruppen/<id>', gruppen.loeschen)
    ..put('/api/v1/gruppen/<id>/mitglieder/<konto>', gruppen.mitgliedAufnehmen)
    ..delete(
      '/api/v1/gruppen/<id>/mitglieder/<konto>',
      gruppen.mitgliedEntfernen,
    )
    ..put('/api/v1/alben/<album>/gruppen/<id>', gruppen.albumTeilen)
    ..delete('/api/v1/alben/<album>/gruppen/<id>', gruppen.albumNichtMehr)
    ..put('/api/v1/partner/gruppen/<id>', gruppen.partnerSetzen)
    ..delete('/api/v1/partner/gruppen/<id>', gruppen.partnerEntfernen)
    // Nachlasskontakt (#300).
    ..get('/api/v1/nachlass', nachlass.liste)
    ..put('/api/v1/nachlass/<konto>', nachlass.benennen)
    ..delete('/api/v1/nachlass/<konto>', nachlass.entfernen)
    ..post('/api/v1/nachlass/<konto>/ablehnen', nachlass.ablehnen)
    ..post('/api/v1/nachlass/von/<konto>/anfordern', nachlass.anfordern)
    ..delete('/api/v1/nachlass/von/<konto>/anfordern', nachlass.zurueckziehen)
    ..get('/api/v1/partner/von/<konto>/aufnahmen', teilung.partnerAufnahmen)
    ..get(
      '/api/v1/partner/von/<konto>/aufnahmen/<aufnahme>/<art>',
      teilung.partnerDatei,
    )
    // In die eigene Bibliothek übernehmen (#700).
    ..post(
      '/api/v1/partner/von/<konto>/uebernehmen',
      wennPlatz(
        (Request r) => teilung.partnerUebernehmen(r, r.params['konto']!),
      ),
    )
    ..post(
      '/api/v1/geteilt/<id>/uebernehmen',
      wennPlatz((Request r) => teilung.geteiltUebernehmen(r, r.params['id']!)),
    )
    ..post(
      '/api/v1/alben/<id>/kontobeitraege/gesehen',
      teilung.beitraegeGesehen,
    )
    ..get('/api/v1/alben/<id>/teilungen', teilung.vonAlbum)
    // Alben, die sich selbst füllen (#298).
    ..get('/api/v1/alben/<id>/regel', teilung.regel)
    ..put('/api/v1/alben/<id>/regel', teilung.regelSetzen)
    ..delete('/api/v1/alben/<id>/regel', teilung.regelEntfernen)
    ..get('/api/v1/alben/<id>/beschriftungen', teilung.beschriftungEigen)
    ..post('/api/v1/alben/<id>/beschriftungen', teilung.beschriftungEigen)
    ..post(
      '/api/v1/alben/<id>/beschriftungen/<v>',
      teilung.beschriftungEntscheiden,
    )
    ..get('/api/v1/geteilt/<id>/beschriftungen', teilung.beschriftungGeteilt)
    ..post('/api/v1/geteilt/<id>/beschriftungen', teilung.beschriftungGeteilt)
    // Kommentare und „Gefällt mir“ (#297), für den Besitzer …
    ..get('/api/v1/alben/<id>/aktivitaet', teilung.aktivitaetEigen)
    ..post('/api/v1/alben/<id>/kommentare', teilung.kommentierenEigen)
    ..delete('/api/v1/alben/<id>/kommentare/<k>', teilung.kommentarWegEigen)
    ..put('/api/v1/alben/<id>/gefaellt/<aufnahme>', teilung.gefaelltEigen)
    ..delete('/api/v1/alben/<id>/gefaellt/<aufnahme>', teilung.gefaelltEigen)
    // … und für den Empfänger.
    ..get('/api/v1/geteilt/<id>/aktivitaet', teilung.aktivitaetGeteilt)
    ..post('/api/v1/geteilt/<id>/kommentare', teilung.kommentierenGeteilt)
    ..delete('/api/v1/geteilt/<id>/kommentare/<k>', teilung.kommentarWegGeteilt)
    ..put('/api/v1/geteilt/<id>/gefaellt/<aufnahme>', teilung.gefaelltGeteilt)
    ..delete(
      '/api/v1/geteilt/<id>/gefaellt/<aufnahme>',
      teilung.gefaelltGeteilt,
    )
    ..put('/api/v1/alben/<id>/teilungen/<konto>', teilung.teile)
    ..delete('/api/v1/alben/<id>/teilungen/<konto>', teilung.nichtMehrTeilen)
    ..get('/api/v1/geteilt', teilung.mitMir)
    ..get('/api/v1/geteilt/<id>', teilung.album)
    ..delete('/api/v1/geteilt/<id>', teilung.verlassen)
    ..post('/api/v1/geteilt/<id>/beitrag', teilung.beitrag)
    ..delete(
      '/api/v1/geteilt/<id>/aufnahmen/<aufnahme>',
      teilung.beitragEntfernen,
    )
    ..get(
      '/api/v1/geteilt/<id>/aufnahmen/<aufnahme>/<art>',
      teilung.aufnahmedatei,
    )
    ..get('/api/v1/personen', api.personen)
    ..get('/api/v1/personen/<id>', api.person)
    ..get('/api/v1/personen/<id>/vorschlaege', api.personVorschlaege)
    ..get('/api/v1/gesichter/ohne-namen', api.gesichterOhneNamen)
    ..get('/api/v1/gesichter/ignoriert', api.gesichterIgnoriert)
    ..post('/api/v1/gesichter/unbenannte', api.unbenannteGesichter)
    // Teilen nach aussen (Issue #106): verwalten mit Anmeldung, ansehen ohne.
    ..post('/api/v1/freigaben', freigabe.anlegen)
    ..get('/api/v1/freigaben', freigabe.liste)
    ..delete('/api/v1/freigaben/<id>', freigabe.loeschen)
    ..post('/api/v1/freigaben/<id>/weglassen', freigabe.weglassen)
    ..post('/api/v1/heikel', heikel.pruefe)
    // Was zuletzt bearbeitet und geteilt wurde (#764).
    ..get('/api/v1/zuletzt/bearbeitet', zuletzt.bearbeitet)
    ..get('/api/v1/zuletzt/geteilt', zuletzt.geteilt)
    ..get('/teilen/<link>', freigabe.seite)
    ..get('/api/v1/teilen/<link>', freigabe.inhalt)
    ..post('/api/v1/teilen/<link>/passwort', freigabe.passwort)
    ..post('/api/v1/teilen/<link>/beitrag', freigabe.beitrag)
    ..get('/api/v1/beitraege', freigabe.beitragsliste)
    ..get('/api/v1/beitraege/<id>/vorschau', freigabe.beitragVorschau)
    ..post(
      '/api/v1/beitraege/<id>/annehmen',
      (Request r, String id) => speicher?.voll ?? false
          ? _speicherVoll()
          : freigabe.beitragAnnehmen(r, id),
    )
    ..delete('/api/v1/beitraege/<id>', freigabe.beitragAblehnen)
    ..get('/api/v1/teilen/<link>/<id>/<art>', freigabe.datei)
    ..post('/api/v1/rechnen/auftraege', rechnen.auftraege)
    ..post('/api/v1/rechnen/ergebnis', rechnen.ergebnis)
    ..post('/api/v1/rechnen/zurueck', rechnen.zurueck)
    // Fotos, die auf ihre Freigabe warten (#336).
    ..put('/api/v1/darktable/<id>', darktableApi.bearbeitung)
    ..get('/api/v1/darktable/<id>', darktableApi.stand)
    ..get('/api/v1/kammer', kammer.liste)
    ..get('/api/v1/kammer/<id>/miniatur', kammer.miniatur)
    ..get('/api/v1/kammer/<id>/vorschau', kammer.vorschau)
    ..get('/api/v1/kammer/<id>/vollbild', kammer.vollbild)
    ..post('/api/v1/kammer/freigeben', kammer.freigeben)
    ..post('/api/v1/kammer/sichten', kammer.sichten)
    ..post('/api/v1/kammer/verwerfen', kammer.verwerfen)
    ..post('/api/v1/kammer/aufnehmen', kammer.aufnehmen)
    ..post('/api/v1/umzug/beginnen', umzug.beginnen)
    ..get('/api/v1/umzug/stand', umzug.stand)
    ..post('/api/v1/umzug/abschliessen', umzug.abschliessen)
    // Einen begonnenen Umzug verwerfen (#702).
    ..delete('/api/v1/umzug', umzug.verwerfen)
    ..add(
      'OPTIONS',
      '/api/v1/umzug/hochladen',
      (Request r) => umzug.hochladen(r).optionen(r),
    )
    ..post(
      '/api/v1/umzug/hochladen',
      // Auch ein Umzug zählt zur Grenze des Kontos (#719).
      wennPlatz(
        wennKontingent(
          (Request r) => umzug.hochladen(r).anlegen(r),
          'upload-length',
        ),
      ),
    )
    ..head(
      '/api/v1/umzug/hochladen/<id>',
      (Request r, String id) => umzug.hochladen(r).stand(r, id),
    )
    ..patch(
      '/api/v1/umzug/hochladen/<id>',
      (Request r, String id) => speicher?.voll ?? false
          ? _speicherVoll()
          : umzug.hochladen(r).anhaengen(r, id),
    )
    ..delete(
      '/api/v1/umzug/hochladen/<id>',
      (Request r, String id) => umzug.hochladen(r).verwerfen(r, id),
    )
    ..get('/api/v1/speicher', (Request r) async {
      final konto = kontoVon(r).id;
      return _json({
        ...speicher?.alsJson() ?? const {'stufe': 'unbekannt'},
        // Mit Grenze auch der Stand des Kontos (#698): Die Handy-Sicherung
        // hält davor an und sagt, warum.
        if (belegungen.grenzeVon(konto) != null)
          'konto': (await belegungen.stand(konto)).alsJson(),
      });
    })
    // Wo die Geräte den Server im Heimnetz finden (#699) – nur für
    // angemeldete Geräte; leer, wenn es keinen Weg dorthin gibt.
    ..get(
      '/api/v1/heimnetz',
      (Request _) => _json(heimnetz?.alsJson() ?? const <String, Object?>{}),
    )
    ..get(
      '/api/v1/sicherung',
      (Request r) => _nurVerwalter(r, () async {
        return _json({
          ...sicherung == null
              ? const {'stufe': 'aus'}
              : await sicherung.stand(),
          'ausserHaus': ?await aussensicherung?.stand(),
        });
      }),
    )
    ..put(
      '/api/v1/sicherung/ausser-haus',
      (Request r) => _nurVerwalter(r, () async {
        final a = aussensicherung;
        if (a == null) {
          return _json({'fehler': 'Nicht verfügbar.'}, status: 409);
        }
        final (:json, :k) = await _jsonKoerper(r);
        if (!json) return _keinJson();
        if (k is! Map) return _json({'fehler': 'Angaben fehlen'}, status: 400);
        try {
          await a.einrichten(k.cast<String, Object?>());
        } on ArgumentError catch (f) {
          return _json({'fehler': '${f.message}'}, status: 400);
        } on StateError catch (f) {
          return _json({'fehler': f.message}, status: 409);
        } on Zielfehler catch (f) {
          return _json({
            'fehler': 'Das Ziel antwortet nicht wie erwartet: ${f.text}',
          }, status: 502);
        } on IOException catch (f) {
          return _json({
            'fehler': 'Das Ziel ist nicht erreichbar: $f',
          }, status: 502);
        } on TimeoutException {
          return _json({'fehler': 'Das Ziel antwortet nicht.'}, status: 502);
        }
        unawaited(a.jetzt());
        return _json(await a.stand());
      }),
    )
    ..delete(
      '/api/v1/sicherung/ausser-haus',
      (Request r) => _nurVerwalter(r, () async {
        final a = aussensicherung;
        if (a == null) {
          return _json({'fehler': 'Nicht verfügbar.'}, status: 409);
        }
        await a.entfernen();
        return _json(await a.stand());
      }),
    )
    ..post(
      '/api/v1/sicherung/ausser-haus/jetzt',
      (Request r) => _nurVerwalter(r, () async {
        final a = aussensicherung;
        if (a == null || !a.eingerichtet) {
          return _json({'fehler': 'Kein Ziel eingerichtet.'}, status: 409);
        }
        unawaited(a.jetzt());
        return _json(await a.stand(), status: 202);
      }),
    )
    // Aus Immich übernehmen (#305). Nur Verwalter: Der Server fragt dabei
    // eine frei eingetragene Adresse ab.
    ..get(
      '/api/v1/immich',
      (Request r) =>
          _nurVerwalter(r, () async => _json(immich.stand(kontoVon(r).id))),
    )
    ..post(
      '/api/v1/immich/pruefen',
      (Request r) => _nurVerwalter(r, () async {
        final (:json, :k) = await _jsonKoerper(r);
        if (!json) return _keinJson();
        if (k is! Map) return _json({'fehler': 'Angaben fehlen'}, status: 400);
        final konto = kontoVon(r).id;
        try {
          await immich.pruefe(
            konto,
            adresse: '${k['adresse'] ?? ''}',
            schluessel: '${k['schluessel'] ?? ''}',
          );
        } on ArgumentError catch (f) {
          return _json({'fehler': '${f.message}'}, status: 400);
        } on StateError catch (f) {
          return _json({'fehler': f.message}, status: 409);
        }
        return _json(immich.stand(konto), status: 202);
      }),
    )
    ..post(
      '/api/v1/immich/uebernehmen',
      (Request r) => _nurVerwalter(r, () async {
        final (:json, :k) = await _jsonKoerper(r);
        if (!json) return _keinJson();
        final konto = kontoVon(r).id;
        try {
          await immich.uebernimm(
            konto,
            k is Map ? k.cast<String, Object?>() : const {},
          );
        } on StateError catch (f) {
          return _json({'fehler': f.message}, status: 409);
        }
        return _json(immich.stand(konto), status: 202);
      }),
    )
    ..delete(
      '/api/v1/immich',
      (Request r) => _nurVerwalter(r, () async {
        final konto = kontoVon(r).id;
        try {
          immich.verwirf(konto);
        } on StateError catch (f) {
          return _json({'fehler': f.message}, status: 409);
        }
        return _json(immich.stand(konto));
      }),
    )
    ..post(
      '/api/v1/sicherung/einrichten',
      (Request r) => _nurVerwalter(r, () async {
        final s = sicherung;
        if (s == null) {
          return _json({
            'fehler': 'Kein Sicherungsziel eingestellt.',
          }, status: 409);
        }
        final (:json, :k) = await _jsonKoerper(r);
        if (!json) return _keinJson();
        final pp = k is Map ? k['passphrase'] : null;
        if (pp is! String) {
          return _json({'fehler': 'passphrase fehlt'}, status: 400);
        }
        try {
          await s.einrichten(pp);
        } on ArgumentError catch (f) {
          return _json({'fehler': '${f.message}'}, status: 400);
        } on StateError catch (f) {
          return _json({'fehler': f.message}, status: 409);
        } on FileSystemException catch (f) {
          return _json({
            'fehler': 'Das Sicherungsziel ist nicht beschreibbar: ${f.message}',
          }, status: 409);
        }
        unawaited(s.jetzt());
        return _json(await s.stand());
      }),
    )
    ..post(
      '/api/v1/sicherung/ziel',
      (Request r) => _nurVerwalter(r, () async {
        final s = sicherung;
        if (s == null || !s.eingerichtet) {
          return _json({
            'fehler': 'Die Sicherung ist nicht eingerichtet.',
          }, status: 409);
        }
        try {
          await s.zielNeu();
        } on FileSystemException catch (f) {
          return _json({
            'fehler': 'Ziel nicht beschreibbar: ${f.message}',
          }, status: 409);
        }
        return _json(await s.stand());
      }),
    )
    ..post(
      '/api/v1/sicherung/jetzt',
      (Request r) => _nurVerwalter(r, () async {
        final s = sicherung;
        if (s == null || !s.eingerichtet) {
          return _json({
            'fehler': 'Die Sicherung ist nicht eingerichtet.',
          }, status: 409);
        }
        unawaited(s.jetzt());
        return _json(await s.stand(), status: 202);
      }),
    )
    ..get('/api/v1/auswertung', api.auswertung)
    ..post('/api/v1/auswertung', api.auswertungAnstossen)
    // Ein Foto in einem Stück, wie iOS es im Hintergrund schickt (#308).
    ..put(
      '/api/v1/sofort',
      wennPlatz(
        wennKontingent(
          (Request r) async => (await bereich(r)).hochladen.inEinemStueck(r),
          'content-length',
        ),
      ),
    )
    ..add(
      'OPTIONS',
      '/api/v1/hochladen',
      (Request r) async => (await bereich(r)).hochladen.optionen(r),
    )
    ..post(
      '/api/v1/hochladen',
      wennPlatz(
        wennKontingent(
          (Request r) async => (await bereich(r)).hochladen.anlegen(r),
          'upload-length',
        ),
      ),
    )
    ..head(
      '/api/v1/hochladen/<id>',
      (Request r, String id) async => (await bereich(r)).hochladen.stand(r, id),
    )
    ..get(
      '/api/v1/hochladen/<id>',
      (Request r, String id) async =>
          (await bereich(r)).hochladen.status(r, id),
    )
    ..patch(
      '/api/v1/hochladen/<id>',
      (Request r, String id) async => speicher?.voll ?? false
          ? _speicherVoll()
          : (await bereich(r)).hochladen.anhaengen(r, id),
    )
    ..delete(
      '/api/v1/hochladen/<id>',
      (Request r, String id) async =>
          (await bereich(r)).hochladen.verwerfen(r, id),
    );
  // Dieselben Grenzen für Geräte und Schlüssel.
  innen = anfragegrenzen(absender: von.von)(r.call);
  return const Pipeline()
      .addMiddleware(packen)
      .addMiddleware(_sicherheitskoepfe)
      // Vor der Anmeldung der Geräte: Eine Anfrage mit API-Schlüssel kommt
      // nur zu dessen eigenen Wegen (#542).
      .addMiddleware(schluessel.zugang)
      .addMiddleware(
        anmeldungNoetig(
          konten,
          von,
          oeffentlich: oeffentlich,
          offen: {
            '',
            'api/v1/zustand',
            // Aus dem Heimnetz ohne Anmeldung, sonst prüft sie selbst (#535).
            'api/v1/gesundheit',
            'api/v1/einrichten',
            'api/v1/anmelden',
            'api/v1/anmelden/totp',
            'api/v1/anmelden/oidc',
            'api/v1/anmelden/oidc/zurueck',
            'api/v1/anmelden/oidc/einloesen',
            'api/v1/web/anmelden',
            'api/v1/web/anmelden/totp',
            'api/v1/web/anmelden/passkey',
            'api/v1/anmelden/passkey/optionen',
            'api/v1/anmelden/passkey',
            'api/v1/anmelden/passkey/einloesen',
            'api/v1/passkeys/ticket/optionen',
            'api/v1/passkeys/ticket',
            'app',
          },
          // Fernsehadressen tragen ihren Schlüssel im Pfad (#542).
          offenPraefixe: {
            'app/',
            'teilen/',
            'api/v1/teilen/',
            'api/v1/fernsehen/',
          },
        ),
      )
      .addHandler(innen);
}

/// Was jede Antwort trägt: Der Browser soll nichts erraten, keine Adresse
/// weitergeben (die Rückwege der Anmeldung tragen Codes), nichts in eine
/// fremde Seite einbetten und nichts ausführen, was als Datei kommt – eine
/// JSON-Antwort oder ein Bild, direkt geöffnet, ist eine Seite ohne jedes
/// Recht. Die Oberfläche bringt ihre eigene, weitere Regel mit.
Middleware get _sicherheitskoepfe =>
    (innerer) => (anfrage) async {
      final antwort = await innerer(anfrage);
      final k = antwort.headers;
      final typ = k['content-type'] ?? '';
      return antwort.change(
        headers: {
          'x-content-type-options': 'nosniff',
          // Ausser die Antwort bringt eine eigene mit (die Weiterleitung
          // zum Kartenanbieter, _kachelBeimAnbieter).
          if (!k.containsKey('referrer-policy'))
            'referrer-policy': 'no-referrer',
          'x-frame-options': 'DENY',
          'cross-origin-opener-policy': 'same-origin',
          // Ausser die Antwort bringt eine eigene mit (ein Video für den
          // Fernseher, siehe Fernsehapi).
          if (!k.containsKey('cross-origin-resource-policy'))
            'cross-origin-resource-policy': 'same-origin',
          if (!k.containsKey('content-security-policy'))
            'content-security-policy':
                "default-src 'none'; frame-ancestors 'none'; sandbox",
          if (!k.containsKey('cache-control') &&
              typ.startsWith('application/json'))
            'cache-control': 'no-store',
        },
      );
    };

/// Nur für Verwalter; sonst 403.
Future<Response> _nurVerwalter(
  Request r,
  Future<Response> Function() erlaubt,
) async => kontoVon(r).verwalter
    ? erlaubt()
    : _json({'fehler': 'Nur für Verwalter.'}, status: 403);

/// 507 Insufficient Storage – der Client bricht ab, statt es weiter zu
/// versuchen.
Response _speicherVoll() =>
    _json({'fehler': 'Der Speicher des Servers ist voll.'}, status: 507);

/// Der Körper der Anfrage als JSON; [json] ist `false`, wenn er keines
/// ist. Ein kaputter Körper endete vorher als FormatException in einer 500.
Future<({bool json, Object? k})> _jsonKoerper(Request r) async {
  try {
    return (json: true, k: jsonDecode(await r.readAsString()));
  } on FormatException {
    return (json: false, k: null);
  }
}

Response _keinJson() => _json({'fehler': 'kein JSON'}, status: 400);

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Liefert der Server keine Kartenkacheln (`PV_KARTEN=aus`), holt der
/// Browser sie beim Anbieter, wie die Geräte es dann selbst tun (#382). Die
/// Seite fragt weiter `/api/v1/karte/…`; die Weiterleitung lässt ihre
/// Inhaltsrichtlinie dann zu ([Webapi.kartenBeimAnbieter]). Nur die
/// bekannten Quellen, also kein offener Umleiter.
Response _kachelBeimAnbieter(String stil, String z, String x, String y) {
  final quelle = serverKartenquellen[stil];
  if (quelle == null) return Response.notFound('nicht da');
  return Response.found(
    'https://${quelle.host}/$z/$x/$y.png',
    headers: {
      // OSM sperrt Browser ohne Referer (#179). Eine Weiterleitung mit
      // no-referrer nähme ihn auch einer Anfrage, die ihn mitschickt.
      'referrer-policy': 'strict-origin-when-cross-origin',
      // Nicht vorhalten: Schaltet der Betreiber die Kacheln über den
      // Server wieder ein, liesse die Seite den Anbieter nicht mehr zu,
      // und gemerkte Weiterleitungen blieben leer.
      'cache-control': 'no-store',
    },
  );
}

class _Api {
  _Api(
    this.bibliotheken,
    this._beschleuniger,
    this.videofassungen,
    this._netz, {
    required this.vollbilder,
    required this.vollentwicklungen,
    required this.darktable,
    this.karte = false,
    this.teilungen,
    this.regeln,
    this.kontoname,
  });

  /// Mit wem die Alben geteilt sind (#105) – für die Albenliste; und wer
  /// seine Bibliothek in der Zeitleiste dieses Kontos zeigt (#299).
  final Albumteilungen? teilungen;

  /// Welche Alben sich selbst füllen (#298) – für die Albenliste.
  final Albumregeln? regeln;

  /// Der Name eines anderen Kontos – an den Fotos eines Partners.
  final String? Function(String konto)? kontoname;

  /// Für Overpass – nur in Tests gesetzt, sonst ein eigener je Abruf.
  final http.Client? _netz;

  final Bibliotheken bibliotheken;

  /// Für Browser, die ein Video nicht abspielen können – dieselben wie für
  /// geteilte Links.
  final Videofassungen videofassungen;

  /// Fotos in voller Auflösung für den Betrachter (#256).
  final Vollbilder vollbilder;

  /// JPEGs ohne Ort für andere Konten, einmal erzeugt (#537).
  final ohneOrtFassungen = OhneOrtFassungen();

  /// Die gewandelten JPEGs von `jpeg`, einmal erzeugt (#594).
  final jpegFassungen = JpegFassungen.neu();

  /// „JPEG – volle Grösse“ entwickelter Fotos aus dem Original (#793).
  final Vollentwicklungen vollentwicklungen;
  final DarktableEntwickler darktable;

  /// Ob der Server Kartenkacheln holt (#180, siehe [Kartenkacheln]).
  final bool karte;
  final Future<Map<String, Object?>> Function()? _beschleuniger;

  Future<Kontobereich> _bereich(Request r) => bibliotheken.fuer(kontoVon(r).id);

  /// Lebenszeichen, ohne Anmeldung – für Docker, den Reverse Proxy und
  /// Clients, die wissen wollen, wie sie sich anmelden.
  /// Mit [einrichten], wenn es noch kein Konto gibt und die Anfrage aus
  /// dem Heimnetz kommt: Dann bietet die App an, das erste anzulegen.
  Response zustand(Kontodienst konten, Oidc? oidc, {bool einrichten = false}) =>
      _json({
        'dienst': 'photo-vault',
        'protokoll': protokollFassung,
        'funktionen': {
          'konfliktpruefung': 1,
          'importplan': 2,
          'albenTeilen': 1,
          // Endgültig löschen und die Frist des Papierkorbs (#296).
          'papierkorb': 1,
          // Kommentare und „Gefällt mir“ in geteilten Alben (#297).
          'kommentare': 1,
          // 2: einen begonnenen Umzug verwerfen (#702).
          'umzug': 2,
          // Belegung je Konto und eine Grenze (#698).
          'kontingent': 1,
          'beschriftungen': 1,
          // Alben, die sich selbst füllen (#298).
          'albumregeln': 1,
          // Partnerfreigabe eingeschränkt und in der Zeitleiste (#299).
          'partnerfreigabe': 2,
          // Fotos in einem Stück, wenn die Handy-App nicht läuft (#308).
          'sofort': 1,
          // Nachlasskontakt (#300).
          'nachlass': 1,
          // Collagen (#301).
          'collage': 1,
          // Hochladen in die Fotokammer, Freigeben und Verwerfen (#336);
          // 2: auch Fotos der Bibliothek hineinlegen (#337);
          // 3: Sterne und Ablehnung beim Sichten (#345);
          // 4: Album, Schlagwörter und Ort beim Freigeben (#349).
          'fotokammer': 4,
          // Ob darktable-cli da ist (#351).
          'darktable': darktable.da ? 1 : 0,
          // XMP-Beilagen beim Hochladen aus dem Browser lesen (#524).
          'beilage': 1,
          // Plan vor dem Hochladen aus Auszügen der Dateien (#528).
          'planvorschau': 1,
          // Kartenkacheln über den Server statt direkt beim Anbieter
          // (#180, `GET /api/v1/karte/…`).
          'karte': karte ? 1 : 0,
          // Wasserzeichen in den Bildern geteilter Links (#497): Die
          // Handy-App fragt vor dem Anlegen, statt einen Link wieder
          // zurückzunehmen, den ein älterer Server ohne Zeichen anlegte.
          'wasserzeichen': 1,
          // Bildbeschreibungen auf Deutsch, von Telefon und Browser aus
          // einzuschalten (#520). Ein älterer Server kennt den Befehl nicht.
          'beschreibungenUebersetzen': 1,
          // Videos auf den Fernseher über kurzlebige Adressen (#542).
          'fernsehen': 1,
          // Mehrere Zuordnungen in einem Befehl lösen (#652). Ein älterer
          // Server kennt den Befehl nicht; der Rechner schickt dann je
          // Gesicht einen.
          'zuordnungenLoesen': 1,
          // Jahresrückblick zum Jahresende: Höhepunkte, Jahresfilm und
          // Monatsbeste in `/api/v1/jahresrueckblick/<jahr>`, die Karte
          // `/api/v1/jahresende` und die Jahrescollage (Vorlage „monate“
          // mit bis zu zwölf Fotos und `jahr`) in `POST /api/v1/collage`
          // (#684–#687). Ein älterer Server kennt nichts davon.
          'jahresrueckblick': 1,
          // Die Bearbeitung eines Videos vom Telefon, etwa eine Zeitlupe,
          // über ihr Original (#750). Ein älterer Server nähme sie als
          // eigenes Video neben den Clip; die Handy-App schickt sie dann
          // nicht.
          'videobearbeitung': 1,
          // Dieselbe Fassung eines Videos nur einmal (#769): Der Upload
          // nennt ihr Kennzeichen (`videofassung` in den Upload-Metadaten),
          // und `POST /api/v1/pruefsummen` sagt mit `videofassungen`, welche
          // Fassung über einem Clip schon liegt – ein neu eingerichtetes
          // Telefon rendert sie dann gar nicht erst.
          'videofassung': 1,
          // In Fotos zurückgesetzt (#779): `POST /api/v1/hauptversion` macht
          // im Variantenstapel das Original wieder zur Hauptversion. Ein
          // älterer Server kennt den Weg nicht; die Handy-App trägt dann
          // nur das Datum nach.
          'hauptversion': 1,
          // „JPEG – volle Grösse“ eines entwickelten Fotos aus dem
          // Original gerechnet (#793): `jpeg?entwicklung=voll`, vorher mit
          // `&pruefen=1` nach dem Stand gefragt. Ein älterer Server kennt
          // die Angabe nicht und schickt die gespeicherte Fassung mit
          // höchstens 4096 Punkten; Browser und Handy sagen das dann.
          'entwicklungVoll': 1,
        },
        'fassung': serverFassung,
        if (serverCommit.isNotEmpty) 'commit': serverCommit,
        'anmeldung': {
          'totp': konten.totpPflicht,
          'oidc': oidc != null,
          'passkeys': true,
          // Nur von dort kann die Weboberfläche verknüpfen (#182).
          if (oidc case final o?) 'weboberflaeche': '${o.e.weboberflaeche}',
        },
        if (einrichten) 'einrichten': true,
      });

  Future<Response> bibliothek(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final anzahl = await db
        .customSelect(
          'SELECT count(*) AS n FROM assets WHERE $rasterSichtbar',
          readsFrom: {db.assets},
        )
        .getSingle();
    return _json({
      'schema': db.schemaVersion,
      'protokoll': protokollFassung,
      'aufnahmen': anzahl.read<int>('n'),
    });
  }

  /// Was die Auswertung gerade tut: `laeuft` und, wenn ja, die Stufe mit
  /// ihrem Fortschritt; dazu der Beschleuniger und seine Gegenproben.
  Future<Response> auswertung(Request anfrage) async {
    final d = (await _bereich(anfrage)).auswertung;
    return _json({
      'laeuft': d.laeuft,
      'stand': d.stand?.alsJson(),
      'beschleuniger': ?await _beschleuniger?.call(),
    });
  }

  /// Stösst einen Durchgang an, ohne die Ruhezeit abzuwarten. Antwortet
  /// sofort; der Durchgang läuft im Hintergrund.
  Future<Response> auswertungAnstossen(Request anfrage) async {
    unawaited((await _bereich(anfrage)).auswertung.jetzt());
    return _json({'laeuft': true}, status: 202);
  }

  /// Die Zeitleiste seitenweise, neueste zuerst.
  ///
  /// Weiterblättern über `nach` – den Wert `weiter` der vorigen Seite –
  /// statt über eine Seitenzahl: Kommt oben etwas dazu, verrutscht eine
  /// Seitenzahl, ein Lesezeichen auf die letzte Zeile nicht. Und die
  /// Abfrage bleibt in jeder Tiefe der Bibliothek gleich schnell.
  ///
  /// Mit `favoriten=1` nur die Favoriten – für die Bibliothek der
  /// Weboberfläche, wie auf dem Telefon. Mit `archiv=1` nur das Archiv
  /// (#304); ohne beides die Zeitleiste, und in der fehlt das Archiv.
  Future<Response> aufnahmen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final anzahl = (int.tryParse(q['anzahl'] ?? '') ?? 300).clamp(1, 1000);
    final nurFavoriten = q['favoriten'] == '1';
    final nurArchiv = q['archiv'] == '1';
    final wo = nurArchiv
        ? '$rasterSichtbar AND is_archived = 1'
        : nurFavoriten
        ? '$rasterSichtbar AND is_favorite = 1'
        : zeitleisteSichtbar;
    // Für die Liste (#195) die Angaben, die die Kachel nicht braucht.
    final voll = q['voll'] == '1';
    Future<List<Map<String, Object?>>> alsJson(List<Rasterzeile> zeilen) async {
      final ids = [for (final z in zeilen) z.id];
      final mehr = voll
          ? await db.listenangaben(ids)
          : const <String, Listenangaben>{};
      // Wer es in ein geteiltes Album gelegt hat (#105) – wie im Album.
      final von = teilungen?.beitragende(kontoVon(anfrage).id, ids) ?? const {};
      return [
        for (final z in zeilen)
          {
            ...zeileAlsJson(z),
            'von': ?von[z.id]?.name,
            if (mehr[z.id] case final l?) ...listenangabenAlsJson(l),
          },
      ];
    }

    // Andere Reihenfolgen wie am Rechner (#194). Die Vorgabe blättert wie
    // bisher über ein Lesezeichen aus Zeit und Kennung; die übrigen über
    // die Stelle – für sie gibt es keinen Schlüssel, der überall passt.
    final sortierung = Rastersortierung.values
        .where((s) => s.name == q['sortierung'])
        .firstOrNull;
    if (sortierung != null && sortierung != rastersortierungVorgabe) {
      final ab = int.tryParse((q['nach'] ?? '').replaceFirst('o:', '')) ?? 0;
      final zeilen = await db
          .customSelect(
            'SELECT $rasterSpalten FROM assets WHERE $wo'
            ' ORDER BY ${sortierungSql(sortierung)}, id DESC LIMIT ? OFFSET ?',
            variables: [Variable<int>(anzahl), Variable<int>(ab)],
            readsFrom: {db.assets},
          )
          .get();
      return _json({
        'aufnahmen': await alsJson([
          for (final z in zeilen) Rasterzeile.ausZeile(z),
        ]),
        'weiter': zeilen.length < anzahl ? null : 'o:${ab + zeilen.length}',
      });
    }
    final nach = _Lesezeichen.lies(q['nach']);
    final zeilen = await db
        .customSelect(
          'SELECT $rasterSpalten FROM assets WHERE $wo'
          // Die erste Bedingung gibt dem Index eine Grenze: Am OR allein
          // ging er sonst bis zur Seite alles durch.
          '${nach == null ? '' : ' AND coalesce(datum_von,file_created_at) <= ? AND (coalesce(datum_von,file_created_at) < ? OR id < ?)'}'
          ' ORDER BY coalesce(datum_von,file_created_at) DESC, id DESC LIMIT ?',
          variables: [
            if (nach != null) ...[
              Variable<DateTime>(nach.zeit),
              Variable<DateTime>(nach.zeit),
              Variable<String>(nach.id),
            ],
            Variable<int>(anzahl),
          ],
          readsFrom: {db.assets},
        )
        .get();
    final liste = [for (final z in zeilen) Rasterzeile.ausZeile(z)];
    // Die Fotos von Partnern, die dieses Konto in seiner Zeitleiste sehen
    // will (#299) – nach demselben Lesezeichen aus jeder Bibliothek
    // geholt und eingereiht. Favoriten sind persönlich und bleiben eigen.
    final partner = nurFavoriten || nurArchiv
        ? const <_Partnerquelle>[]
        : await _partnerInZeitleiste(anfrage);
    if (partner.isEmpty) {
      return _json({
        'aufnahmen': await alsJson(liste),
        'weiter': liste.length < anzahl
            ? null
            : _Lesezeichen(liste.last.sortierZeitpunkt, liste.last.id).text,
      });
    }
    final alle = <({Rasterzeile z, _Partnerquelle? von})>[
      for (final z in liste) (z: z, von: null),
    ];
    for (final p in partner) {
      for (final z in await partnerzeilen(
        p.db,
        p.freigabe,
        anzahl: anzahl,
        nach: nach == null ? null : (zeit: nach.zeit, id: nach.id),
      )) {
        alle.add((z: z, von: p));
      }
    }
    alle.sort((a, b) {
      final c = b.z.sortierZeitpunkt.compareTo(a.z.sortierZeitpunkt);
      return c != 0 ? c : b.z.id.compareTo(a.z.id);
    });
    final seite = alle.take(anzahl).toList();
    final eigene = [
      for (final e in seite)
        if (e.von == null) e.z,
    ];
    final eigenJson = {
      for (final (i, j) in (await alsJson(eigene)).indexed) eigene[i].id: j,
    };
    // Fotos in einer Privatzone des Partners kommen ohne Ort, auch wenn er
    // ihn sonst gibt (#542).
    final zonen = {
      for (final p in partner) p: await privatzonenFuer(p.freigabe, p.db),
    };
    final mehr = <String, Listenangaben>{};
    if (voll) {
      for (final p in partner) {
        mehr.addAll(
          await p.db.listenangaben([
            for (final e in seite)
              if (identical(e.von, p)) e.z.id,
          ]),
        );
      }
    }
    Map<String, Object?> partnerzeile(Rasterzeile z, _Partnerquelle p) {
      final mitOrt = zonen[p]!.ortErlaubt(
        p.freigabe.mitOrt,
        z.latitude,
        z.longitude,
      );
      return {
        ...partnerzeileAlsJson(z, mitOrt: mitOrt),
        if (mehr[z.id] case final l?)
          ...(mitOrt
              ? listenangabenAlsJson(l)
              : zeileOhneOrt(listenangabenAlsJson(l))),
        'konto': p.freigabe.besitzer,
        'von': p.name,
      };
    }

    return _json({
      'aufnahmen': [
        for (final e in seite)
          if (e.von case final p?) partnerzeile(e.z, p) else eigenJson[e.z.id]!,
      ],
      'weiter': seite.length < anzahl
          ? null
          : _Lesezeichen(seite.last.z.sortierZeitpunkt, seite.last.z.id).text,
    });
  }

  /// Die Partner, deren Fotos das Konto der Anfrage in seiner Zeitleiste
  /// sehen will (#299).
  Future<List<_Partnerquelle>> _partnerInZeitleiste(Request anfrage) async {
    final t = teilungen;
    if (t == null) return const [];
    final quellen = <_Partnerquelle>[];
    for (final f in t.freigabenMit(kontoVon(anfrage).id)) {
      if (!f.inZeitleiste) continue;
      final name = kontoname?.call(f.besitzer);
      if (name == null) continue;
      try {
        final bereich = await bibliotheken.fuer(f.besitzer);
        quellen.add(_Partnerquelle(f, bereich.bibliothek, name));
      } catch (e) {
        // Eine Bibliothek, die sich nicht öffnen lässt, darf die eigene
        // Zeitleiste nicht mitreissen.
        protokoll('Bibliothek eines Partners nicht geöffnet: $e');
      }
    }
    return quellen;
  }

  /// `?bisher=…&warten=25` → `{stand}`: ob sich geändert hat, was die
  /// Weboberfläche zeigt (#329).
  ///
  /// Mit `warten` (Sekunden, höchstens 30) hält die Anfrage an, bis der Stand
  /// von `bisher` abweicht oder die Zeit um ist. Anders als die Änderungen des
  /// Abgleichs trägt die Antwort keine Zeilen, denn der Browser hält keine
  /// Kopie, und sie zählt die Bibliotheken der Partner in der eigenen
  /// Zeitleiste mit. Der Stand ist nur zum Vergleichen da: Fällt ein Partner
  /// weg, wird er nicht grösser, aber ein anderer.
  Future<Response> ansichtsstand(Request anfrage) async {
    final q = anfrage.url.queryParameters;
    final bisher = q['bisher'];
    final warten = Duration(
      seconds: (int.tryParse(q['warten'] ?? '') ?? 0).clamp(0, 30),
    );
    final quellen = [
      (await _bereich(anfrage)).bibliothek,
      for (final p in await _partnerInZeitleiste(anfrage)) p.bibliothek,
    ];
    bool schliesst() => quellen.any((b) => b.wirdGeschlossen);
    Future<String> stand() async =>
        [for (final b in quellen) await b.protokoll.stand()].join('.');
    try {
      final ende = DateTime.now().add(warten);
      var jetzt = await stand();
      while (jetzt == bisher && !schliesst() && DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (!schliesst()) jetzt = await stand();
      }
      if (schliesst()) {
        return _json({'fehler': 'Server wird beendet.'}, status: 503);
      }
      return _json({'stand': jetzt});
    } catch (_) {
      // Wie bei den Änderungen des Abgleichs: Die Datenbank kann genau
      // zwischen Prüfung und Abfrage geschlossen werden.
      if (schliesst()) {
        return _json({'fehler': 'Server wird beendet.'}, status: 503);
      }
      rethrow;
    }
  }

  /// Wie viele Aufnahmen die Zeitleiste je Monat zeigt, neueste zuerst –
  /// für den Ziehregler im Browser (#278). Er kennt so die ganze Zeitleiste,
  /// auch was noch nicht geladen ist. Die Monate in der Ortszeit des
  /// Servers, wie `aufgenommen` in jeder Zeile (siehe zeilen_json.dart).
  Future<Response> zeitleistenmonate(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final je = <String, int>{};
    Future<void> zaehle(
      AppDatabase db,
      String bedingung,
      List<Variable<Object>> werte,
    ) async {
      for (final z
          in await db
              .customSelect(
                "SELECT CASE WHEN datum_von IS NOT NULL THEN strftime('%Y',datum_von,'unixepoch') || '-' || CASE WHEN datum_genauigkeit IN ('jahr','zeitraum') THEN '00' ELSE strftime('%m',datum_von,'unixepoch') END ELSE strftime('%Y-%m',file_created_at,'unixepoch','localtime') END "
                'AS m, COUNT(*) AS n FROM assets WHERE $zeitleisteSichtbar$bedingung '
                'GROUP BY m',
                variables: werte,
                readsFrom: {db.assets},
              )
              .get()) {
        final m = z.read<String>('m');
        je[m] = (je[m] ?? 0) + z.read<int>('n');
      }
    }

    await zaehle(db, '', const []);
    // Mit den Fotos der Partner, wie die Zeitleiste sie zeigt (#299) – nur
    // in der gewohnten Reihenfolge, sonst fehlen sie dort.
    final sortierung = anfrage.url.queryParameters['sortierung'];
    final mitPartnern =
        sortierung == null || sortierung == rastersortierungVorgabe.name;
    for (final p
        in mitPartnern
            ? await _partnerInZeitleiste(anfrage)
            : const <_Partnerquelle>[]) {
      final b = freigabeBedingung(
        ab: p.freigabe.ab,
        personen: p.freigabe.personen,
      );
      await zaehle(p.db, b.sql, b.werte);
    }
    final monate = je.keys.toList()..sort((a, b) => b.compareTo(a));
    return _json({
      'monate': [
        for (final m in monate) {'monat': m, 'anzahl': je[m]},
      ],
    });
  }

  /// Die Reisen mit Zeitraum, Anzahl und Titelbild – für den Browser.
  /// Reisen und Aktivitäten für die Seite „Reisen“ im Browser – dieselbe
  /// Rechnung wie auf dem Telefon (siehe reiseuebersicht.dart im Kern).
  /// `sprache` bestimmt die Ländernamen.
  Future<Response> reisen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final sprache = _sprache(anfrage);
    return _json({
      'reisen': [for (final k in await reisekarten(db)) _reiseJson(k, sprache)],
      'aktivitaeten': [
        for (final k in await aktivitaetskarten(db))
          _aktivitaetJson(k, sprache),
      ],
    });
  }

  Future<Response> reiseAufnahmen(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final r = await db.reise(id);
    if (r == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final sprache = _sprache(anfrage);
    final aufnahmen = await db.aufnahmenDerReise(id);
    return _json({
      'reise': {
        'id': r.id,
        'name': r.name,
        'von': r.von.toIso8601String(),
        'bis': r.bis.toIso8601String(),
        'notiz': r.notiz,
        'art': r.art,
        'anzahl': aufnahmen.length,
      },
      'aktivitaeten': [
        for (final k in await aktivitaetskarten(db, reiseId: id))
          _aktivitaetJson(k, sprache),
      ],
      'aufnahmen': [
        for (final a in aufnahmen) zeileAlsJson(Rasterzeile.aus(a)),
      ],
    });
  }

  /// Eine Aktivität: Angaben, Route aus den verorteten Aufnahmen, Strecke
  /// darauf und die Aufnahmen selbst.
  Future<Response> aktivitaet(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final a = await aktivitaetsansicht(db, id);
    if (a == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final k = a.aktivitaet;
    final reise = a.reise;
    return _json({
      'aktivitaet': {
        'id': k.id,
        'name': k.name,
        'art': k.art,
        'von': k.von.toIso8601String(),
        'bis': k.bis.toIso8601String(),
        'notiz': k.notiz,
        'reise': reise == null ? null : {'id': reise.id, 'name': reise.name},
        'anzahl': a.aufnahmen.length,
        'streckeKm': a.streckeKm,
        'ort': _ortJson(a.ort, _sprache(anfrage)),
      },
      'route': [
        for (final p in a.route)
          {
            'id': p.id,
            'breite': p.breite,
            'laenge': p.laenge,
            'zeit': p.zeit.toIso8601String(),
          },
      ],
      // Kompakt wie im Befehl: [breite, länge, höhe, zeit in ms].
      'spuren': [
        for (final x in a.spuren)
          {
            'id': x.spur.id,
            'name': x.spur.name,
            'laengeKm': x.spur.laengeKm,
            'aufstieg': ?x.spur.aufstieg,
            'abstieg': ?x.spur.abstieg,
            'punkte': [
              for (final p in x.punkte)
                [p.breite, p.laenge, p.hoehe, p.zeit?.millisecondsSinceEpoch],
            ],
          },
      ],
      'aufnahmen': [
        for (final x in a.aufnahmen) zeileAlsJson(Rasterzeile.aus(x)),
      ],
    });
  }

  /// Welche Spuren der Server kennt – ein verbundener Rechner reicht nach,
  /// was hier fehlt (spuren_nachreichen.dart).
  Future<Response> spurkennungen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    return _json({
      'kennungen': [for (final s in await db.alleSpuren()) s.id],
    });
  }

  /// Gipfel, Hütten und Quellen in einem Ausschnitt – für die Landschaft
  /// in Browser und Handy. Wie am Rechner zuerst aus der Bibliothek, sonst
  /// von Overpass, und dann gemerkt (`wanderobjekteAusBibliothek`).
  ///
  /// Höchstens zwei Grad je Richtung: Mehr fasst keine Tour, und eine
  /// grössere Frage ginge an einen ehrenamtlichen Dienst.
  Future<Response> wanderobjekte(Request anfrage) async {
    final q = anfrage.url.queryParameters;
    double? zahl(String n) => double.tryParse(q[n] ?? '');
    final sued = zahl('sued'), west = zahl('west');
    final nord = zahl('nord'), ost = zahl('ost');
    if (sued == null ||
        west == null ||
        nord == null ||
        ost == null ||
        sued < -90 ||
        nord > 90 ||
        west < -180 ||
        ost > 180 ||
        nord <= sued ||
        ost <= west ||
        nord - sued > 2 ||
        ost - west > 2) {
      return Response(400);
    }
    final db = (await _bereich(anfrage)).bibliothek.db;
    final punkte = await wanderobjekteAusBibliothek(
      db,
      sued: sued,
      west: west,
      nord: nord,
      ost: ost,
      netz: _netz,
    );
    return _json({
      'punkte': [
        for (final p in punkte)
          {
            'osmId': p.osmId,
            'art': p.art.name,
            'breite': p.breite,
            'laenge': p.laenge,
            'name': ?p.name,
            'hoehe': ?p.hoehe,
          },
      ],
    });
  }

  String _sprache(Request anfrage) =>
      anfrage.url.queryParameters['sprache'] == 'en' ? 'en' : 'de';

  /// Der Ort als Zeile ohne den Zusatz „weitere Orte“ – den setzt der
  /// Browser in seiner Sprache, er bekommt nur die Zahl.
  Map<String, Object?>? _ortJson(Ortsbezug? b, String sprache) {
    if (b == null) return null;
    final text = ortszeileText(
      (
        ort: b.ort,
        region: b.region,
        land: b.land,
        weitereOrte: 0,
        aufnahmen: b.aufnahmen,
      ),
      sprache,
      (_) => '',
    );
    return text == null ? null : {'text': text, 'weitere': b.weitereOrte};
  }

  Map<String, Object?> _reiseJson(Reisekarte k, String sprache) => {
    'id': k.reise.id,
    'name': k.reise.name,
    'von': k.reise.von.toIso8601String(),
    'bis': k.reise.bis.toIso8601String(),
    'art': k.reise.art,
    'anzahl': k.anzahl,
    'titelbild': k.titelbild?.id,
    'ort': _ortJson(k.ort, sprache),
  };

  Map<String, Object?> _aktivitaetJson(Aktivitaetskarte k, String sprache) => {
    'id': k.aktivitaet.id,
    'name': k.aktivitaet.name,
    'art': k.aktivitaet.art,
    'von': k.aktivitaet.von.toIso8601String(),
    'bis': k.aktivitaet.bis.toIso8601String(),
    'reiseId': k.aktivitaet.reiseId,
    'reisename': k.reisename,
    'anzahl': k.anzahl,
    'titelbild': k.titelbild?.id,
    'ort': _ortJson(k.ort, sprache),
  };

  /// Die Aufnahmen mit Ort als Punkte für die Karte im Browser, bei
  /// `?zoom=` zusammengefasst wie auf dem Telefon (siehe [kartengruppen]).
  /// Die Kennzahlen der Analyseseite des Rechners (LibraryStats) in Zahlen,
  /// damit der Browser dieselbe Statistik zeigt: Anzahl, Speicher, Aufnahmen
  /// je Jahr und Monat, häufigste Kameras.
  Future<Response> statistik(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final s = await db.loadLibraryStats();
    return _json({
      'insgesamt': s.totalCount,
      'fotos': s.imageCount,
      'videos': s.videoCount,
      'favoriten': s.favoriteCount,
      'papierkorb': s.trashedCount,
      'gesperrt': s.lockedCount,
      'bytes': s.totalSizeBytes,
      'proJahr': {for (final e in s.countsByYear.entries) '${e.key}': e.value},
      'proMonat': {
        for (final e in s.countsByMonth.entries) '${e.key}': e.value,
      },
      'kameras': [
        for (final k in s.topCameras) {'name': k.label, 'anzahl': k.count},
      ],
    });
  }

  /// Duplikatgruppen wie auf dem Rechner: dieselbe Suche
  /// ([findDuplicateGroups]) auf den Bildeinbettungen der Bibliothek, in
  /// einem eigenen Isolate, und je Gruppe das Foto, das die Regeln aus
  /// duplicate_selection.dart behalten würden.
  Future<Response> duplikate(Request anfrage) async {
    final schwelle =
        double.tryParse(anfrage.url.queryParameters['schwelle'] ?? '') ?? 0.92;
    if (schwelle < 0.5 || schwelle > 1) {
      return _json({'fehler': 'schwelle'}, status: 400);
    }
    final db = (await _bereich(anfrage)).bibliothek.db;
    final d = await _duplikate(db, schwelle);
    return _json({
      'einbettungen': d.einbettungen,
      'ausnahmen': d.ausnahmen,
      'schwelle': d.schwelle,
      'gruppen': [
        for (final g in d.gruppen)
          {
            'aufnahmen': [
              for (final a in g.aufnahmen) zeileAlsJson(Rasterzeile.aus(a)),
            ],
            'behalten': g.behalten.id,
            'loeschbar': [for (final a in g.loeschbar) a.id],
          },
      ],
    });
  }

  /// Die Aufräumlisten wie am Rechner (#723): was jede noch anbietet, mit
  /// Platz in Bytes, und die Monate für „Monat für Monat“. Was ein Gerät
  /// behalten hat, fehlt hier schon – das Behalten wird abgeglichen.
  Future<Response> aufraeumen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final zahlen = await db.aufraeumzahlen();
    return _json({
      'listen': {
        for (final MapEntry(key: l, value: z) in zahlen.entries)
          l.name: {'anzahl': z.anzahl, 'bytes': z.bytes},
      },
      'monate': [
        for (final m in await db.aufraeummonate())
          {'jahr': m.jahr, 'monat': m.monat, 'anzahl': m.anzahl},
      ],
    });
  }

  /// Die Aufnahmen einer Aufräumliste, in der Reihenfolge des Rechners;
  /// für „Monat für Monat“ mit `jahr` und `monat`.
  Future<Response> aufraeumliste(Request anfrage, String liste) async {
    final l = Aufraeumliste.values.asNameMap()[liste];
    if (l == null) return _json({'fehler': 'liste'}, status: 404);
    final q = anfrage.url.queryParameters;
    final db = (await _bereich(anfrage)).bibliothek.db;
    final posten = await db.aufraeumliste(
      l,
      jahr: int.tryParse(q['jahr'] ?? ''),
      monat: int.tryParse(q['monat'] ?? ''),
    );
    return _json({
      'liste': l.name,
      'aufnahmen': [
        for (final a in posten)
          {...zeileAlsJson(Rasterzeile.aus(a)), 'bytes': a.fileSizeBytes},
      ],
    });
  }

  /// Die letzte Suche je Bibliothek: Sie braucht bei 100.000 Fotos rund
  /// 18 Sekunden, und die Seite fragt nach jeder Entscheidung neu. Gültig,
  /// solange sich Einbettungen und Ausnahmen nicht ändern, höchstens
  /// [_duplikateGueltig] lang: Sterne und Beschreibungen zählen dort mit.
  final _duplikatsuche =
      Expando<
        ({
          int stand,
          double schwelle,
          Set<String> ausnahmen,
          DateTime zeit,
          Duplikatergebnis ergebnis,
        })
      >();
  static const _duplikateGueltig = Duration(minutes: 10);

  /// Die Suche, die gerade je Bibliothek läuft (#594). Höchstens eine: Bis
  /// 3.84 startete jede gleichzeitige Anfrage – ein Doppelklick, ein
  /// zweiter Tab, Handy und Browser – ihre eigene, je rund 18 Sekunden und
  /// 200 MB bei 100.000 Fotos. Wer wartet, findet danach meist das fertige
  /// Ergebnis vor.
  final _duplikatlauf = Expando<Future<void>>();

  Future<Duplikatergebnis> _duplikate(AppDatabase db, double schwelle) async {
    for (var l = _duplikatlauf[db]; l != null; l = _duplikatlauf[db]) {
      await l;
    }
    final fertig = Completer<void>();
    _duplikatlauf[db] = fertig.future;
    try {
      final ausnahmen = await db.duplikatAusnahmeSchluessel();
      final alt = _duplikatsuche[db];
      if (alt != null &&
          alt.stand == db.embeddingsGeneration &&
          alt.schwelle == schwelle &&
          DateTime.now().difference(alt.zeit) < _duplikateGueltig &&
          alt.ausnahmen.length == ausnahmen.length &&
          alt.ausnahmen.containsAll(ausnahmen)) {
        return alt.ergebnis;
      }
      final stand = db.embeddingsGeneration;
      final ergebnis = await sucheDuplikate(db, schwelle);
      _duplikatsuche[db] = (
        stand: stand,
        schwelle: schwelle,
        ausnahmen: ausnahmen,
        zeit: DateTime.now(),
        ergebnis: ergebnis,
      );
      return ergebnis;
    } finally {
      _duplikatlauf[db] = null;
      fertig.complete();
    }
  }

  /// Liest das Aufnahmedatum aus einer Datei der Bibliothek, für die
  /// Prüfung „Aufnahmedaten“ (#203). `null`, wenn die Datei fehlt.
  Future<Datumsbefund?> Function(String) _datumsleser(Bibliothek b) =>
      (pfad) async {
        final datei = b.pfade.absolute(pfad);
        if (!await datei.exists()) return null;
        return b.importe.pruefeAufnahmedatum(datei);
      };

  static Map<String, Object?> _vorschlagAlsJson(Datumsvorschlag v) => {
    'bisher': v.bisher.toIso8601String(),
    'bisherGeschaetzt': v.bisherGeschaetzt,
    'neu': v.neu.toUtc().toIso8601String(),
    'geschaetzt': v.geschaetzt,
    'quelle': v.quelle.name,
  };

  /// Die Aufnahmen, deren Dateiname ein anderes Datum nennt als die Zeile
  /// (#203), mit dem, was gelten sollte. Übernommen wird über den Befehl
  /// `aufnahmedatenSetzen`, wie am Rechner.
  Future<Response> aufnahmedaten(Request anfrage) async {
    final b = (await _bereich(anfrage)).bibliothek;
    final vorschlaege = await datumsvorschlaege(
      b.db,
      leseDatei: _datumsleser(b),
    );
    final ids = [for (final v in vorschlaege) v.id];
    final zeilen = <String, AssetData>{};
    for (var i = 0; i < ids.length; i += 500) {
      final stueck = ids.sublist(i, (i + 500).clamp(0, ids.length));
      for (final a in await (b.db.select(
        b.db.assets,
      )..where((t) => t.id.isIn(stueck))).get()) {
        zeilen[a.id] = a;
      }
    }
    return _json({
      'vorschlaege': [
        for (final v in vorschlaege)
          if (zeilen[v.id] case final a?)
            {
              'aufnahme': zeileAlsJson(Rasterzeile.aus(a)),
              ..._vorschlagAlsJson(v),
            },
      ],
    });
  }

  /// Alles, was die Info-Ansicht des Rechners zu einer Aufnahme zeigt:
  /// Datei, Kamera, Ort, Personen, Schlagwörter, Alben, Beschreibung, Serie.
  /// Die Rasterzeile liegt darunter, damit der Browser dieselben Schlüssel
  /// wie in den Listen sieht; `ort` und `kamera` werden hier ausführlicher.
  Future<Response> angaben(Request anfrage, String id) async {
    final b = (await _bereich(anfrage)).bibliothek;
    final db = b.db;
    final angaben = await aufnahmeangaben(db, id);
    if (angaben == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final a = angaben.aufnahme;
    // Nennt der Dateiname ein anderes Datum, das gelten sollte (#203)?
    final datumsvorschlag = await datumsvorschlagFuer(
      db,
      id,
      leseDatei: _datumsleser(b),
    );
    // Die Fassungen eines Formatstapels (#374), zum gezielten Herunterladen.
    final formate = a.isStackCover && istFormatstapel(a.stackId)
        ? ([
            for (final f in await db.assetsInStack(a.stackId!))
              if (!f.isTrashed && !f.isLocked) f,
          ]..sort(vergleicheFassungen))
        : const <AssetData>[];
    return _json({
      ...zeileAlsJson(Rasterzeile.aus(a)),
      'importiert': a.importedAt.toIso8601String(),
      'bytes': a.fileSizeBytes,
      'format': a.dateiformat,
      'beschreibung': a.description,
      // In der Sprache der Oberfläche, wie auf dem Telefon.
      'kiBeschreibung': kiBeschreibungIn(a, deutsch: _sprache(anfrage) == 'de'),
      'text': a.ocrText,
      'transkript': a.transkript,
      'datumGeschaetzt': a.datumGeschaetzt,
      if (datumsvorschlag != null)
        'datumsvorschlag': _vorschlagAlsJson(datumsvorschlag),
      'bearbeitet': angaben.bearbeitet,
      // Von der Gesichtssuche ausgenommen (#191) – für den Schalter im
      // Betrachter.
      'gesichtssucheAus': a.faceScanExcluded,
      'kamera': {
        'hersteller': a.cameraMake,
        'modell': a.cameraModel,
        'objektiv': a.lensModel,
        'brennweite': a.focalLengthMm,
        'brennweite35': a.focalLength35mm,
        'blende': a.fNumber,
        'iso': a.iso,
        'belichtung': a.exposureTimeSeconds,
        'korrektur': a.exposureBiasEv,
      },
      // Urheber und Rechte (#542), aus der Datei oder der Vorlage.
      'urheber': a.urheber,
      'rechte': a.rechte,
      // Woher eine übernommene Aufnahme stammt (#700).
      if (Herkunft.aus(a.herkunft) case final h?)
        'herkunft': {
          'art': h.art,
          'name': h.name,
          'album': ?h.albumName,
          'am': h.am.toUtc().toIso8601String(),
        },
      if (a.latitude != null && a.longitude != null)
        'ort': {
          'breite': a.latitude,
          'laenge': a.longitude,
          'land': landAnzeige(a.locationCountry, _sprache(anfrage)),
          'region': a.locationState,
          'stadt': a.locationCity,
          'geerbt': a.ortGeerbt,
        },
      // Ein Name ohne Koordinaten, etwa ein angenommener Ortsvorschlag, den
      // das Ortsverzeichnis nicht kennt (#484). Eigener Schlüssel: Wer
      // `ort` liest, rechnet mit Koordinaten.
      if ((a.latitude == null || a.longitude == null) &&
          (a.locationCity ?? '').isNotEmpty)
        'ortOhneKoordinaten': {
          'land': landAnzeige(a.locationCountry, _sprache(anfrage)),
          'region': a.locationState,
          'stadt': a.locationCity,
        },
      'personen': [
        for (final p in angaben.personen) {'id': p.id, 'name': p.name},
      ],
      // Die benannten Tiere (#542) – nur zum Anzeigen, wie die Personen.
      'tiere': [
        for (final t in angaben.tiere)
          {'id': t.id, 'name': t.name, 'art': t.art},
      ],
      // Jedes Gesicht für sich – zum Benennen und Ändern (Issue #166).
      'gesichter': [
        for (final (:gesicht, :person)
            in await gesichtsuebersicht.gesichterDerAufnahme(db, id))
          {
            'id': gesicht.id,
            'ausschnitt': gesicht.cropRelativePath,
            'kasten': gesichtskasten(gesicht),
            'person': person == null
                ? null
                : {'id': person.id, 'name': person.name},
            if (gesicht.isIgnored) 'beiseite': true,
          },
      ],
      'schlagwoerter': [
        for (final t in angaben.schlagwoerter) {'id': t.id, 'name': t.name},
      ],
      'alben': [
        for (final b in angaben.alben) {'id': b.id, 'name': b.name},
      ],
      if (formate.length > 1)
        'formate': [
          for (final f in formate)
            {
              'id': f.id,
              'name': f.originalFileName,
              'format': assetFormatLabel(f),
              'bytes': f.fileSizeBytes,
            },
        ],
    });
  }

  /// Die Aufnahmen einer Serie (eines Stapels), Titelbild zuerst – im
  /// Raster steht nur das Titelbild, der Rest öffnet sich hierüber. Mit der
  /// Grösse jeder Datei (`bytes`): Die Wahl der Hauptversion unterscheidet
  /// gleich benannte Fassungen daran (#775).
  Future<Response> serie(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    // Varianten heissen `variante:…`; der Browser schickt den Doppelpunkt
    // als %3A, und der Router reicht ihn so weiter (#219).
    final sichtbar = await serieZumAnsehen(db, Uri.decodeComponent(id));
    if (sichtbar.isEmpty) return _json({'fehler': 'unbekannt'}, status: 404);
    return _json({
      'aufnahmen': [
        for (final a in sichtbar)
          {
            ...zeileAlsJson(Rasterzeile.aus(a)),
            if (a.fileSizeBytes > 0) 'bytes': a.fileSizeBytes,
          },
      ],
    });
  }

  /// Der Stammbaum um eine Person, wie der Rechner ihn zeigt: dasselbe
  /// Geflecht aus dem Kern ([geflechtUm]) – Haushalte je Generationsband
  /// und die Elternhäuser jeder Person. Gezeichnet wird im Browser.
  ///
  /// Ohne `fokus` die zuletzt am Rechner gewählte Person, sonst die erste
  /// mit Verwandtschaft; alle Personen kommen für die Auswahl mit. Ebenso
  /// `oben`, `unten` und `kreis` – wie weit der Baum reicht (#233); was
  /// gilt, steht in `optionen`.
  Future<Response> stammbaum(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final s = await stammbaumansicht(
      db,
      fokus: q['fokus'],
      oben: int.tryParse(q['oben'] ?? ''),
      unten: int.tryParse(q['unten'] ?? ''),
      kreis: q['kreis'],
    );
    final optionen = {
      'oben': s.umfang.oben,
      'unten': s.umfang.unten,
      'kreis': s.umfang.kreis.name,
      'maxGenerationen': geflechtMaxGenerationen,
    };
    final g = s.geflecht;
    if (g == null) {
      return _json({
        'fokus': null,
        'personen': [],
        'haushalte': [],
        'optionen': optionen,
      });
    }
    return _json({
      'fokus': s.fokus,
      'optionen': optionen,
      'personen': [
        for (final p in s.personen)
          {
            'id': p.id,
            'name': p.name,
            'geburt': p.geburtsdatum?.toIso8601String(),
            'tod': p.sterbedatum?.toIso8601String(),
            'bild': p.coverFaceCropPath,
            'geschlecht': p.geschlecht,
            'verwandt': s.verwandt.contains(p.id),
            // Was auf dem Schild steht, für alle im Bild – wie am Rechner
            // (#234). Die Bezeichnung setzt der Browser in seiner Sprache.
            if (s.schilder[p.id] case final x?) ...{
              'lebensspanne': x.lebensspanne,
              if (x.grad != null) 'grad': _gradJson(x.grad!),
              if (x.umweg case final u?)
                'umweg': {
                  'name': u.ueber.name,
                  'geschlecht': u.ueber.geschlecht,
                  'schritt': _gradJson(u.schritt),
                  'ueberGrad': _gradJson(u.ueberGrad),
                },
            },
          },
      ],
      'familienname': s.familienname,
      'haushalte': [
        for (final h in g.haushalte)
          {'id': h.id, 'personen': h.personen, 'band': g.band[h.id]},
      ],
      'elternhaeuser': g.elternhaeuserVon,
      'weitereOben': [
        for (final e in g.weitereOben.entries)
          if (e.value) e.key,
      ],
      'weitereUnten': [
        for (final e in g.weitereUnten.entries)
          if (e.value) e.key,
      ],
      'verschwiegen': g.verschwiegen,
      // Die Plätze, wie der Rechner sie rechnet (siehe stammbaumansicht).
      if (s.plan case final plan?)
        'plan': {
          'breite': plan.breite,
          'hoehe': plan.hoehe,
          'stammX': plan.stammX,
          // Die Zahlen, aus denen der Rechner das Schild baut – der
          // Browser malt danach dasselbe Schild (#234).
          'schild': _schildmasseJson,
          'schilder': [
            for (final x in plan.schilder)
              {
                'id': x.personId,
                'x': x.links,
                'y': x.oben,
                'b': x.breite,
                'h': x.hoehe,
              },
          ],
          'aeste': [
            for (final a in plan.aeste)
              {
                'id': a.personId,
                'x1': a.vonX,
                'y1': a.vonY,
                'x2': a.nachX,
                'y2': a.nachY,
                'ranke': rankenGroesse(a),
              },
          ],
          'paare': [
            for (final b in plan.baender)
              {'x1': b.vonX, 'x2': b.nachX, 'y': b.y},
          ],
        },
    });
  }

  /// Ein Verwandtschaftsgrad, wie ihn der Browser in Worte fasst –
  /// dieselbe Form wie beim Lebensbaum.
  static Map<String, Object?> _gradJson(Grad x) => {
    'art': x.art.name,
    if (x.aufwaerts != 0) 'aufwaerts': x.aufwaerts,
    if (x.abwaerts != 0) 'abwaerts': x.abwaerts,
    if (x.halb) 'halb': true,
    if (x.elternArt != null) 'elternArt': x.elternArt!.name,
  };

  static final Map<String, double> _schildmasseJson = () {
    const m = Schildmasse();
    return {
      'rundung': m.rundung,
      'randStark': m.randStark,
      'randSchwach': m.randSchwach,
      'polsterX': m.polsterX,
      'polsterY': m.polsterY,
      'schriftName': m.schriftName,
      'schriftNeben': m.schriftNeben,
      'portraitRadius': m.portraitRadius,
      'portraitAbstand': m.portraitAbstand,
      'zeichenGroesse': m.zeichenGroesse,
    };
  }();

  /// Die Einstellungen, die in der Bibliothek stehen und damit für jedes
  /// verbundene Gerät gelten – geändert wird über die Befehle.
  /// Die Regeln für neue Fotos, und was das Formular zur Auswahl braucht.
  /// Geändert wird über die Befehle, wie am Rechner.
  Future<Response> autoregeln(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final schlagwoerter = await db.alleTags();
    return _json({
      'regeln': [
        for (final r in await db.allAutomationRules())
          {
            'id': r.id,
            'name': r.name,
            'ausloeser': r.triggerType,
            'breite': r.regionCenterLat,
            'laenge': r.regionCenterLon,
            'umkreisKm': r.regionRadiusKm,
            'begriff': r.aiTagTerm,
            'von': r.dateFrom?.toIso8601String(),
            'bis': r.dateTo?.toIso8601String(),
            'album': r.targetAlbumId,
            'favorit': r.autoFavorite,
            'archivieren': r.autoArchive ?? false,
            'schlagwoerter': await db.tagIdsForAutomationRule(r.id),
          },
      ],
      'alben': [
        for (final a in await db.alleAlben()) {'id': a.id, 'name': a.name},
      ],
      'schlagwoerter': [
        for (final s in schlagwoerter) {'id': s.id, 'name': s.name},
      ],
      'kiBegriffe': [
        for (final v in await db.select(db.aiTagVocabulary).get()) v.term,
      ],
    });
  }

  /// Wendet eine Regel auf die vorhandenen Fotos an. Mit `?probe=1` sagt es
  /// nur, wie viele es träfe: Das lässt sich nicht zurücknehmen, also soll
  /// man die Zahl vorher sehen.
  Future<Response> regelAufVorhandene(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    AutomationRuleData? regel;
    for (final r in await db.allAutomationRules()) {
      if (r.id == id) regel = r;
    }
    if (regel == null) return _json({'fehler': 'Regel unbekannt'}, status: 404);
    return _json({
      'treffer': anfrage.url.queryParameters['probe'] == '1'
          ? (await regelTreffer(db, regel)).length
          : await regelAnwenden(db, regel),
    });
  }

  Future<Response> einstellungen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final e = await bibliothekseinstellungen(db);
    Map<String, Object?> filter;
    try {
      filter = (await db.erinnerungsfilter()).alsJson();
    } on Object {
      filter = {
        'fassung': 1,
        'personen': <String>[],
        'alben': <String>[],
        'zeitraeume': <Object>[],
        'beschaedigt': true,
      };
    }
    return _json({
      'papierkorbLeeren': e.papierkorbLeeren,
      'papierkorbTage': e.papierkorbTage,
      'gesichtsschwelle': e.gesichtsschwelle,
      'vorschlaegeAb': e.vorschlaegeAb,
      'auswertenNachImport': e.auswertenNachImport,
      'sucheUebersetzen': e.sucheUebersetzen,
      'beschreibungenUebersetzen': e.beschreibungenUebersetzen,
      'angabenSchuetzen': e.angabenSchuetzen,
      'formateStapeln': e.formateStapeln,
      'erinnerungsfilter': filter,
    });
  }

  /// Was der Browser zum Entwickeln braucht: die gespeicherten Regler –
  /// unter den Spaltennamen, die `entwicklungSpeichern` erwartet –, aus
  /// welcher Datei er rechnet, und Tonkurve und Farbwürfel als fertige
  /// Texturen. Die Tabellen baut derselbe Code wie am Rechner
  /// (develop_color.dart); der Browser schlägt nur nach, wie der Shader.
  ///
  /// Rohformate und HEIC kann ein Browser nicht lesen: Er rechnet dann aus
  /// der Vorschau (`quelle: vorschau`).
  Future<Response> entwickeln(Request anfrage, String id) async {
    final b = (await _bereich(anfrage)).bibliothek;
    final db = b.db;
    final a = await db.assetById(id);
    if (a == null || a.isLocked || a.type != 'IMAGE') {
      return _json({'fehler': 'unbekannt'}, status: 404);
    }
    final e = await db.developSettingsForAsset(id);
    final format =
        (a.dateiformat ?? p.extension(a.originalFileName).replaceFirst('.', ''))
            .toLowerCase();
    final browserTauglich = const {
      'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', //
    }.contains(format);

    final kurve = toneCurveAus(e?.toneCurveJson);
    final mischer = colorMixerAus(e?.colorMixerJson);
    // Mit `/`, auch wenn ein Windows-Rechner vor 3.90 `luts\…` schrieb
    // (#739). Eine fehlende oder kaputte Tabelle wirkt eben nicht.
    final lutPfad = farbtabellenpfad(e?.lutPath);
    final lut = (e?.lutStrength ?? 0) > 0
        ? await ladeFarbtabelle(b.pfade, lutPfad)
        : null;
    return _json({
      'aufnahme': zeileAlsJson(Rasterzeile.aus(a)),
      'quelle': browserTauglich ? 'original' : 'vorschau',
      'entwickelt': a.developedRelativePath != null,
      'masken': (await db.masksForAsset(a.id)).length,
      'einstellungen': e == null
          ? null
          : {
              'exposure': e.exposure,
              'temperature': e.temperature,
              'tint': e.tint,
              'contrast': e.contrast,
              'shadows': e.shadows,
              'highlights': e.highlights,
              'sharpness': e.sharpness,
              'noise_reduction': e.noiseReduction,
              'clarity': e.clarity,
              'vignette': e.vignette,
              'dehaze': e.dehaze,
              'structure': e.structure,
              'grain': e.grain,
              'defringe_purple': e.defringePurple,
              'defringe_green': e.defringeGreen,
              'lens_distortion': e.lensDistortion,
              'lens_vignetting': e.lensVignetting,
              'lens_tca_red': e.lensTcaRed,
              'lens_tca_blue': e.lensTcaBlue,
              'lut_path': lutPfad,
              'lut_strength': e.lutStrength,
              'lens_correction_enabled': e.lensCorrectionEnabled,
              'tone_curve_json': e.toneCurveJson,
              'color_mixer_json': e.colorMixerJson,
              // Der Zuschnitt vom Rechner (#429): Der Browser schneidet das
              // gerechnete Bild wie schneideEntwicklung und schickt ihn
              // beim Speichern unverändert zurück.
              'crop_json': e.cropJson,
            },
      if (!kurve.istNeutral)
        'kurve': base64Encode(packCurveLutForTexture(buildCurveLut(kurve))),
      if (!mischer.istNeutral || lut != null) ...{
        'wuerfel': base64Encode(
          packColorCubeForTexture(
            buildColorCube(mischer, lut: lut, lutStaerke: e?.lutStrength ?? 1),
          ),
        ),
        'wuerfelKante': colorCubeSize,
      },
    });
  }

  /// Der Lebensbaum, wie ihn der Rechner zeichnet: dieselbe Anordnung aus
  /// dem Kern (lebensbaumplan/passendeVorlage bzw. das Familienbild aus
  /// dem Geflecht), die Vorlage mit ihren Flächen und Farben, und je Person
  /// was auf ihrem Schild steht. Die Verwandtschaft kommt als Grad – die
  /// Bezeichnung („Großmutter“) setzt der Browser in seiner Sprache.
  ///
  /// Ohne Angaben gilt, was am Rechner zuletzt eingestellt war.
  Future<Response> lebensbaum(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final l = await lebensbaumansicht(
      db,
      fokus: q['fokus'],
      richtung: q['richtung'],
      stil: q['stil'],
      kreis: q['kreis'],
      generationen: int.tryParse(q['generationen'] ?? ''),
      oben: int.tryParse(q['oben'] ?? ''),
      unten: int.tryParse(q['unten'] ?? ''),
    );
    final bild = l.bild;
    if (bild == null) return _json({'fokus': null, 'personen': []});
    List<double> r(g.Rect x) => [x.left, x.top, x.right, x.bottom];
    Map<String, Object?> grad(Grad x) => {
      'art': x.art.name,
      if (x.aufwaerts != 0) 'aufwaerts': x.aufwaerts,
      if (x.abwaerts != 0) 'abwaerts': x.abwaerts,
      if (x.halb) 'halb': true,
      if (x.elternArt != null) 'elternArt': x.elternArt!.name,
    };
    bool hatPortrait(String id) =>
        l.personen[id]?.person.coverFaceCropPath != null;
    final v = bild.vorlage;
    String datei(String asset) => p.basename(asset);
    final o = l.optionen;
    return _json({
      'fokus': l.fokus,
      'optionen': {
        'richtung': o.richtung.name,
        'stil': o.stil.name,
        'generationen': o.generationen,
        'oben': o.oben,
        'unten': o.unten,
        'kreis': o.kreis.name,
      },
      'alle': [
        for (final x in l.alle)
          {'id': x.id, 'name': x.name, 'verwandt': l.verwandt.contains(x.id)},
      ],
      'nachname': l.nachname,
      'fokusName': l.alle.firstWhere((x) => x.id == l.fokus).name,
      'hintergrund': datei(bild.hintergrund),
      'verschwiegen': bild.verschwiegen,
      'vorlage': {
        'groesse': [v.groesse.width, v.groesse.height],
        'titel': r(v.titel),
        if (v.untertitel != null) 'untertitel': r(v.untertitel!),
        'schrift': v.schrift.css,
        'nebenschrift': v.nebenschrift.css,
        if (v.schildBild != null) 'schildBild': datei(v.schildBild!),
      },
      'plaetze': [
        for (final pl in bild.plaetze)
          {
            'rahmen': r(pl.rahmen),
            'schrift': r(pl.schrift),
            'schriftMitPortrait': r(schriftUnterPortraits(pl, hatPortrait)),
            'kreise': [
              for (final (k, id) in portraitKreise(pl, hatPortrait))
                {'kreis': r(k), 'id': id},
            ],
            'personen': pl.personen,
            if (pl.amStamm) 'amStamm': true,
            if (pl.zuSetzen) 'zuSetzen': true,
          },
      ],
      'personen': {
        for (final MapEntry(key: id, value: x) in l.personen.entries)
          id: {
            'name': x.person.name,
            'lebensspanne': x.lebensspanne,
            'bild': x.person.coverFaceCropPath,
            'geschlecht': x.person.geschlecht,
            if (x.grad != null) 'grad': grad(x.grad!),
            if (x.umweg case final u?)
              'umweg': {
                'name': u.ueber.name,
                'geschlecht': u.ueber.geschlecht,
                'schritt': grad(u.schritt),
                'ueberGrad': grad(u.ueberGrad),
              },
          },
      },
    });
  }

  /// Die Orte der Bibliothek: Länder mit ihren Städten, je mit Anzahl und
  /// Titelbild (ortsuebersicht.dart) – Namen in der Sprache `?sprache=`.
  Future<Response> laender(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final sprache = anfrage.url.queryParameters['sprache'] == 'en'
        ? 'en'
        : 'de';
    Map<String, Object?> ort(Ort o) => {
      'anzahl': o.anzahl,
      'titelbild': o.titelbild,
      'miniatur': o.miniatur != null,
    };
    return _json({
      'laender': [
        for (final l in await ortsuebersicht(db))
          {
            'land': l.land.land,
            'name': landAnzeige(l.land.land, sprache),
            ...ort(l.land),
            'staedte': [
              for (final s in l.staedte) {'stadt': s.stadt, ...ort(s)},
            ],
          },
      ],
    });
  }

  /// Die Aufnahmen eines Landes (`?land=`) oder einer Stadt darin
  /// (`&stadt=`).
  Future<Response> amOrt(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final land = q['land'];
    if (land == null || land.isEmpty) {
      return _json({'fehler': 'land fehlt'}, status: 400);
    }
    final stadt = q['stadt'];
    return _json({
      'land': land,
      'stadt': stadt,
      'aufnahmen': [
        for (final r in await aufnahmenAmOrt(
          db,
          land: land,
          stadt: stadt == null || stadt.isEmpty ? null : stadt,
        ))
          zeileAlsJson(r),
      ],
    });
  }

  /// Orte zum Tippen, für „Ort setzen“ in Browser und Handy: Dort gibt es
  /// kein Ortsverzeichnis. Jeder Treffer bringt die Namen mit, die in die
  /// Aufnahme gehören; sie stammen aus derselben Umkehrsuche wie am Rechner.
  Future<Response> orteSuche(Request anfrage) async {
    await _bereich(anfrage);
    final q = anfrage.url.queryParameters;
    final geo = bibliotheken.ortsverzeichnis;
    if (geo == null) return _json({'verzeichnis': false, 'treffer': const []});
    final text = (q['text'] ?? '').trim();
    if (text.length < 2 || text.length > 100) {
      return _json({'verzeichnis': true, 'treffer': const []});
    }
    return _json({
      'verzeichnis': true,
      'treffer': [
        for (final t in geo.vorschlaege(
          text,
          naheBreite: double.tryParse(q['breite'] ?? ''),
          naheLaenge: double.tryParse(q['laenge'] ?? ''),
        ))
          {
            'name': t.name,
            'herkunft': t.herkunft,
            'breite': t.breite,
            'laenge': t.laenge,
            if (geo.lookup(t.breite, t.laenge) case final g?) ...{
              'land': ?g.country,
              'region': ?g.state,
              'stadt': g.city,
            },
          },
      ],
    });
  }

  /// `?zoom=` → `{gruppen}`: die Punkte der Karte, gruppiert wie am
  /// Telefon ([kartengruppenVon]).
  ///
  /// Mit `sued`, `west`, `nord` und `ost` (#644) nur die Gruppen in diesem
  /// Ausschnitt, auf ganze Zellen erweitert ([Kartenausschnitt]); die
  /// Antwort nennt ihn unter `ausschnitt`. Kennungen trägt dann nur eine
  /// Gruppe aus einer Aufnahme, die übrigen ihre `zelle` für
  /// [ortszelle]. Bis 3.87 gruppierte der Server bei jedem Zoomschritt die
  /// ganze Welt und schickte ab Zoom 17 alle Kennungen mit. Ohne Ausschnitt
  /// bleibt es dabei – für eine Oberfläche, die noch von vorher offen ist.
  Future<Response> orte(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final zoom = (double.tryParse(q['zoom'] ?? '') ?? 4)
        .clamp(0, 20)
        .toDouble();
    final grenzen = [
      for (final k in ['sued', 'west', 'nord', 'ost'])
        double.tryParse(q[k] ?? ''),
    ];
    final ausschnitt = grenzen.every((g) => g != null && g.isFinite)
        ? Kartenausschnitt.um(
            zoom,
            sued: grenzen[0]!,
            west: grenzen[1]!,
            nord: grenzen[2]!,
            ost: grenzen[3]!,
          )
        : null;
    List<int> zelle(Kartenort o) {
      final (x, y) = kartenzelle(o.breite, o.laenge, zoom);
      return [x, y];
    }

    final gruppen = kartengruppenVon(
      ausschnitt == null
          ? await db.orteKurz()
          : await db.orteImAusschnitt(
              sued: ausschnitt.sued,
              nord: ausschnitt.nord,
              laengen: ausschnitt.laengen,
            ),
      zoom,
      breite: (o) => o.breite,
      laenge: (o) => o.laenge,
    );
    return _json({
      'gruppen': [
        for (final g in gruppen)
          {
            'breite': g.map((o) => o.breite).reduce((a, b) => a + b) / g.length,
            'laenge': g.map((o) => o.laenge).reduce((a, b) => a + b) / g.length,
            'anzahl': g.length,
            // Die Oberfläche fragt sie nur für eine einzelne Aufnahme oder
            // ganz nah ab. Bei wenig Zoom machten sie die Antwort 1000-mal so
            // gross (2 MB bei 100.000 Fotos).
            if (g.length == 1 || (ausschnitt == null && zoom >= 17))
              'ids': [for (final o in g) o.id],
            if (ausschnitt != null && g.length > 1) 'zelle': zelle(g.first),
          },
      ],
      'ausschnitt': ?ausschnitt?.toJson(),
    });
  }

  /// `?zoom=&x=&y=` → `{ids}`: die Aufnahmen einer Zelle der Karte (siehe
  /// [kartenzelle]), die jüngste zuerst (#644). Die Karte im Browser holt
  /// sie erst, wenn jemand eine Gruppe antippt, statt sie für jede Gruppe
  /// mitzuschicken.
  Future<Response> ortszelle(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final q = anfrage.url.queryParameters;
    final zoom = double.tryParse(q['zoom'] ?? '');
    final x = int.tryParse(q['x'] ?? '');
    final y = int.tryParse(q['y'] ?? '');
    if (zoom == null || !zoom.isFinite || x == null || y == null) {
      return _json({'fehler': 'zoom, x oder y fehlt'}, status: 400);
    }
    final z = zoom.clamp(0, 20).toDouble();
    final zelle = Kartenausschnitt.zelle(z, x, y);
    final orte = await db.orteImAusschnitt(
      sued: zelle.sued,
      nord: zelle.nord,
      laengen: zelle.laengen,
    );
    return _json({
      'ids': [
        for (final o in orte)
          if (kartenzelle(o.breite, o.laenge, z) == (x, y)) o.id,
      ],
    });
  }

  /// `{ids}` → die Zeilen dazu, in dieser Reihenfolge – für eine Gruppe
  /// der Karte und alles, was Kennungen hat, aber keine Zeilen.
  Future<Response> liste(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final ids = k is Map ? k['ids'] : null;
    if (ids is! List || ids.length > 5000) {
      return _json({'fehler': 'ids fehlen oder zu viele'}, status: 400);
    }
    final zeilen = await db.assetsByIds(ids.cast<String>());
    return _json({
      'aufnahmen': [
        for (final a in zeilen)
          if (!a.isTrashed && !a.isLocked) zeileAlsJson(Rasterzeile.aus(a)),
      ],
    });
  }

  /// „Vor x Jahren“ für den Browser – dieselbe Wahl wie am Rechner und auf
  /// dem Telefon (siehe `waehleRueckblick`).
  Future<Response> erinnerungen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final heute = DateTime.now();
    final amTag = await db.assetsOnThisDay(heute);
    final imMonat = amTag.isEmpty
        ? await db.assetsInDiesemMonat(heute)
        : const <AssetData>[];
    final r = waehleRueckblick(
      amTag: amTag,
      imMonat: imMonat,
      wann: (a) => a.fileCreatedAt.toLocal(),
      heute: heute,
    );
    return _json({
      'art': r.art.name,
      'monat': heute.month,
      'gruppen': [
        for (final g in r.gruppen)
          {
            'jahreHer': g.jahreHer,
            'aufnahmen': [
              for (final a in g.dinge) zeileAlsJson(Rasterzeile.aus(a)),
            ],
          },
      ],
    });
  }

  /// Der Papierkorb – zurückholen geht über den Befehl `ausDemPapierkorb`.
  Future<Response> papierkorb(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    return _json({
      'aufnahmen': [
        for (final a in await db.papierkorb()) zeileAlsJson(Rasterzeile.aus(a)),
      ],
    });
  }

  /// Löscht endgültig aus dem Papierkorb (#296): `{"ids": [...]}` die
  /// ausgewählten, `{"alle": true}` alles darin. Kein Befehl – Befehle
  /// ändern nur die Datenbank, hier gehen Dateien mit, und zwar erst, wenn
  /// die Zeilen sicher fort sind (siehe `leerePapierkorb`). Die Geräte
  /// erfahren es über den Abgleich.
  Future<Response> papierkorbLeeren(Request anfrage) async {
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final ids = k is Map ? k['ids'] : null;
    final alle = k is Map && k['alle'] == true;
    if (ids == null && !alle) {
      return _json({'fehler': 'ids oder alle fehlt'}, status: 400);
    }
    if (ids != null &&
        (ids is! List || ids.length > 50000 || ids.any((i) => i is! String))) {
      return _json({'fehler': 'ids'}, status: 400);
    }
    final konto = kontoVon(anfrage).id;
    final bereich = await _bereich(anfrage);
    final weg = await leereImBereich(
      bereich,
      konto,
      teilungen: teilungen,
      ids: alle ? null : (ids! as List).cast<String>(),
    );
    // Der Platz ist gleich wieder frei, auch unter einer Grenze (#698).
    if (weg.isNotEmpty) bibliotheken.belegungen?.vergiss(konto);
    return _json({
      'geloescht': weg.length,
      'stand': await bereich.bibliothek.protokoll.stand(),
    });
  }

  /// Die Alben mit Anzahl und Titelbild – für den Browser. In ihrer
  /// Reihenfolge (#542), mit Beschreibung, Ordner und Sortierung; dazu
  /// die Ordner, ebenfalls in ihrer Reihenfolge. Ein Album ohne `ordner`
  /// steht oben, vor allen Ordnern.
  Future<Response> alben(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final liste = await db.alleAlben();
    final ordner = await db.alleAlbumOrdner();
    final anzahlen = await db.albumAnzahlen();
    // Mit wie vielen Konten jedes Album geteilt ist.
    final geteilt = <String, int>{};
    for (final t
        in teilungen?.vonBesitzer(kontoVon(anfrage).id) ??
            const <Albumteilung>[]) {
      geteilt[t.album] = (geteilt[t.album] ?? 0) + 1;
    }
    final automatisch = {
      for (final r
          in regeln?.vonBesitzer(kontoVon(anfrage).id) ?? const <Albumregel>[])
        r.album,
    };
    final titelbilder = await db.albumTitelbilder(liste);
    return _json({
      'alben': [
        for (final a in liste)
          {
            'id': a.id,
            'name': a.name,
            'beschreibung': ?a.beschreibung,
            'ordner': ?a.ordnerId,
            'position': ?a.position,
            'sortierung': ?a.sortierung,
            'ritual': ?Fotoritual.aus(a.ritual)?.alsJson(),
            'anzahl': anzahlen[a.id] ?? 0,
            'titelbild': titelbilder[a.id],
            'geteilt': ?geteilt[a.id],
            if (automatisch.contains(a.id)) 'automatisch': true,
          },
      ],
      'ordner': [
        for (final o in ordner)
          {'id': o.id, 'name': o.name, 'position': ?o.position},
      ],
    });
  }

  /// Ein Album: `{album: {id, name, beschreibung?, ordner?, sortierung?,
  /// ritual?}, aufnahmen: [...]}` – die Aufnahmen in der Reihenfolge des
  /// Albums (#542; `albumAufnahmen` im Kern). `ritual` trägt das Fotoritual
  /// (#725) wie `Fotoritual.alsJson`; der Browser zeigt das Album dann als
  /// Reihe.
  Future<Response> album(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final a = await db.albumMitKennung(id);
    if (a == null) return _json({'fehler': 'unbekannt'}, status: 404);
    final aufnahmen = await db.albumAufnahmen(id);
    // Was andere Konten in ein geteiltes Album gelegt haben (#105).
    final von =
        teilungen?.beitragende(
          kontoVon(anfrage).id,
          aufnahmen.map((x) => x.id),
        ) ??
        const {};
    return _json({
      'album': {
        'id': a.id,
        'name': a.name,
        'beschreibung': ?a.beschreibung,
        'ordner': ?a.ordnerId,
        'sortierung': ?a.sortierung,
        'ritual': ?Fotoritual.aus(a.ritual)?.alsJson(),
      },
      'aufnahmen': [
        for (final x in aufnahmen)
          {...zeileAlsJson(Rasterzeile.aus(x)), 'von': ?von[x.id]?.name},
      ],
    });
  }

  /// Die Personen mit Anzahl und Gesichtsausschnitt (ein Pfad für
  /// `/api/v1/dateien/…`), die mit den meisten Aufnahmen zuerst.
  Future<Response> personen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final liste = await db.select(db.people).get();
    final anzahlen = await db.personenAnzahlen();
    final sortiert = [...liste]
      ..sort((a, b) => (anzahlen[b.id] ?? 0).compareTo(anzahlen[a.id] ?? 0));
    return _json({
      'personen': [
        for (final p in sortiert)
          {
            'id': p.id,
            'name': p.name,
            'anzahl': anzahlen[p.id] ?? 0,
            'bild': p.coverFaceCropPath,
          },
      ],
    });
  }

  /// Ein von Hand aufgezogenes Gesicht (Issue #190): `{kasten: [x, y, b, h],
  /// personId?}`, der Kasten in Anteilen des Bildes. Der Server schneidet
  /// es aus dem Original aus und bettet es ein; über den Abgleich kommt es
  /// zu allen Geräten – deren Kopien dürfen das nicht selbst.
  Future<Response> gesichtAnlegen(Request anfrage, String id) async {
    final b = (await _bereich(anfrage)).bibliothek;
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final kasten = k is Map ? k['kasten'] : null;
    if (kasten is! List ||
        kasten.length != 4 ||
        kasten.any((w) => w is! num || w < 0 || w > 1)) {
      return _json({'fehler': 'kasten fehlt'}, status: 400);
    }
    final [x, y, breite, hoehe] = [
      for (final w in kasten) (w as num).toDouble(),
    ];
    if (!gesichtsrahmenGrossGenug(breite, hoehe)) {
      return _json({'fehler': 'Rahmen zu klein'}, status: 400);
    }
    final personId = k is Map && k['personId'] is String
        ? k['personId'] as String
        : null;
    final person = personId == null
        ? null
        : await (b.db.select(
            b.db.people,
          )..where((t) => t.id.equals(personId))).getSingleOrNull();
    if (personId != null && person == null) {
      return _json({'fehler': 'Person unbekannt'}, status: 400);
    }
    final f = await b.auswertungen.gesichtVonHandAnlegen(
      assetId: id,
      x: x,
      y: y,
      breite: breite,
      hoehe: hoehe,
      personId: personId,
    );
    if (f == null) return _json({'fehler': 'unbekannt'}, status: 404);
    return _json({
      'gesicht': {
        'id': f.id,
        'ausschnitt': f.cropRelativePath,
        'aufnahme': f.assetId,
        'kasten': gesichtskasten(f),
        'person': person == null
            ? null
            : {'id': person.id, 'name': person.name},
      },
    }, status: 201);
  }

  /// Ähnliche Gesichter ohne Namen, zum Benennen – dieselbe Rechnung wie
  /// am Rechner (gesichtsuebersicht.dart).
  Future<Response> gesichterOhneNamen(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final o = await gesichtsuebersicht.gesichterOhneNamen(db);
    return _json({
      'gruppen': [
        for (final g in o.gruppen)
          {
            'gesichter': [for (final f in g.gesichter) _gesicht(f)],
            'vorschlag': g.vorschlag == null
                ? null
                : {
                    'id': g.vorschlag!.id,
                    'name': g.vorschlag!.name,
                    'bild': g.vorschlag!.coverFaceCropPath,
                  },
            'aehnlichkeit': g.aehnlichkeit,
          },
      ],
      'schwelle': o.schwelle,
      'einzeln': o.einzeln,
      'angesehen': o.angesehen,
      'gesamt': o.gesamt,
      // Auch wenn nichts mehr offen ist: Über „Ignoriert“ holt man
      // einzelne zurück (#192).
      'ignoriert': await db.ignoredFacesCount(),
    });
  }

  static Map<String, Object?> _gesicht(FaceData f) => {
    'id': f.id,
    'ausschnitt': f.cropRelativePath,
    // Für „Im Foto zeigen“ (Issue #189): der Ausschnitt allein sagt oft
    // nicht genug.
    'aufnahme': f.assetId,
    'kasten': gesichtskasten(f),
  };

  /// Die beiseitegelegten Gesichter, wie der Reiter „Ignoriert“ am
  /// Rechner: die ersten 200 und wie viele es insgesamt sind (#192).
  Future<Response> gesichterIgnoriert(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    return _json({
      'gesichter': [for (final f in await db.ignoredFaces()) _gesicht(f)],
      'gesamt': await db.ignoredFacesCount(),
    });
  }

  /// Alle unbenannten Gesichter auf einmal ignorieren oder löschen – wie
  /// das Menü über „Ohne Namen“ am Rechner (#192). Die Kennungen sucht der
  /// Server heraus, weil der Browser keine Kopie hat; ausgeführt wird der
  /// Befehl, der sie beim Namen nennt, wie von jedem anderen Gerät.
  Future<Response> unbenannteGesichter(Request anfrage) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final aktion = k is Map ? k['aktion'] : null;
    final List<String> ids;
    switch (aktion) {
      case 'ignorieren':
        ids = [for (final f in await db.allUnassignedFaces()) f.id];
        if (ids.isNotEmpty) {
          await db.fuehreAus(GesichterBeiseitelegen(ids, true));
        }
      case 'loeschen':
        ids = await db.unbenannteErkennungen();
        if (ids.isNotEmpty) await db.fuehreAus(GesichterLoeschen(ids));
      default:
        return _json({'fehler': 'aktion fehlt'}, status: 400);
    }
    return _json({'anzahl': ids.length});
  }

  /// Weitere Fotos einer Person zum Bestätigen – wie „Vorschläge suchen“
  /// am Rechner (gesichtsuebersicht.dart, weitereFotosVon).
  Future<Response> personVorschlaege(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final w = await gesichtsuebersicht.weitereFotosVon(db, id);
    if (w == null) return _json({'fehler': 'unbekannt'}, status: 404);
    return _json({
      'schwelle': w.schwelle,
      'allgemein': w.allgemein,
      'vorschlaege': [
        for (final v in w.vorschlaege)
          {
            'id': v.gesicht.id,
            'ausschnitt': v.gesicht.cropRelativePath,
            'aufnahme': v.gesicht.assetId,
            'kasten': gesichtskasten(v.gesicht),
            'aehnlichkeit': v.aehnlichkeit,
          },
      ],
    });
  }

  Future<Response> person(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final p = await (db.select(
      db.people,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (p == null) return _json({'fehler': 'unbekannt'}, status: 404);
    return _json({
      'person': {'id': p.id, 'name': p.name},
      'aufnahmen': [
        for (final x in await db.assetsFuerPersonen([id]))
          zeileAlsJson(Rasterzeile.aus(x)),
      ],
    });
  }

  Future<Response> aufnahme(Request anfrage, String id) async {
    final db = (await _bereich(anfrage)).bibliothek.db;
    final a = await db.assetById(id);
    if (a == null || a.isLocked) {
      return _json({'fehler': 'unbekannt'}, status: 404);
    }
    return _json(a.toJson());
  }

  /// Welche Dateien schon in der Bibliothek liegen: `{pruefsummen: [...]}`
  /// (SHA-256, hexadezimal) → `{vorhanden: {pruefsumme: kennung}}`.
  ///
  /// Für die Sicherung der Kamerarolle: Was schon da ist – etwa weil die
  /// Bibliothek vom Rechner umgezogen ist –, muss das Telefon nicht erst
  /// hochladen, damit der Server es als Dublette verwirft. Zählt auch,
  /// was im Papierkorb liegt; der Import nähme es ebenfalls nicht noch
  /// einmal.
  ///
  /// Mit `videofassungen: [prüfsumme eines Clips, …]` (#769, Fähigkeit
  /// `videofassung`) dazu `videofassungen: {clip: {kennzeichen,
  /// pruefsumme, aufnahme}}`: die Fassung, die vom Telefon schon über dem
  /// Clip liegt. Ein älterer Server übergeht den Schlüssel.
  Future<Response> pruefsummen(Request anfrage) async {
    final (:json, :k) = await _jsonKoerper(anfrage);
    if (!json) return _keinJson();
    final liste = k is Map ? k['pruefsummen'] : null;
    if (liste is! List || liste.length > 1000) {
      return _json({'fehler': 'pruefsummen fehlt oder zu viele'}, status: 400);
    }
    final clips = (k as Map)['videofassungen'];
    if (clips != null && (clips is! List || clips.length > 1000)) {
      return _json({'fehler': 'videofassungen zu viele'}, status: 400);
    }
    final summen = {
      for (final s in liste)
        if (s is String && _pruefsummeMuster.hasMatch(s)) s,
    }.toList();
    final bibliothek = (await _bereich(anfrage)).bibliothek;
    final db = bibliothek.db;
    final vorhanden = <String, String>{};
    if (summen.isNotEmpty) {
      final zeilen =
          await (db.selectOnly(db.assets)
                ..addColumns([db.assets.checksum, db.assets.id])
                ..where(db.assets.checksum.isIn(summen)))
              .get();
      for (final z in zeilen) {
        vorhanden[z.read(db.assets.checksum)!] = z.read(db.assets.id)!;
      }
    }
    if (clips is! List) return _json({'vorhanden': vorhanden});
    final fassungen = await bibliothek.videofassungen(
      {
        for (final c in clips)
          if (c is String && _pruefsummeMuster.hasMatch(c)) c,
      }.toList(),
    );
    return _json({
      'vorhanden': vorhanden,
      'videofassungen': {
        for (final MapEntry(:key, :value) in fassungen.entries)
          key: {
            'kennzeichen': value.kennzeichen,
            'pruefsumme': value.pruefsumme,
            'aufnahme': value.aufnahme,
          },
      },
    });
  }

  static final _pruefsummeMuster = RegExp(r'^[0-9a-f]{64}$');

  /// Macht in einem Variantenstapel die Datei mit der Prüfsumme `auf`
  /// wieder zur Hauptversion, wenn gerade die mit `von` oben liegt (#779):
  /// `{von: SHA-256, auf: SHA-256}` → `{aufnahme: kennung | null}`.
  ///
  /// Für die Sicherung der Kamerarolle: Wer eine Bearbeitung in der
  /// Fotos-App zurücksetzt, sieht am Telefon wieder das Original. Bis dahin
  /// trug das Telefon nur den neuen Änderungsstand nach, und am Server
  /// blieb die Bearbeitung Hauptversion: Der Sicherungslauf hat keine
  /// Sitzung der abgeglichenen Bibliothek und kennt weder den Stapel noch
  /// die Kennung des Originals, nur Prüfsummen. Gewechselt wird mit
  /// demselben Befehl wie in den Apps (`VariantenHauptbildSetzen`): Alben,
  /// Favorit und Sterne ziehen mit, und die Geräte erfahren es im Abgleich.
  ///
  /// `aufnahme` ist die Kennung, die das Original jetzt trägt – auch, wenn
  /// es schon oben lag. `null`, wenn nichts geschah: keine solche Datei im
  /// eigenen Konto, kein Variantenstapel, oben liegt inzwischen eine andere
  /// Fassung (etwa am Rechner gewählt oder bearbeitet), oder eine der
  /// beiden ist gesperrt oder im Papierkorb – dann ohne Kennung, wie bei
  /// einer Bearbeitung zu einer verborgenen Aufnahme (#765).
  Future<Response> hauptversion(Request anfrage) async {
    final (:json, :k) = await _jsonKoerper(anfrage);
    if (!json) return _keinJson();
    final von = k is Map ? k['von'] : null;
    final auf = k is Map ? k['auf'] : null;
    if (von is! String ||
        auf is! String ||
        !_pruefsummeMuster.hasMatch(von) ||
        !_pruefsummeMuster.hasMatch(auf)) {
      return _json({
        'fehler': 'von und auf brauchen je eine Prüfsumme',
      }, status: 400);
    }
    final db = (await _bereich(anfrage)).bibliothek.db;
    final aufnahme = await db.transaction(() async {
      final dateien = await (db.select(
        db.assets,
      )..where((t) => t.checksum.equals(auf))).get();
      for (final ziel in dateien) {
        final stapel = ziel.stackId;
        if (stapel == null ||
            !istVariantenstapel(stapel) ||
            ziel.isLocked ||
            ziel.isTrashed) {
          continue;
        }
        final oben = [
          for (final a in await db.assetsInStack(stapel))
            if (a.isStackCover) a,
        ].firstOrNull;
        if (oben == null || oben.isLocked || oben.isTrashed) continue;
        if (oben.id == ziel.id) return ziel.id;
        if (oben.checksum != von) continue;
        await db.fuehreAus(VariantenHauptbildSetzen(stapel, ziel.id));
        protokoll('Hauptversion vom Telefon wieder auf das Original gesetzt');
        return ziel.id;
      }
      return null;
    });
    return _json({'aufnahme': aufnahme});
  }

  /// Liest eine XMP-Beilage, die der Browser beim Hochladen neben einem Foto
  /// gefunden hat (#524): `{xmp: "<x:xmpmeta …>"}` →
  /// `{angaben: <Text für die Upload-Metadaten „xmp“> | null, darktable: bool}`.
  /// Der Browser liest kein XMP selbst; so gilt dieselbe Auslegung wie beim
  /// Import in der Rechner-App.
  Future<Response> beilage(Request anfrage) async {
    final (:json, :k) = await _jsonKoerper(anfrage);
    if (!json) return _keinJson();
    final xmp = k is Map ? k['xmp'] : null;
    if (xmp is! String || xmp.length > beilageHoechstens) {
      return _json({'fehler': 'xmp fehlt oder zu gross'}, status: 400);
    }
    final angaben = parseXmpContent(xmp)?.alsBeilage;
    String? text;
    try {
      text = angaben == null || angaben.alsMap().isEmpty
          ? null
          : angaben.alsText();
    } on FormatException {
      text = null;
    }
    return _json({
      'angaben': text,
      'darktable': xmp.contains('darktable:history'),
    });
  }

  /// Grösser ist keine Beilage, die man zu einem Foto legt.
  static const beilageHoechstens = 2 * 1024 * 1024;

  /// Vor dem Hochladen im Browser (#528): Regelstand und ob es Regeln gibt,
  /// siehe [Hochladen.planstand].
  Future<Response> planstand(Request anfrage) async =>
      _json(await (await _bereich(anfrage)).hochladen.planstand());

  /// `{dateien: [{name, groesse, geaendert, sha256, stuecke}, …]}` → was
  /// der Import mit jeder täte, siehe [Hochladen.plane]. 409, wenn sich die
  /// Regeln dabei ändern – dann noch einmal.
  Future<Response> importplan(Request anfrage) async {
    final (:json, :k) = await _jsonKoerper(anfrage);
    if (!json) return _keinJson();
    final liste = k is Map ? k['dateien'] : null;
    if (liste is! List || liste.length > Hochladen.planDateien) {
      return _json({'fehler': 'dateien fehlt oder zu viele'}, status: 400);
    }
    final hochladen = (await _bereich(anfrage)).hochladen;
    final dateien = <Auszug>[];
    for (final d in liste) {
      final a = Auszug.ausJson(d, hoechstens: hochladen.hoechstens);
      if (a == null) {
        return _json({'fehler': 'Auszug taugt nicht'}, status: 400);
      }
      dateien.add(a);
    }
    if (dateien.fold(0, (n, d) => n + d.bytes) > Hochladen.planBytes) {
      return _json({'fehler': 'Auszüge zu gross'}, status: 413);
    }
    try {
      return _json(await hochladen.plane(dateien));
    } on FormatException catch (e) {
      if (e.message != 'pv_import_regeln_geaendert') rethrow;
      return _json({'fehler': e.message}, status: 409);
    }
  }

  /// `miniatur`, `vorschau`, `ansicht`, `voll` oder `original` – mit
  /// Teilabruf (`Range`), damit sich ein Video abspielen lässt, ohne es
  /// ganz zu laden. Dazu `ohneort`, das Original eines Fotos ohne Ort
  /// ([_originalOhneOrt]).
  Future<Response> datei(Request anfrage, String id, String art) async {
    final bereich = await _bereich(anfrage);
    final a = await bereich.bibliothek.db.assetById(id);
    if (a == null || a.isLocked) return Response.notFound(null);
    if (art == 'ohneort') {
      return _originalOhneOrt(anfrage, bereich.bibliothek, a);
    }
    return dateiAus(anfrage, bereich, a, art);
  }

  /// Das eigene Original ohne Ort (#542): `GET /api/v1/aufnahmen/<id>/ohneort`
  /// – für das Teilen am Telefon, wenn das Foto in einer Privatzone liegt.
  /// Ob es das tut, entscheidet das Telefon mit seiner Kopie (der Kern,
  /// `inPrivatzone`); hier geht es immer ohne Ort hinaus.
  ///
  /// - Ein JPEG verliert nur GPS, XMP, IPTC und angehängte Bilder
  ///   ([jpegOhneOrt]); Bild, Drehung, Farbprofil, Aufnahmezeit und Kamera
  ///   bleiben Bit für Bit. Es ist dieselbe aufgehobene Fassung, die ein
  ///   Konto ohne Ortsfreigabe bekommt ([OhneOrtFassungen]).
  /// - GIF und BMP tragen kein EXIF und gehen, wie sie sind.
  /// - Alles andere (HEIC, RAW, PNG …) und ein JPEG, das sich nicht lesen
  ///   lässt, kommt wie `jpeg` als JPEG mit Aufnahmezeit und Kamera – wie
  ///   beim Export aus einer Privatzone am Rechner.
  /// - Ein Video nicht (404): Ohne Ort gäbe es das nur neu gerechnet; das
  ///   Telefon lässt es aus wie der Rechner.
  ///
  /// **Eine eigene Art, kein Schalter an `original`.** Ein Server von vor
  /// dieser Fassung kennt die Art nicht und sagt 404. Einen Schalter
  /// überginge er und gäbe das Original samt Ort hinaus.
  ///
  /// **Auch für `original` ohne Ort (#594):** für ein Konto ohne
  /// Ortsfreigabe und am Link aus einer Privatzone, dann [alsAnhang] mit
  /// dem Namen des Originals. Bis 3.84 wurde dort jedes Foto bei jedem
  /// Abruf neu als JPEG gerechnet (Qualität 90, Grösse und Qualität aus
  /// der Adresse des Gastes) – ohne Anmeldung beliebig oft auslösbar. Jetzt
  /// geht ein JPEG wie hier Bit für Bit ohne Ort, alles andere fest in
  /// voller Grösse und aufgehoben ([JpegFassungen]).
  Future<Response> _originalOhneOrt(
    Request anfrage,
    Bibliothek b,
    AssetData a, {
    bool alsAnhang = false,
  }) async {
    if (a.type != 'IMAGE') return Response.notFound(null);
    final datei = b.pfade.absolute(a.relativePath);
    if (!p.isWithin(b.pfade.root.path, datei.path) || !await datei.exists()) {
      return Response.notFound(null);
    }
    Future<Response> anhang(Response antwort) async {
      if (!alsAnhang || antwort.statusCode != 200) return antwort;
      final name = a.originalFileName;
      final einfach = name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
      return antwort.change(
        headers: {
          'content-disposition':
              'attachment; filename="$einfach"; '
              "filename*=UTF-8''${Uri.encodeComponent(name)}",
        },
      );
    }

    final art = await _bildkopf(datei);
    if (art == _Bildkopf.ohneAngaben) {
      return anhang(await dateiAntwort(anfrage, datei));
    }
    if (art == _Bildkopf.jpeg) {
      final fertig = await ohneOrtFassungen.bereit(
        OhneOrtFassungen.ordnerIn(b.ordner),
        a.id,
        datei,
      );
      if (fertig != null) return anhang(await dateiAntwort(anfrage, fertig));
      // Kein lesbares JPEG: gewandelt wie alles andere.
    }
    return _alsJpeg(anfrage, b, a, festeAngaben: alsAnhang);
  }

  /// Was am Anfang von [datei] steht – so weit es für „ohne Ort“ zählt.
  static Future<_Bildkopf> _bildkopf(File datei) async {
    final kopf = await datei
        .openRead(0, 4)
        .fold(<int>[], (alle, teil) => alle..addAll(teil));
    bool beginnt(List<int> vorne) =>
        kopf.length >= vorne.length &&
        Iterable.generate(vorne.length).every((i) => kopf[i] == vorne[i]);
    if (beginnt(const [0x47, 0x49, 0x46, 0x38]) ||
        beginnt(const [0x42, 0x4D])) {
      return _Bildkopf.ohneAngaben;
    }
    return beginnt(const [0xFF, 0xD8]) ? _Bildkopf.jpeg : _Bildkopf.anderes;
  }

  /// Die Auslieferung zu [datei] für eine schon gefundene Aufnahme – auch
  /// für Alben, die ein anderes Konto teilt (#105).
  ///
  /// **[ohneOrt] (#463):** für ein anderes Konto, dem der Besitzer den Ort
  /// nicht gibt. Bilder kommen dann ohne Ortsangaben ([_ohneOrt]); das
  /// Original eines Fotos kommt als JPEG mit Aufnahmezeit und Kamera, wie
  /// `jpeg` (ein unverändertes Original trüge den Ort im EXIF); ein Video
  /// nur als Fassung ohne Metadaten (`abspielbar`) – `wiedergabe` sagt 404,
  /// solange sie fehlt, und die Spieler holen sie dann selbst.
  ///
  /// **Zwischenspeicher (#537):** Nennt `?v=` den Stand der Aufnahme, wie
  /// ihn die Liste trägt ([bildstand], ohne Ort mit `-o`, siehe
  /// `zeileOhneOrt`), darf der Browser die Datei ein Jahr lang behalten
  /// ([mitStand]).
  ///
  /// **[gast] (#594):** Die Anfrage kommt über einen öffentlichen Link. Eine
  /// Videofassung zählt dann zu den Wandlungen für Gäste (siehe
  /// [Videofassungen.hoechstensFuerGaeste]).
  Future<Response> dateiAus(
    Request anfrage,
    Kontobereich bereich,
    AssetData a,
    String art, {
    bool ohneOrt = false,
    bool gast = false,
  }) async => mitStand(
    anfrage,
    await _dateiAus(anfrage, bereich, a, art, ohneOrt: ohneOrt, gast: gast),
    '${bildstand(Rasterzeile.aus(a))}${ohneOrt ? standOhneOrt : ''}',
  );

  Future<Response> _dateiAus(
    Request anfrage,
    Kontobereich bereich,
    AssetData a,
    String art, {
    bool ohneOrt = false,
    bool gast = false,
  }) async {
    final b = bereich.bibliothek;
    if (art == 'abspielbar') return _abspielbar(anfrage, b, a);
    if (art == 'jpeg') return _alsJpeg(anfrage, b, a);
    if (ohneOrt && (art == 'original' || art == 'wiedergabe')) {
      if (a.type == 'VIDEO') {
        return _videoOhneOrt(
          anfrage,
          b,
          a,
          herunterladen: art == 'original',
          gast: gast,
        );
      }
      if (art == 'original') {
        return _originalOhneOrt(anfrage, b, a, alsAnhang: true);
      }
    }
    if (art == 'voll') return _voll(anfrage, b, a, ohneOrt: ohneOrt);
    if (art == 'hdr') return _hdr(anfrage, b, a, ohneOrt: ohneOrt);
    final relativ = switch (art) {
      'miniatur' => a.thumbnailRelativePath,
      // Was der Betrachter zeigt – wie in den Apps: restauriert,
      // entwickelt, gekürzt, Vorschau, Original (displayRelativePath).
      'ansicht' =>
        a.type == 'IMAGE'
            ? displayRelativePath(a)
            : (a.previewRelativePath ?? a.thumbnailRelativePath),
      'vorschau' =>
        a.previewRelativePath ??
            (a.type == 'IMAGE' ? a.relativePath : a.thumbnailRelativePath),
      'original' => a.relativePath,
      // Was der Betrachter abspielt – wie in den Apps: gekürzt, sonst das
      // Original.
      'wiedergabe' =>
        a.type == 'VIDEO' ? (a.trimmedRelativePath ?? a.relativePath) : null,
      _ => null,
    };
    if (relativ == null) return Response.notFound(null);
    final datei = b.pfade.absolute(relativ);
    // Die Pfade stammen aus der eigenen Datenbank. Geprüft wird trotzdem:
    // Was ausgeliefert wird, liegt in der Bibliothek, nirgends sonst.
    if (!p.isWithin(b.pfade.root.path, datei.path) || !await datei.exists()) {
      return Response.notFound(null);
    }
    return ohneOrt
        ? _ohneOrt(anfrage, b, a, datei)
        : dateiAntwort(anfrage, datei);
  }

  /// [datei] (ein Bild) ohne Ortsangaben (#463). Ein JPEG verliert nur den
  /// GPS-Teil, XMP, IPTC und angehängte Bilder ([jpegOhneOrt]) – nichts wird
  /// neu gerechnet, Drehung und Farbprofil bleiben; einmal erzeugt und
  /// aufgehoben ([OhneOrtFassungen], #537). GIF und BMP tragen kein
  /// EXIF und gehen, wie sie sind. Alles andere (PNG, WebP, HEIC …) und ein
  /// JPEG, das sich nicht lesen lässt, wird gewandelt wie für `voll` – der
  /// Wandler streift alle Angaben ab – und aufgehoben wie dort.
  Future<Response> _ohneOrt(
    Request anfrage,
    Bibliothek b,
    AssetData a,
    File datei,
  ) async {
    final art = await _bildkopf(datei);
    if (art == _Bildkopf.ohneAngaben) return dateiAntwort(anfrage, datei);
    if (art == _Bildkopf.jpeg) {
      final fertig = await ohneOrtFassungen.bereit(
        OhneOrtFassungen.ordnerIn(b.ordner),
        a.id,
        datei,
      );
      if (fertig != null) return dateiAntwort(anfrage, fertig);
      // Kein lesbares JPEG: gewandelt wie alles andere.
    }
    final fertig = await vollbilder.bereit(
      Directory(p.join(b.ordner.path, 'vollbild')),
      a.id,
      datei,
      () => _wandle(b, a, datei, maxDimension: null),
    );
    if (fertig == null) {
      return _json({'fehler': 'nicht umwandelbar'}, status: 422);
    }
    return dateiAntwort(anfrage, fertig);
  }

  /// Ein Video ohne Ort (#463): nur die Fassung ohne Metadaten, wie
  /// `abspielbar`. Mit [herunterladen] als Anhang `<Name>.mp4`, sonst – für
  /// `wiedergabe` – 404, solange sie fehlt: Die Spieler fragen dann von
  /// selbst nach `abspielbar` und warten.
  Future<Response> _videoOhneOrt(
    Request anfrage,
    Bibliothek b,
    AssetData a, {
    required bool herunterladen,
    bool gast = false,
  }) async {
    final quelle = b.pfade.absolute(a.trimmedRelativePath ?? a.relativePath);
    if (!p.isWithin(b.pfade.root.path, quelle.path) || !await quelle.exists()) {
      return Response.notFound(null);
    }
    final speicher = Directory(p.join(b.ordner.path, 'abspielbar'));
    final name = a.trimmedRelativePath != null ? '${a.id}-gekuerzt' : a.id;
    final fertig = await videofassungen.bereit(
      speicher,
      name,
      quelle,
      gast: gast,
    );
    if (fertig == null) {
      if (!herunterladen) return Response.notFound(null);
      return videofassungen.gescheitert.contains(
            Videofassungen.ziel(speicher, name).path,
          )
          ? _json({'bereit': false, 'fehler': 'nicht umwandelbar'}, status: 422)
          : _json({'bereit': false}, status: 202);
    }
    final antwort = await dateiAntwort(anfrage, fertig);
    if (!herunterladen) return antwort;
    final datei = '${p.basenameWithoutExtension(a.originalFileName)}.mp4';
    final einfach = datei.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
    return antwort.change(
      headers: {
        'content-disposition':
            'attachment; filename="$einfach"; '
            "filename*=UTF-8''${Uri.encodeComponent(datei)}",
      },
    );
  }

  /// Das Foto in voller Auflösung für den Betrachter (#256) – im Browser
  /// und auf dem Handy, die von HEIC und RAW bis 3.49.9 nur die Vorschau mit
  /// 2048 Punkten bekamen.
  ///
  /// Dasselbe Bild wie `ansicht`, nur nie die verkleinerte Vorschau (siehe
  /// [vollbildQuelle]). Was Browser und Handy selbst lesen, geht unverändert
  /// hinaus; alles andere als JPEG in Originalgrösse, ohne Angaben und
  /// damit ohne Ort (siehe [Vollbilder]). `422`, wenn es sich nicht wandeln
  /// lässt.
  Future<Response> _voll(
    Request anfrage,
    Bibliothek b,
    AssetData a, {
    bool ohneOrt = false,
  }) async {
    if (a.type != 'IMAGE') return Response.notFound(null);
    final relativ = vollbildQuelle(a);
    final quelle = b.pfade.absolute(relativ);
    if (!p.isWithin(b.pfade.root.path, quelle.path) || !await quelle.exists()) {
      return Response.notFound(null);
    }
    if (istDirektAnzeigbar(relativ)) {
      return ohneOrt
          ? _ohneOrt(anfrage, b, a, quelle)
          : dateiAntwort(anfrage, quelle);
    }
    final fertig = await vollbilder.bereit(
      Directory(p.join(b.ordner.path, 'vollbild')),
      a.id,
      quelle,
      () => _wandle(b, a, quelle, maxDimension: null),
    );
    if (fertig == null) {
      return _json({'fehler': 'nicht umwandelbar'}, status: 422);
    }
    return dateiAntwort(anfrage, fertig);
  }

  /// Das Foto mit seiner Gain Map (#669): das Original, unverändert – für
  /// einen Browser oder ein Handy, das es auf einem HDR-Bildschirm heller
  /// zeigt, als eine Vorschau es kann. Die Vorschau, das Ansichtsbild und
  /// die JPEG-Fassung von `voll` tragen keine Gain Map; der Wandler rechnet
  /// sie auf SDR.
  ///
  /// `404`, wenn es nichts dergleichen gibt ([hdrFassung]: das Original
  /// trägt keine, oder eine Entwicklung oder Restaurierung steht davor) und
  /// [ohneOrt]: Ein HEIC lässt sich ohne Wandlung nicht vom Ort befreien,
  /// und [jpegOhneOrt] nimmt mit den angehängten Bildern auch die Gain Map
  /// mit. Der Betrachter bleibt dann bei `voll`.
  ///
  /// Der Medientyp folgt dem Format des Inhalts ([bildendung]), nicht nur
  /// der Endung der Ablage.
  Future<Response> _hdr(
    Request anfrage,
    Bibliothek b,
    AssetData a, {
    bool ohneOrt = false,
  }) async {
    if (ohneOrt || !hdrFassung(a)) return Response.notFound(null);
    final quelle = b.pfade.absolute(a.relativePath);
    if (!p.isWithin(b.pfade.root.path, quelle.path) || !await quelle.exists()) {
      return Response.notFound(null);
    }
    final typ = switch (bildendung(a.relativePath, a.dateiformat)) {
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.heic' || '.hif' => 'image/heic',
      '.heif' => 'image/heif',
      '.avif' => 'image/avif',
      _ => null,
    };
    if (typ == null) return Response.notFound(null);
    final antwort = await dateiAntwort(anfrage, quelle);
    return antwort.change(headers: {'content-type': typ});
  }

  /// Eine Collage aus 2 bis 9 eigenen Fotos (#301): `{ids, vorlage?,
  /// format?, abstand?, ecken?, hintergrund?: "#rrggbb", vorschau?}`.
  /// Mit `vorschau` kommt ein kleines JPEG zurück, sonst 201 `{aufnahme,
  /// ausgang}` – die Collage liegt dann in der Bibliothek, aufgenommen zur
  /// Zeit des jüngsten Fotos darin.
  Future<Response> collage(Request anfrage) async {
    final bereich = await _bereich(anfrage);
    final b = bereich.bibliothek;
    final Object? k;
    try {
      k = jsonDecode(await anfrage.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map) return _json({'fehler': 'kein JSON'}, status: 400);
    final ids = k['ids'];
    // Die Jahrescollage (#687) hat ein Feld je Monat, bis zu zwölf.
    final hoechstens = k['vorlage'] == jahrescollageVorlageId
        ? jahrescollageHoechstens
        : collageHoechstens;
    if (ids is! List ||
        ids.length < collageMindestens ||
        ids.length > hoechstens ||
        ids.any((x) => x is! String)) {
      return _json({
        'fehler': '$collageMindestens bis $hoechstens Fotos',
      }, status: 400);
    }
    final aufnahmen = <AssetData>[];
    for (final id in ids.cast<String>()) {
      final a = await b.db.assetById(id);
      if (a == null || a.isTrashed || a.isLocked || a.type != 'IMAGE') {
        return _json({'fehler': 'Foto unbekannt'}, status: 404);
      }
      aufnahmen.add(a);
    }
    final vorlage = k['vorlage'], formatname = k['format'];
    final abstand = k['abstand'], ecken = k['ecken'];
    final hintergrund = k['hintergrund'];
    // Das Jahr einer Jahrescollage: Sie steht dann am 31.12. (#687).
    final jahr = k['jahr'];
    if ((vorlage != null && vorlage is! String) ||
        (formatname != null && formatname is! String) ||
        (abstand != null && abstand is! num) ||
        (ecken != null && ecken is! num) ||
        (hintergrund != null && hintergrund is! String) ||
        (jahr != null && (jahr is! int || jahr < 1800 || jahr > 2200))) {
      return _json({'fehler': 'Angaben unlesbar'}, status: 400);
    }
    final vorschau = k['vorschau'] == true;
    final format =
        Collageformat.namens(formatname as String?) ??
        (vorlage == jahrescollageVorlageId
            ? jahrescollageFormat
            : Collageformat.quadrat);
    // Die Vorschau in einem Viertel der Grösse – schnell genug zum Spielen.
    final teiler = vorschau ? 4 : 1;
    final auftrag0 = Collageauftrag(
      bilder: const [],
      vorlage: collagevorlage(
        aufnahmen.length,
        vorlage as String?,
        format: format,
      ),
      breite: format.breite ~/ teiler,
      hoehe: format.hoehe ~/ teiler,
      abstand: (abstand as num?)?.toDouble() ?? 0.01,
      ecken: (ecken as num?)?.toDouble() ?? 0,
      hintergrund: collagefarbe(hintergrund as String?),
      qualitaet: vorschau ? 80 : 92,
    );
    final kante = auftrag0.kante;
    final bilder = <Uint8List>[];
    for (final a in aufnahmen) {
      // Ein Feld kann grösser sein als ein Ansichtsbild (#333).
      final voll = b.pfade.absolute(
        displayRelativePath(a, mitAnsichtsbild: false),
      );
      // Die Vorschau dagegen nicht: Ihr grösstes Feld misst höchstens 750
      // Punkte, Vorschau und Ansichtsbild mindestens 2048 (#646). Bis 3.87
      // wandelte jede Reglerbewegung bis zu neun Originale neu – ein grosses
      // JPEG ganz dekodiert. Die gespeicherte Collage kommt weiter aus
      // [voll].
      final leicht = vorschau ? b.pfade.absolute(displayRelativePath(a)) : voll;
      final datei =
          leicht.path != voll.path &&
              p.isWithin(b.pfade.root.path, leicht.path) &&
              await leicht.exists()
          ? leicht
          : voll;
      if (!p.isWithin(b.pfade.root.path, datei.path) || !await datei.exists()) {
        return _json({'fehler': 'Datei fehlt'}, status: 404);
      }
      final bytes = await _wandle(b, a, datei, maxDimension: kante);
      if (bytes == null) {
        return _json({'fehler': 'nicht umwandelbar'}, status: 422);
      }
      bilder.add(bytes);
    }
    final juengste = jahr is int
        ? jahrescollageZeit(jahr)
        : aufnahmen
              .map((a) => a.fileCreatedAt)
              .reduce((x, y) => x.isAfter(y) ? x : y);
    final jpeg = await zeichneCollage(
      Collageauftrag(
        bilder: bilder,
        vorlage: auftrag0.vorlage,
        breite: auftrag0.breite,
        hoehe: auftrag0.hoehe,
        abstand: auftrag0.abstand,
        ecken: auftrag0.ecken,
        hintergrund: auftrag0.hintergrund,
        qualitaet: auftrag0.qualitaet,
        zeit: juengste,
      ),
    );
    if (vorschau) {
      return Response.ok(
        jpeg,
        headers: {
          'content-type': 'image/jpeg',
          'content-length': '${jpeg.length}',
          'cache-control': 'private, no-store',
        },
      );
    }
    final ordner = await Directory.systemTemp.createTemp('pv_collage_');
    try {
      final datei = File(p.join(ordner.path, collageDateiname(juengste)));
      await datei.writeAsBytes(jpeg, flush: true);
      final ergebnis = await b.importe.importFile(datei.path);
      // Dieselbe Collage noch einmal: Sie liegt schon da.
      if (ergebnis.outcome == ImportOutcome.duplicateSkipped) {
        final da = await b.kennungFuer(sha256.convert(jpeg).toString());
        if (da != null) {
          return _json({'aufnahme': da, 'ausgang': ergebnis.outcome.name});
        }
      }
      final id = ergebnis.assetId;
      if (ergebnis.outcome != ImportOutcome.imported || id == null) {
        return _json({
          'fehler': 'Import gescheitert: ${ergebnis.error}',
        }, status: 500);
      }
      try {
        await b.nachbearbeitung.neueAufnahme(id);
      } catch (f) {
        protokoll('Nachbearbeitung einer Collage gescheitert: $f');
      }
      bereich.auswertung.anstossen();
      return _json({
        'aufnahme': id,
        'ausgang': ergebnis.outcome.name,
      }, status: 201);
    } finally {
      await ordner.delete(recursive: true);
    }
  }

  /// Wandelt [datei] von [a] in ein JPEG. Das Werkzeug richtet sich nach
  /// der Endung; ein Standbild unter einem Videonamen – `IMG_1711.MOV` mit
  /// HEIC-Inhalt – ging so an dcraw_emu und scheiterte (#265). Das Original
  /// bekommt deshalb eine Verknüpfung mit der Endung seines Inhalts (siehe
  /// [bildendung]); entwickelte und restaurierte Fassungen tragen ihre
  /// Endung zu Recht.
  Future<Uint8List?> _wandle(
    Bibliothek b,
    AssetData a,
    File datei, {
    required int? maxDimension,
    double quality = 0.9,
  }) async {
    final ist = p.extension(datei.path).toLowerCase();
    final soll = p.equals(datei.path, b.pfade.absolute(a.relativePath).path)
        ? bildendung(a.relativePath, a.dateiformat)
        : ist;
    if (soll == ist) {
      return b.bildwerkzeuge.convertToJpegBytes(
        datei,
        maxDimension: maxDimension,
        quality: quality,
      );
    }
    final ordner = await Directory.systemTemp.createTemp('pv_wandeln_');
    final verweis = Link(p.join(ordner.path, 'quelle$soll'));
    try {
      await verweis.create(datei.path);
      return await b.bildwerkzeuge.convertToJpegBytes(
        File(verweis.path),
        maxDimension: maxDimension,
        quality: quality,
      );
    } finally {
      // Erst der Verweis selbst, dann der leere Ordner – nie rekursiv,
      // damit nichts dem Verweis bis zum Original folgen kann.
      if (await verweis.exists()) await verweis.delete();
      await ordner.delete();
    }
  }

  /// Das Foto als JPEG zum Herunterladen und Teilen (#210) – für Browser und
  /// Telefon, die ein DNG, CR3 oder HEIC nicht selbst wandeln können.
  ///
  /// Gewandelt wird, was man sieht: restauriert, sonst entwickelt, sonst das
  /// Original – nie die verkleinerte Vorschau. Die entwickelte Fassung liegt
  /// höchstens 4096 px gross vor; mehr gibt es von ihr nicht.
  ///
  /// `kante` begrenzt die längere Seite in Pixeln (fehlt sie oder ist sie 0:
  /// volle Grösse), `qualitaet` liegt zwischen 1 und 100 (Vorgabe 90).
  /// Aufnahmezeitpunkt und Kamera kommen mit, der Ort nicht (siehe
  /// [mitAufnahmeangaben]).
  ///
  /// Einmal gewandelt und aufgehoben ([JpegFassungen], #594). Mit
  /// [festeAngaben] gelten `kante` und `qualitaet` der Adresse nicht – für
  /// Gäste, die sonst beliebig viele Fassungen bestellen könnten.
  ///
  /// **Aus dem Original entwickelt (#793).** Mit `entwicklung=voll` und
  /// voller Grösse rechnet der Server ein entwickeltes Foto aus dem
  /// Original ([Vollentwicklungen]), statt die gespeicherte Fassung mit
  /// höchstens 4096 Punkten zu wandeln. Das dauert Sekunden bis Minuten;
  /// deshalb fragen Browser und Handy erst mit `pruefen=1`: `202` mit
  /// `fortschritt` (0..1), solange gerechnet wird, danach `200` mit
  /// `bereit` und `entwicklung` – `original`, oder `gespeichert` samt
  /// `grund`, wenn es nicht ging und die gespeicherte Fassung kommt. Die
  /// Datei selbst sagt dasselbe in `x-pv-entwicklung` und
  /// `x-pv-entwicklung-grund`. Ohne `entwicklung=voll` bleibt alles wie
  /// vorher – ältere Apps warten nicht plötzlich Minuten.
  Future<Response> _alsJpeg(
    Request anfrage,
    Bibliothek b,
    AssetData a, {
    bool festeAngaben = false,
  }) async {
    if (a.type != 'IMAGE') return Response.notFound(null);
    final q = festeAngaben
        ? const <String, String>{}
        : anfrage.url.queryParameters;
    final gewuenscht = int.tryParse(q['kante'] ?? '0');
    final gewuenschteQualitaet = int.tryParse(q['qualitaet'] ?? '90');
    if (gewuenscht == null ||
        gewuenscht < 0 ||
        gewuenscht > 65536 ||
        gewuenschteQualitaet == null ||
        gewuenschteQualitaet < 1 ||
        gewuenschteQualitaet > 100) {
      return _json({'fehler': 'kante oder qualitaet'}, status: 400);
    }
    // Auf feste Stufen: Jede andere Zahl wäre eine eigene Wandlung (#618).
    final kante = JpegFassungen.kantenstufe(gewuenscht);
    final qualitaet = JpegFassungen.qualitaetsstufe(gewuenschteQualitaet);
    Vollentwicklung? voll;
    if (q['entwicklung'] == 'voll' && kante == 0) {
      final pruefen = q['pruefen'] != null;
      voll = pruefen
          ? await vollentwicklungen.frage(b, a, qualitaet: qualitaet)
          : await vollentwicklungen.hole(b, a, qualitaet: qualitaet);
      if (pruefen) {
        final (inhalt, status) = switch (voll) {
          InArbeit(:final anteil) => (
            {'bereit': false, 'fortschritt': anteil},
            202,
          ),
          AusOriginal() => ({'bereit': true, 'entwicklung': 'original'}, 200),
          NurGespeichert(:final grund) => (
            {'bereit': true, 'entwicklung': 'gespeichert', 'grund': grund},
            200,
          ),
          Unnoetig() => ({'bereit': true}, 200),
        };
        return _json(
          inhalt,
          status: status,
        ).change(headers: {'cache-control': 'no-store'});
      }
      if (voll case AusOriginal(:final datei)) {
        try {
          return _jpegAntwort(
            await datei.readAsBytes(),
            a,
            zusatz: {'x-pv-entwicklung': 'original'},
          );
        } on FileSystemException {
          // Gerade von der Grenze verdrängt: dann die gespeicherte.
          voll = const NurGespeichert(Vollentwicklungen.fehler);
        }
      }
    }
    final datei = b.pfade.absolute(JpegFassungen.quelle(a));
    if (!p.isWithin(b.pfade.root.path, datei.path) || !await datei.exists()) {
      return Response.notFound(null);
    }
    final abgelegt = await jpegFassungen.bereit(
      JpegFassungen.ordnerIn(b.ordner),
      JpegFassungen.schluessel(a.id, kante, qualitaet),
      datei,
      () => _wandle(
        b,
        a,
        datei,
        maxDimension: kante == 0 ? null : kante,
        quality: qualitaet / 100,
      ),
    );
    final Uint8List bytes;
    try {
      if (abgelegt == null) throw const FileSystemException();
      bytes = await abgelegt.readAsBytes();
    } on FileSystemException {
      // Gescheitert – oder die Grenze hat sie gerade verdrängt.
      return _json({'fehler': 'nicht umwandelbar'}, status: 422);
    }
    return _jpegAntwort(
      bytes,
      a,
      zusatz: {
        if (voll case NurGespeichert(:final grund)) ...{
          'x-pv-entwicklung': 'gespeichert',
          'x-pv-entwicklung-grund': grund,
        },
      },
    );
  }

  /// [bytes] als Anhang `<Name des Originals>.jpg`, mit Aufnahmezeit und
  /// Kamera ([mitAufnahmeangaben]).
  Response _jpegAntwort(
    Uint8List bytes,
    AssetData a, {
    Map<String, String> zusatz = const {},
  }) {
    final fertig = mitAufnahmeangaben(bytes, a);
    final name = '${p.basenameWithoutExtension(a.originalFileName)}.jpg';
    final einfach = name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
    return Response.ok(
      fertig,
      headers: {
        'content-type': 'image/jpeg',
        'content-length': '${fertig.length}',
        'content-disposition':
            'attachment; filename="$einfach"; '
            "filename*=UTF-8''${Uri.encodeComponent(name)}",
        'cache-control': 'private, no-store',
        ...zusatz,
      },
    );
  }

  /// Ein Video als H.264 (siehe [Videofassungen]): die fertige Fassung
  /// (mit `?pruefen=1` nur `{"bereit": true}`), sonst `202` mit
  /// `{"bereit": false}` – dann wird sie gerade erzeugt, und der Browser
  /// fragt gleich noch einmal. `422`, wenn sie sich nicht erzeugen lässt.
  ///
  /// Mit `?nurWennDa=1` stösst die Frage nichts an: `404`, solange die
  /// Fassung fehlt (#643). Die Schwebevorschau des Browsers fragt so – das
  /// blosse Überfahren einer Kachel stiess vorher eine volle Umwandlung an.
  Future<Response> _abspielbar(
    Request anfrage,
    Bibliothek b,
    AssetData a,
  ) async {
    if (a.type != 'VIDEO') return Response.notFound(null);
    // Aus dem, was der Betrachter zeigt: gekürzt, sonst das Original. Der
    // Name sagt, aus welchem – sonst bliebe nach dem Zurücknehmen einer
    // Kürzung die gekürzte Fassung liegen.
    final gekuerzt = a.trimmedRelativePath != null;
    final original = b.pfade.absolute(a.trimmedRelativePath ?? a.relativePath);
    if (!p.isWithin(b.pfade.root.path, original.path) ||
        !await original.exists()) {
      return Response.notFound(null);
    }
    final speicher = Directory(p.join(b.ordner.path, 'abspielbar'));
    final name = gekuerzt ? '${a.id}-gekuerzt' : a.id;
    final nurWennDa = anfrage.url.queryParameters['nurWennDa'] != null;
    // `?stufe=klein`: die kleine Fassung für Mobilfunk (#726). Ohne die
    // Angabe, wie bei älteren Apps und im Browser, die gewohnte.
    final klein = anfrage.url.queryParameters['stufe'] == 'klein';
    // Jede Antwort darauf bestätigt die Stufe. Ein Server davor überging
    // sie und wandelte die gewohnte Fassung; die App wartete dann bis zu
    // 15 Minuten auf eine grosse Datei. Fehlt die Bestätigung, geht sie
    // ohne Warten den gewohnten Weg.
    Response antwort(Map<String, Object?> inhalt, {int status = 200}) =>
        _json({...inhalt, if (klein) 'stufe': 'klein'}, status: status);
    final fertig = nurWennDa
        ? await videofassungen.vorhanden(speicher, name, original, klein: klein)
        : await videofassungen.bereit(speicher, name, original, klein: klein);
    // `?pruefen=1` fragt nur nach, ohne die Datei zu holen.
    if (fertig != null && anfrage.url.queryParameters['pruefen'] != null) {
      return antwort({'bereit': true});
    }
    if (fertig != null) return dateiAntwort(anfrage, fertig);
    if (nurWennDa) return antwort({'bereit': false}, status: 404);
    if (videofassungen.gescheitert.contains(
      Videofassungen.ziel(speicher, name, klein: klein).path,
    )) {
      return antwort({
        'bereit': false,
        'fehler': 'nicht umwandelbar',
      }, status: 422);
    }
    return antwort({'bereit': false}, status: 202);
  }
}

/// Wo eine Seite der Zeitleiste endet: Zeitpunkt und Kennung der letzten
/// Aufnahme, als Text für die Adresse.
/// Die Bibliothek eines Partners in der Zeitleiste (#299).
class _Partnerquelle {
  _Partnerquelle(this.freigabe, this.bibliothek, this.name);

  final Partnerfreigabe freigabe;
  final Bibliothek bibliothek;
  final String name;

  AppDatabase get db => bibliothek.db;
}

class _Lesezeichen {
  const _Lesezeichen(this.zeit, this.id);

  final DateTime zeit;
  final String id;

  String get text => '${zeit.millisecondsSinceEpoch}~$id';

  /// `null` für alles, was kein Lesezeichen ist – auch für eine Zeit
  /// jenseits dessen, was DateTime fasst (vorher ein 500).
  static _Lesezeichen? lies(String? text) {
    if (text == null) return null;
    final i = text.indexOf('~');
    if (i < 0) return null;
    final zeit = lesezeichenzeit(text.substring(0, i));
    if (zeit == null) return null;
    return _Lesezeichen(zeit, text.substring(i + 1));
  }
}

/// Was eine Bilddatei am Anfang trägt, für die Auslieferung ohne Ort: ein
/// JPEG (der Ort lässt sich herausschneiden), ein Format ohne EXIF (GIF,
/// BMP – es geht, wie es ist) oder etwas anderes (es wird gewandelt).
enum _Bildkopf { jpeg, ohneAngaben, anderes }
