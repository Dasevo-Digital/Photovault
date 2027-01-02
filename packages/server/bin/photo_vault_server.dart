import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kern/auswertung/auswertungen.dart' show Analysestufe;
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/geo_data_catalog.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:onnxruntime_api/onnxruntime_api.dart';
import 'package:path/path.dart' as p;
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main(List<String> argumente) async {
  // Der abgeschottete Prüfprozess für Dateien von Gästen – ohne die
  // Einstellungen des Servers, die er nicht braucht und nicht sehen soll.
  if (argumente.isNotEmpty && argumente.first == 'gast-pruefen') {
    gastProzessEinrichten();
    exit(await gastPruefen(argumente.sublist(1)));
  }
  // Eine falsche Einstellung: eine Zeile und 78 (EX_CONFIG), kein
  // Stacktrace – auch für das Lebenszeichen.
  final Einstellungen e;
  try {
    e = Einstellungen.ausUmgebung();
  } on ArgumentError catch (f) {
    stderr.writeln(f.message);
    exit(78);
  }
  if (argumente.contains('--lebenszeichen')) exit(await _lebenszeichen(e));
  if (argumente.isNotEmpty) exit(await verwalte(argumente, e));

  protokollZiel = (meldung) =>
      stdout.writeln('${DateTime.now().toIso8601String()} $meldung');
  // Zwischendateien unter PV_DATEN/tmp (#534) – nur hier, beim Server
  // selbst: Die Kommandozeile räumte sonst einem laufenden Server weg, was
  // er gerade schreibt.
  final reste = await Zwischenordner.richteEin(e.daten);
  if (reste > 0) {
    protokoll('$reste Zwischendateien eines früheren Laufs entfernt');
  }
  // Auf dem Server gibt es keinen nativen Kanal einer App: Bilder, Videos
  // und Ton gehen über die Werkzeuge (ffmpeg, libheif, LibRaw).
  Bildwerkzeuge.standard = const WerkzeugBildwerkzeuge();

  // Zeigt der Kommandozeile, dass hier ein Server läuft (#533).
  final laufsperre = await Laufsperre.nimm(e.daten);
  final sdb = Serverdatenbank.oeffne(e.serverdatenbank);
  final tresor = Tresorschluessel.ladeOderLegeAn(e.tresorschluessel);
  final konten = Kontodienst(
    sdb,
    tresor,
    totpPflicht: e.totpPflicht,
    sicherungSchwelle: e.geraeteWarnung,
  );
  if (e.alteZugangsdatei.existsSync()) {
    protokoll(
      '${e.alteZugangsdatei.path} gilt nicht mehr – angemeldet wird mit '
      'Konto und Gerät. Die Datei kann weg.',
    );
  }
  if (zeitzonenhinweis(DateTime.now()) case final hinweis?) {
    protokoll(hinweis);
  }
  if (konten.alle().isEmpty) {
    protokoll(
      'Noch kein Konto. Das erste legt die App beim Verbinden an (aus dem '
      'Heimnetz) – oder: photo_vault_server konto anlegen NAME',
    );
  }

  final onnx = await _starteOnnx(e);
  final modelle = Modelle();
  if (onnx != null) modelle.richteEin(e.modelle.path);
  final bibliotheken = Bibliotheken(
    wurzel: e.bibliotheken,
    eingang: e.eingang,
    modelle: modelle,
    ortsverzeichnis: await _ladeOrtsverzeichnis(e.geodaten),
    selbst: e.selbstRechnen,
    lebendeZeichen: konten.freigaben.zeichenVon,
  );
  if (e.selbstRechnen.isEmpty) {
    protokoll(
      'Selbst gerechnet wird nichts – alles übernimmt die Rechenhilfe '
      'verbundener Rechner',
    );
  } else if (e.selbstRechnen.length < Analysestufe.values.length) {
    protokoll(
      'Selbst gerechnet wird nur: '
      '${e.selbstRechnen.map((s) => s.name).join(', ')} – den Rest '
      'übernimmt die Rechenhilfe verbundener Rechner',
    );
  }
  final oidc = e.oidc == null ? null : Oidc(e.oidc!);
  final speicher = Speicherwaechter(
    e.daten,
    warnAnteil: e.speicherWarnung,
    mindestFrei: e.speicherMindestGb * 1000 * 1000 * 1000,
  )..starte();
  final aussensicherung = Aussensicherung(
    daten: e.daten,
    wurzel: e.sicherung,
    tresor: tresor,
  );
  final sicherung = Serversicherung(
    daten: e.daten,
    ziel: e.sicherung,
    tresor: tresor,
    konten: konten,
    bibliotheken: bibliotheken,
    um: e.sicherungUm,
    nachDemLauf: aussensicherung.jetzt,
    serverdatenbank: sdb.db,
    tresorDatei: e.tresorschluessel,
  )..starte();
  final papierkorb = Papierkorbablauf(
    konten: konten,
    bibliotheken: bibliotheken,
  )..starte();
  final albumregeln = Albumregelablauf(
    konten: konten,
    bibliotheken: bibliotheken,
  )..starte();
  final nachlass = Nachlassablauf(konten)..starte();
  // Die Abo-Adressen der Familienkalender (#763), alle sechs Stunden.
  final kalender = Kalenderablauf(konten.kalender)..starte();
  // Benachrichtigungen (#535): was die Gesundheit sieht, Sperren von
  // Konten und Anfragen auf einen Nachlass.
  final meldeziel = e.melden;
  final melder = meldeziel == null ? null : Melder(meldeziel);
  final meldungen = melder == null
      ? null
      : (Gesundheitsmeldungen(
          Gesundheit(
            konten: konten,
            bibliotheken: bibliotheken,
            speicher: speicher,
            sicherung: sicherung,
            aussensicherung: aussensicherung,
          ),
          melder,
        )..starte());
  if (melder != null) {
    konten.beiSperre = (k, text) => unawaited(
      melder.melde(
        'sperre.${k.id}',
        titel: 'Photo Vault: Konto gesperrt',
        text: text,
        ruhe: const Duration(hours: 1),
      ),
    );
    konten.nachlass.beiAnfrage = (eintrag, besitzer, kontakt) => unawaited(
      melder.melde(
        'nachlass.$besitzer.$kontakt',
        titel: 'Photo Vault: Anfrage auf einen Nachlass',
        text:
            '„${konten.konto(kontakt)?.name ?? kontakt}“ verlangt Zugang zur '
            'Bibliothek von „${konten.konto(besitzer)?.name ?? besitzer}“ – '
            'ohne Widerspruch ab '
            '${eintrag.faellig?.toIso8601String().substring(0, 10) ?? '?'}.',
        ruhe: const Duration(days: 1),
      ),
    );
    protokoll(
      'Benachrichtigungen an ${meldeziel!.adresse.host} '
      '(${meldeziel.art.name})',
    );
  }
  if (e.sicherung != null) {
    protokoll(
      'Sicherung nach ${e.sicherung!.path}, täglich um '
      '${e.sicherungUm.stunde.toString().padLeft(2, '0')}:'
      '${e.sicherungUm.minute.toString().padLeft(2, '0')}'
      '${sicherung.eingerichtet ? '' : ' – noch nicht eingerichtet (App: Einstellungen → Server)'}',
    );
  }

  // Dateien von Gästen: in einem eigenen Prozess, wenn möglich ohne Netz.
  final gastpruefung = Gastpruefung(
    verbotenePfade: [await e.daten.resolveSymbolicLinks()],
  );
  unawaited(
    gastpruefung.abschottung.then(
      (a) => protokoll(
        a.ohneNetz
            ? 'Dateien von Gästen: isolierte Prüfung bereit'
            : 'Dateien von Gästen: isolierte Prüfung nicht verfügbar; Uploads werden abgewiesen',
      ),
    ),
  );
  final karte = e.karten ? Kartenkacheln(e.kartenkacheln) : null;
  final laufende = LaufendeAnfragen();
  // Der Weg übers Heimnetz (#699), wenn PV_HEIMADRESSE ihn nennt.
  final heimadresse = e.heimadresse;
  final heimnetz = heimadresse == null
      ? null
      : Heimnetzweg(
          adresse: heimadresse,
          zertifikat: Heimnetzzertifikat.ladeOderLegeAn(
            e.heimnetzzertifikat,
            heimadresse.host,
          ),
        );
  final api = laufende.middleware(
    baueApi(
      konten: konten,
      bibliotheken: bibliotheken,
      absender: Absender(e.proxys),
      oidc: oidc,
      beschleunigerZustand: onnx?.zustand,
      speicher: speicher,
      sicherung: sicherung,
      aussensicherung: aussensicherung,
      web: e.web,
      oeffentlich: e.oeffentlich,
      gastpruefung: gastpruefung,
      karte: karte,
      heimnetz: heimnetz,
      // Die Objektivprofile aus Lensfun (#792) liegen bei den Modellen.
      vollentwicklungen: Vollentwicklungen(
        objektivprofil: Serverobjektivprofile(e.modelle).suche,
      ),
    ),
  );
  final server = await shelf_io.serve(api, e.adresse, e.port);
  // Auf allen Adressen: Im Docker-Bild sieht der Server das Heimnetz nur
  // über die Weiterleitung des Ports. Was nicht aus dem eigenen Netz
  // kommt, weist [nurAusDemHeimnetz] ab.
  final heimserver = heimnetz == null
      ? null
      : await shelf_io.serve(
          nurAusDemHeimnetz(api),
          InternetAddress.anyIPv4,
          e.heimnetzPort,
          securityContext: heimnetz.zertifikat.kontext,
        );
  if (heimnetz != null && heimserver != null) {
    heimserver.autoCompress = true;
    protokoll(
      'Heimnetz: ${heimnetz.adresse} (TLS auf Port ${heimserver.port}, '
      'Zertifikat ${heimnetz.zertifikat.fingerabdruck.substring(0, 16)}…)',
    );
  }
  protokoll(
    e.web == null
        ? 'Weboberfläche: keine (PV_WEB)'
        : 'Weboberfläche unter /app/ aus ${e.web!.path}',
  );
  server.autoCompress = true;
  // Jede Bibliothek holt beim Öffnen nach, was offen blieb (Neustart
  // mitten in der Auswertung, neue Modelle) – erst, wenn der Server schon
  // lauscht. Vorher stand er dafür sieben Sekunden taub, und der Proxy
  // meldete nach jedem Neustart 502. Wer währenddessen eine Bibliothek
  // braucht, wartet auf dasselbe Öffnen (`fuer` hält es fest).
  unawaited(() async {
    for (final k in konten.alle()) {
      try {
        await bibliotheken.fuer(k.id);
      } catch (fehler) {
        protokoll('Bibliothek von ${k.name} nicht geöffnet: $fehler');
      }
    }
    // Neues von der Familie (#721): der erste Blick in geteilte Alben und
    // einem Partner gezeigte Bibliotheken (#747), auf die noch niemand sah
    // – sonst gälte, was bis zum ersten Öffnen der Neuigkeiten hineinkommt,
    // als alt.
    try {
      final n = await Neuigkeitenapi(
        konten: konten,
        bibliotheken: bibliotheken,
      ).beobachteUngesehene();
      if (n > 0) {
        protokoll(
          'Neuigkeiten: $n geteilte Alben und Bibliotheken erstmals gesehen',
        );
      }
    } catch (fehler) {
      protokoll('Neuigkeiten: geteilte Alben nicht gesehen: $fehler');
    }
  }());
  protokoll(
    'Photo Vault Server auf http://${e.adresse}:${server.port} – '
    'Daten in ${e.daten.path}',
  );
  protokoll(
    'Anmeldung: TOTP ${e.totpPflicht ? 'Pflicht' : 'freiwillig'}'
    '${oidc == null ? '' : ', OIDC über ${e.oidc!.aussteller} '
              '(Weiterleitung: ${e.oidc!.rueckruf})'}'
    '${e.proxys.isEmpty ? '' : ', vertraute Proxys: ${e.proxys.join(', ')}'}',
  );
  final installiert = [
    for (final h in modelle.alle)
      if (h.installiert) h.name,
  ];
  protokoll(
    installiert.isEmpty
        ? 'Keine Modelle eingerichtet – es wird nichts ausgewertet, was eines '
              'braucht'
        : 'Modelle: ${installiert.join(', ')}',
  );

  final signale = StreamController<ProcessSignal>.broadcast();
  ProcessSignal.sigint.watch().listen(signale.add);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(signale.add);
  await signale.stream.first;
  protokoll('Beende …');
  // Erst zu Ende bringen, was läuft (#534): Nichts Neues mehr annehmen,
  // auf die laufenden Anfragen und eine laufende Sicherung warten,
  // höchstens [_beendenFrist]. Ein zweites Signal beendet sofort.
  final frist = DateTime.now().add(_beendenFrist);
  final anfragenFertig = laufende.beende(_beendenFrist);
  await server.close();
  await heimserver?.close();
  await bibliotheken.kuendigeEndeAn();
  sicherung.beende();
  if (laufende.anzahl > 0 || sicherung.laeuft) {
    protokoll(
      'Warte auf ${laufende.anzahl} laufende Anfragen'
      '${sicherung.laeuft ? ' und die Sicherung' : ''} '
      '(höchstens ${_beendenFrist.inSeconds} s)',
    );
  }
  final zweites = signale.stream.first.then((_) => false);
  final alleFertig = await Future.any([
    () async {
      final anfragen = await anfragenFertig;
      final rest = frist.difference(DateTime.now());
      final gesichert = await sicherung
          .warteAufLauf()
          .then((_) => true)
          .timeout(
            rest.isNegative ? Duration.zero : rest,
            onTimeout: () => false,
          );
      return anfragen && gesichert;
    }(),
    zweites,
  ]);
  if (!alleFertig) {
    protokoll(
      'Beende ohne weiteres Warten: ${laufende.anzahl} Anfragen'
      '${sicherung.laeuft ? ' und die Sicherung' : ''} noch offen',
    );
  }
  speicher.beende();
  meldungen?.beende();
  melder?.schliesse();
  papierkorb.beende();
  albumregeln.beende();
  nachlass.beende();
  kalender.beende();
  await bibliotheken.schliesseAlle();
  oidc?.schliesse();
  karte?.schliesse();
  sdb.schliesse();
  onnx?.beende();
  await laufsperre?.gibFrei();
  exit(0);
}

/// So lange wartet das Beenden auf laufende Anfragen und eine laufende
/// Sicherung (#534). systemd gibt 120 Sekunden (TimeoutStopSec), Docker
/// ohne `--stop-timeout` nur 10.
const _beendenFrist = Duration(seconds: 90);

/// ONNX Runtime über FFI, falls eine Bibliothek angegeben ist. Ohne sie
/// rechnet kein Modell – der Server läuft trotzdem.
Future<FfiOnnxPlattform?> _starteOnnx(Einstellungen e) async {
  final bibliothek = e.onnxRuntime;
  if (bibliothek == null) {
    protokoll('PV_ONNXRUNTIME nicht gesetzt – ohne KI-Auswertung');
    return null;
  }
  try {
    final plattform = await FfiOnnxPlattform.starte(
      bibliothek.path,
      beschleuniger: e.beschleuniger,
      zwischenspeicher: e.beschleunigerZwischenspeicher.path,
    );
    OnnxRuntimePlatform.instance = plattform;
    protokoll('ONNX Runtime ${plattform.fassung} aus ${bibliothek.path}');
    if (plattform.fassung != geprueftFassung) {
      protokoll(
        'Die App rechnet mit ONNX Runtime $geprueftFassung – auf der CPU '
        'können Ergebnisse minimal abweichen',
      );
    }
    if (!e.beschleuniger.istCpu) {
      final verfuegbar = await plattform.getAvailableProviders();
      protokoll(
        'Beschleuniger ${e.beschleuniger} (die Bibliothek kennt '
        '${verfuegbar.join(', ')}); jedes Modell rechnet zur Gegenprobe '
        'zuerst auch auf der CPU',
      );
    }
    return plattform;
  } catch (fehler) {
    protokoll('ONNX Runtime nicht ladbar (${bibliothek.path}): $fehler');
    return null;
  }
}

/// Das GeoNames-Verzeichnis für Ortsnamen, falls seine drei Dateien da
/// sind.
Future<ReverseGeocoder?> _ladeOrtsverzeichnis(Directory ordner) async {
  final staedte = File(p.join(ordner.path, GeoDataCatalog.citiesFileName));
  final regionen = File(p.join(ordner.path, GeoDataCatalog.admin1FileName));
  final laender = File(p.join(ordner.path, GeoDataCatalog.countryFileName));
  if (!staedte.existsSync() ||
      !regionen.existsSync() ||
      !laender.existsSync()) {
    protokoll('Keine GeoNames-Daten in ${ordner.path} – ohne Ortsnamen');
    return null;
  }
  try {
    return await ReverseGeocoder.loadFromFiles(
      citiesFile: staedte,
      admin1File: regionen,
      countryFile: laender,
    );
  } catch (fehler) {
    protokoll('GeoNames-Daten nicht lesbar: $fehler');
    return null;
  }
}

/// Fragt den laufenden Server nach seinem Lebenszeichen – für den
/// HEALTHCHECK im Docker-Bild, das dafür kein curl braucht. 0 heisst: er
/// antwortet und kann arbeiten.
///
/// Seit #535 fragt es `/api/v1/gesundheit`: Ein Server, dessen Speicher
/// voll ist oder dessen Datenbank kein Schreiben mehr annimmt, antwortete
/// vorher weiter „gesund“. Eine gescheiterte Sicherung macht ihn nicht
/// krank ([lebenszeichenKrank]). Lässt der Server die Frage nicht zu (eine
/// Adresse ausserhalb des Heimnetzes), gilt wie bisher `/api/v1/zustand`.
Future<int> _lebenszeichen(Einstellungen e) async {
  final adresse = switch (e.adresse) {
    '0.0.0.0' => '127.0.0.1',
    '::' => '::1',
    final a => a,
  };
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  Future<(int, String)> frage(String pfad) async {
    final anfrage = await client.getUrl(
      Uri(scheme: 'http', host: adresse, port: e.port, path: pfad),
    );
    final antwort = await anfrage.close();
    final text = await utf8.decoder.bind(antwort).join();
    return (antwort.statusCode, text);
  }

  // Unter der Frist des HEALTHCHECK im Docker-Bild (10 s).
  Future<int> pruefe() async {
    final (status, text) = await frage('/api/v1/gesundheit');
    if (status == 200 || status == 503) {
      final j = jsonDecode(text);
      if (j is Map<String, Object?>) return lebenszeichenKrank(j) ? 1 : 0;
    }
    final (zustand, _) = await frage('/api/v1/zustand');
    return zustand == 200 ? 0 : 1;
  }

  try {
    return await pruefe().timeout(const Duration(seconds: 8));
  } catch (_) {
    return 1;
  } finally {
    client.close(force: true);
  }
}
