import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/bearbeitung_speichern.dart';
import 'package:kern/services/gleiche_aufnahme.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/pruefsumme.dart';
import 'package:kern/services/videoformate.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:uuid/uuid.dart';

import 'bibliothek.dart';
import 'fotokammer.dart';
import 'speicher.dart';
import 'zeitangaben.dart';
import 'package:kern/services/import_plan.dart';

/// Hochladen in Stücken, die sich nach einem Abbruch fortsetzen lassen –
/// nach dem tus-Protokoll 1.0.0 (Kern und „creation“, „termination“).
///
/// In Stücken, weil Reverse Proxys die Grösse einer Anfrage begrenzen
/// (nginx ohne eigene Einstellung auf 1 MB) und Videos mehrere Gigabyte
/// haben. Nach tus, weil es dafür fertige Clients gibt und das Protokoll
/// genau das festlegt, was hier nötig ist: anlegen, Stand abfragen, an der
/// richtigen Stelle weiterschreiben.
///
/// Ist die letzte Stelle angekommen, geht die Datei durch denselben Import
/// und dieselbe Nachbearbeitung wie in der App (Live Photos, Vorgaben,
/// Regeln, Ortsnamen); danach meldet [nachImport], dass die Auswertung
/// fällig ist. Die Antwort trägt dann `Pv-Ausgang` (`imported`,
/// `duplicateSkipped`, `failed`) und `Pv-Aufnahme` (die Kennung, auch bei
/// einer Dublette).
///
/// Zu den Metadaten (`Upload-Metadata`) gehören `filename` und, von uns
/// dazu, `geaendert` – die Änderungszeit der Datei in Millisekunden. Fehlen
/// Aufnahmedaten in der Datei, ist das der letzte Anhalt für ihr Datum;
/// ohne sie wäre es der Zeitpunkt des Hochladens.
///
/// `bearbeitungVon` (die SHA-256 eines Originals) kennzeichnet eine in der
/// Fotos-App des Telefons bearbeitete Fassung (#271) – eines Fotos oder,
/// seit #750, eines Videos wie einer Zeitlupe: Sie wird nicht als eigene
/// Aufnahme aufgenommen, sondern über das Original gelegt – siehe
/// [_bearbeitung].
///
/// `videofassung` (#769) nennt zu einer solchen Fassung eines Videos das
/// Kennzeichen, unter dem die Fotos-App sie abspielt (`zeitlupe:…`,
/// `bearbeitet:…`). Es ändert sich nur mit der Bearbeitung; die Bytes der
/// Fassung dagegen bei jedem Rendern. Der Server merkt sich Clip und
/// Kennzeichen (`pv_videofassung`) und nimmt dieselbe Fassung kein zweites
/// Mal auf – auch nicht von einem neu eingerichteten Telefon, das sie
/// noch einmal gerendert hat.
///
/// `quelle=kamerarolle` kennzeichnet ein Original aus der Kamerarolle eines
/// Telefons (#516): Liegt dieselbe Aufnahme mit anderen Bytes schon da –
/// iOS liefert dasselbe Foto nach Monaten mit anders geschriebenen
/// Metadaten –, gilt sie als Dublette, und `Pv-Aufnahme` nennt die
/// vorhandene. `bearbeitungVonAufnahme` nennt dazu die Aufnahme, über die
/// eine Bearbeitung gehört, wenn ihr Original so erkannt wurde: Dessen
/// Prüfsumme kennt der Server dann nicht. Der Weg ohne App
/// ([inEinemStueck]) kommt immer aus der Kamerarolle.
///
/// `abgeleitetVon` (die Kennung einer Aufnahme) kennzeichnet eine Datei,
/// die ein Rechner aus dieser Aufnahme gerechnet hat – etwa ein
/// hochskaliertes Foto (#500). Ist die Aufnahme beim Import gesperrt,
/// gelöscht oder im Papierkorb, wird die Datei nicht aufgenommen
/// (`pv_original_gesperrt`, `pv_original_weg`): Sie wäre eine offene
/// Klartextkopie eines gesperrten Fotos (#430). Geprüft wird hier, im
/// selben Schritt wie der Import – der Rechner kennt nur den Stand seines
/// letzten Abgleichs.
class Hochladen {
  Hochladen(
    this.eingang,
    this.bibliothek, {
    this.hoechstens = 64 * 1024 * 1024 * 1024,
    this.nachImport,
    this.neueAufnahme,
    this.pfad = '/api/v1/hochladen',
    this.abschluss,
    this.kammer,
    this.speicher,
    this.leerlauf = uploadLeerlauf,
  });

  /// Sagt jedem Stück den Platz zu, den es braucht (#534) – wie bei den
  /// Beiträgen von Gästen (#483). Vorher prüfte nur der Weg vor dem
  /// Upload [Speicherwaechter.voll], einen Wert bis zu fünf Minuten alt;
  /// viele gleichzeitige Stücke bestanden ihn alle.
  final Speicherwaechter? speicher;

  /// Wie lange ein Stück ohne neue Bytes stehen darf, bevor es mit 408
  /// endet (#534). Ein Telefon, das mitten in einem Stück einschlief, hielt
  /// sonst den Upload: Jede Fortsetzung wartete hinter dem hängenden Stück
  /// ([_laeufe]), bis dessen Verbindung von selbst endete.
  final Duration leerlauf;

  /// Wohin ein Upload mit `kammer` in den Metadaten kommt, statt in die
  /// Bibliothek (#336).
  final Fotokammer? kammer;

  final Directory eingang;

  /// Wohin importiert wird; nur ohne [abschluss] gebraucht.
  final Bibliothek? bibliothek;

  /// Unter welchem Pfad die Uploads liegen (`Location`).
  final String pfad;

  /// Was mit einer vollständigen Datei geschieht, statt sie zu importieren
  /// (der Umzug legt sie an ihren Pfad). Gibt zurück, was in der Antwort
  /// steht: `ausgang` und gegebenenfalls `fehler`. Mit [abschluss] braucht
  /// ein Upload statt eines Dateinamens den Pfad (`pfad`) in den
  /// Metadaten.
  final Future<Map<String, Object?>> Function(
    File datei,
    Map<String, Object?> angaben,
  )?
  abschluss;

  /// Grösste Datei, die angenommen wird.
  final int hoechstens;

  /// Grösste Bearbeitung eines Fotos vom Telefon, die über ihr Original
  /// gelegt wird (#594). Ein JPEG mit 200 Megapixeln hat selten mehr als
  /// 100 MB; was grösser ist, wird gewöhnlich aufgenommen, statt ganz in
  /// den Speicher zu kommen. Die Bearbeitung eines Videos (#750) kommt
  /// nicht in den Speicher; für sie gilt nur [hoechstens].
  static const hoechstensBearbeitung = 256 * 1024 * 1024;

  /// Nach jeder neu aufgenommenen Datei.
  final void Function()? nachImport;

  /// Mit der Kennung jeder neu aufgenommenen Datei, nach [nachImport] –
  /// etwa für die leichte Fassung eines schweren Videos (#394). Auch nach
  /// einer Bearbeitung über ihrem Original (#767): Die Aufnahme behält ihre
  /// Kennung, trägt aber eine neue Datei.
  final void Function(String aufnahme)? neueAufnahme;

  static const _fassung = '1.0.0';
  static final _kennungMuster = RegExp(r'^[0-9a-f-]{36}$');

  /// Je Upload eine Warteschlange: Zwei Stücke derselben Datei gleichzeitig
  /// würden durcheinander geschrieben.
  final _laeufe = <String, Future<void>>{};

  /// Uploads, deren Datei gerade importiert wird: Die `.teil`-Datei ist dann
  /// schon fort, das Ergebnis noch nicht da.
  final _importierend = <String>{};

  /// Ein Upload, der angekommen ist und nie ein Ergebnis bekommen wird: Der
  /// Server fiel beim Import aus, oder der warf. Bis 3.58 meldete er sich
  /// als vollständig, und das Telefon wartete bei jedem Lauf vergeblich
  /// darauf, ohne je zu den Fotos dahinter zu kommen.
  Future<bool> _verwaist(String id, Map<String, Object?> a) async =>
      a['ergebnis'] == null &&
      !_importierend.contains(id) &&
      !await _teil(id).exists();

  Map<String, String> get _tus => const {'tus-resumable': _fassung};

  File _teil(String id) => File(p.join(eingang.path, '$id.teil'));
  File _angaben(String id) => File(p.join(eingang.path, '$id.json'));

  Future<Map<String, Object?>?> _lies(String id) async {
    if (!_kennungMuster.hasMatch(id)) return null;
    final f = _angaben(id);
    if (!await f.exists()) return null;
    return (jsonDecode(await f.readAsString()) as Map).cast<String, Object?>();
  }

  Future<void> _schreib(String id, Map<String, Object?> angaben) =>
      _angaben(id).writeAsString(jsonEncode(angaben), flush: true);

  Response optionen(Request anfrage) => Response(
    204,
    headers: {
      ..._tus,
      'tus-version': _fassung,
      'tus-extension': 'creation,termination',
      'tus-max-size': '$hoechstens',
    },
  );

  Future<Response> anlegen(Request anfrage) async {
    if (anfrage.headers['tus-resumable'] != _fassung) {
      return Response(412, headers: {'tus-version': _fassung});
    }
    final laenge = int.tryParse(anfrage.headers['upload-length'] ?? '');
    if (laenge == null || laenge < 0) {
      return Response(400, body: 'Upload-Length fehlt', headers: _tus);
    }
    // Mit der Grenze, damit der Browser sie nennen kann (statt „Kein
    // Platz“, wie bei vollem Speicher).
    if (laenge > hoechstens) {
      return Response(413, headers: {..._tus, 'tus-max-size': '$hoechstens'});
    }
    // Was jetzt schon nicht mehr passt, braucht nicht erst anzukommen.
    if (!(speicher?.passt(laenge) ?? true)) {
      return Response(507, body: 'Der Speicher ist voll.', headers: _tus);
    }
    final meta = _metadaten(anfrage.headers['upload-metadata']);
    if (meta['xmp'] case final text?) {
      try {
        if (utf8.encode(text).length > Beilagenangaben.hoechstensBytes) {
          throw const FormatException('umfang');
        }
        final j = jsonDecode(text);
        if (j is! Map) throw const FormatException('format');
        Beilagenangaben.aus(j);
      } on FormatException {
        return Response(400, body: 'pv_umzug_angaben_zu_gross', headers: _tus);
      }
    }
    final zielpfad = meta['pfad'];
    for (final schluessel in ['sha256', 'bearbeitungVon']) {
      if (meta[schluessel] != null &&
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(meta[schluessel]!)) {
        return Response(400, body: schluessel, headers: _tus);
      }
    }
    for (final schluessel in ['abgeleitetVon', 'bearbeitungVonAufnahme']) {
      if (meta[schluessel] case final von?
          when !RegExp(r'^[A-Za-z0-9-]{1,128}$').hasMatch(von)) {
        return Response(400, body: schluessel, headers: _tus);
      }
    }
    if (meta['videofassung'] case final k?
        when !RegExp(r'^[\x21-\x7e]{1,200}$').hasMatch(k)) {
      return Response(400, body: 'videofassung', headers: _tus);
    }
    if (abschluss != null &&
        (zielpfad == null ||
            zielpfad.isEmpty ||
            p.isAbsolute(zielpfad) ||
            p.split(zielpfad).any((t) => t == '..' || t == '.'))) {
      return Response(400, body: 'pfad fehlt oder taugt nicht', headers: _tus);
    }
    final name = p.basename(zielpfad ?? meta['filename'] ?? meta['name'] ?? '');
    if (name.isEmpty || name == '.' || name == '..') {
      return Response(400, body: 'Dateiname fehlt', headers: _tus);
    }
    // Was der Import nicht kennt, braucht nicht erst anzukommen: Fünf
    // PSD-Dateien einer Kamerarolle gingen dreimal vollständig hoch, nur
    // um jedes Mal abgelehnt zu werden. (Der Umzug trägt eigene Dateien.)
    if (abschluss == null && !unterstuetztesFormat(name)) {
      return Response(
        415,
        body: 'Format nicht unterstützt: ${p.extension(name)}',
        headers: _tus,
      );
    }
    final id = const Uuid().v4();
    await eingang.create(recursive: true);
    await _teil(id).writeAsBytes(const [], flush: true);
    await _schreib(id, {
      'laenge': laenge,
      'name': name,
      'geaendert': zeitAusText(meta['geaendert']),
      'pfad': ?zielpfad,
      'sha256': ?meta['sha256'],
      'bearbeitungVon': ?meta['bearbeitungVon'],
      'bearbeitungVonAufnahme': ?meta['bearbeitungVonAufnahme'],
      'videofassung': ?meta['videofassung'],
      'abgeleitetVon': ?meta['abgeleitetVon'],
      'quelle': ?(meta['quelle'] == 'kamerarolle' ? 'kamerarolle' : null),
      'art': ?meta['art'],
      'regelstand': ?meta['regelstand'],
      'kammer': ?(meta['kammer'] == '1' && kammer != null ? true : null),
      'xmp': ?meta['xmp'],
      'videoVon': ?meta['videoVon'],
      'videoZeit': ?zeitAusText(meta['videoZeit']),
      'angelegt': DateTime.now().toUtc().toIso8601String(),
    });
    return Response(
      201,
      headers: {..._tus, 'location': '$pfad/$id', 'upload-offset': '0'},
    );
  }

  /// Eine ganze Datei in einer einzigen Anfrage (`PUT /api/v1/sofort`, #308):
  /// Der Körper ist die Datei, `?name=` ihr Name, `?geaendert=` ihre
  /// Aufnahmezeit in Millisekunden.
  ///
  /// So kommen Fotos an, wenn die Handy-App nicht läuft: Unter iOS gibt die
  /// Erweiterung `Sofortsicherung` nur einen Auftrag auf, und das System
  /// schickt die Datei selbst, wann es ihm passt und in einem Stück – tus
  /// beherrscht es nicht. Reisst die Verbindung ab, bleibt hier nichts
  /// liegen: Das System versucht es erneut, und sonst holt die App das
  /// Foto beim nächsten Lauf nach.
  ///
  /// → 201 `{ausgang, aufnahme}`, auch für eine Dublette: Das Foto ist
  /// dann ja auf dem Server. 422, wenn der Import scheitert. Im Kontext
  /// `pv.belegt` die Bytes, die dazukamen (siehe `wennKontingent`).
  Future<Response> inEinemStueck(Request anfrage) async {
    final q = anfrage.url.queryParameters;
    final name = p.basename(q['name'] ?? '');
    if (name.isEmpty || name == '.' || name == '..') {
      return _antwort(400, {'fehler': 'Dateiname fehlt'});
    }
    if (!unterstuetztesFormat(name)) {
      return _antwort(415, {
        'fehler': 'Format nicht unterstützt: ${p.extension(name)}',
      });
    }
    final laenge = anfrage.contentLength;
    if (laenge != null && laenge > hoechstens) {
      return _antwort(413, {'fehler': 'Datei zu gross'});
    }
    final platz = speicher?.sageZu(laenge ?? Speicherwaechter.zusageSchritt);
    if (speicher != null && platz == null) {
      return _antwort(507, {'fehler': 'Der Speicher ist voll.'});
    }
    final id = const Uuid().v4();
    final angaben = <String, Object?>{
      'laenge': laenge,
      'name': name,
      'geaendert': zeitAusText(q['geaendert']),
      'quelle': 'kamerarolle',
      'angelegt': DateTime.now().toUtc().toIso8601String(),
    };
    var angekommen = false;
    _inArbeit.add(id);
    try {
      await eingang.create(recursive: true);
      // Die Angaben zuerst: Nach einem Absturz findet [raeumeAuf] den Rest
      // nur über sie.
      await _schreib(id, angaben);
      final int geschrieben;
      try {
        // Wartet auf die Platte (sonst landet bei schnellem Netz und
        // langsamem Speicher die ganze Datei im Arbeitsspeicher), mit Frist
        // für einen Absender, der nichts mehr schickt.
        geschrieben = await schreibeUpload(
          anfrage.read(),
          _teil(id),
          laenge: laenge ?? hoechstens,
          platz: platz,
          leerlauf: leerlauf,
        );
      } on TimeoutException {
        return _antwort(
          408,
          {'fehler': 'Zeitüberschreitung'},
          {'connection': 'close'},
        );
      } on SpeicherVoll {
        return _antwort(
          507,
          {'fehler': 'Der Speicher ist voll.'},
          {'connection': 'close'},
        );
      }
      angekommen = true;
      if (geschrieben > hoechstens) {
        return _antwort(413, {'fehler': 'Datei zu gross'});
      }
      if (geschrieben == 0 || (laenge != null && geschrieben != laenge)) {
        return _antwort(400, {'fehler': 'unvollständig'});
      }
      final ergebnis = await _importiere(id, angaben);
      // Wann das Telefon liefert, bestimmt das System; ohne diese Spur liesse
      // sich auf dem Server nicht sehen, ob überhaupt etwas ankommt.
      protokoll('Sofortsicherung: ${ergebnis['ausgang']}');
      if (ergebnis['voruebergehend'] == true) {
        return _antwort(503, {'fehler': ergebnis['fehler']});
      }
      if (ergebnis['ausgang'] == 'failed') {
        return _antwort(422, {'fehler': ergebnis['fehler']});
      }
      return _antwort(201, {
        'ausgang': ergebnis['ausgang'],
        'aufnahme': ergebnis['aufnahme'],
      }).change(
        // Was die Grenze des Kontos zählt (#774): die geschriebenen Bytes,
        // bei einer Dublette nichts – sie belegt keinen weiteren Platz.
        context: {
          'pv.belegt': ergebnis['ausgang'] == 'imported' ? geschrieben : 0,
        },
      );
    } finally {
      await _loesche(id);
      _inArbeit.remove(id);
      platz?.gib(geschrieben: angekommen);
    }
  }

  static Response _antwort(
    int status,
    Map<String, Object?> inhalt, [
    Map<String, String> kopf = const {},
  ]) => Response(
    status,
    body: jsonEncode(inhalt),
    headers: {'content-type': 'application/json', ...kopf},
  );

  /// Wie viel von [id] angekommen ist. Nach dem letzten Stück legt
  /// [_importiere] die Datei unter ihrem Namen in einen eigenen Ordner, und
  /// bis das Ergebnis dasteht, gibt es die `.teil`-Datei nicht mehr. Bis
  /// 3.53 warf das jede Abfrage in dieser Zeit als 500 (#262) – ein HEAD
  /// vom Telefon während des Imports einer grossen DNG. Angekommen ist in
  /// dem Moment alles.
  Future<int> _erhalten(String id, Map<String, Object?> a) async {
    final laenge = a['laenge']! as int;
    if (a['ergebnis'] != null) return laenge;
    try {
      return await _teil(id).length();
    } on PathNotFoundException {
      return laenge;
    }
  }

  Future<Response> stand(Request anfrage, String id) async {
    final a = await _lies(id);
    if (a == null) return Response.notFound(null, headers: _tus);
    if (await _verwaist(id, a)) {
      await _loesche(id);
      return Response.notFound(null, headers: _tus);
    }
    final versatz = await _erhalten(id, a);
    return Response.ok(
      null,
      headers: {
        ..._tus,
        'upload-offset': '$versatz',
        'upload-length': '${a['laenge']}',
        'cache-control': 'no-store',
      },
    );
  }

  /// Der Stand als JSON, samt Ergebnis des Imports.
  Future<Response> status(Request anfrage, String id) async {
    final a = await _lies(id);
    if (a == null) return Response.notFound(null);
    if (await _verwaist(id, a)) {
      await _loesche(id);
      return Response.notFound(null);
    }
    return Response.ok(
      jsonEncode({
        'id': id,
        'name': a['name'],
        'laenge': a['laenge'],
        'erhalten': await _erhalten(id, a),
        'ergebnis': a['ergebnis'],
      }),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Future<Response> anhaengen(Request anfrage, String id) {
    final vorher = _laeufe[id] ?? Future<void>.value();
    final fertig = Completer<void>();
    _laeufe[id] = fertig.future;
    return vorher.then((_) => _anhaengen(anfrage, id)).whenComplete(() {
      fertig.complete();
      if (identical(_laeufe[id], fertig.future)) _laeufe.remove(id);
    });
  }

  Future<Response> _anhaengen(Request anfrage, String id) async {
    if (anfrage.headers['tus-resumable'] != _fassung) {
      return Response(412, headers: {'tus-version': _fassung});
    }
    if (anfrage.headers['content-type'] != 'application/offset+octet-stream') {
      return Response(415, headers: _tus);
    }
    final a = await _lies(id);
    if (a == null) return Response.notFound(null, headers: _tus);
    if (a['ergebnis'] != null) return Response(409, headers: _tus);
    if (await _verwaist(id, a)) {
      await _loesche(id);
      return Response.notFound(null, headers: _tus);
    }
    final laenge = a['laenge']! as int;
    final teil = _teil(id);
    final ist = await teil.length();
    if (int.tryParse(anfrage.headers['upload-offset'] ?? '') != ist) {
      return Response(409, headers: {..._tus, 'upload-offset': '$ist'});
    }

    // Bis 3.80 schrieb hier eine Schleife jedes Stück mit `add`, ohne auf
    // die Platte zu warten, ohne Frist und ohne Zusage von Platz (#534).
    final rest = laenge - ist;
    final platz = speicher?.sageZu(rest);
    if (speicher != null && platz == null) {
      return Response(
        507,
        body: 'Der Speicher ist voll.',
        headers: {..._tus, 'upload-offset': '$ist'},
      );
    }
    final int gelesen;
    try {
      gelesen = await schreibeUpload(
        anfrage.read(),
        teil,
        laenge: rest,
        platz: platz,
        leerlauf: leerlauf,
        anhaengen: true,
      );
    } on TimeoutException {
      // Was ankam, bleibt; die Fortsetzung fragt den Stand ab (HEAD).
      return Response(
        408,
        headers: {
          ..._tus,
          'upload-offset': '${await teil.length()}',
          'connection': 'close',
        },
      );
    } on SpeicherVoll {
      return Response(
        507,
        body: 'Der Speicher ist voll.',
        headers: {
          ..._tus,
          'upload-offset': '${await teil.length()}',
          'connection': 'close',
        },
      );
    } finally {
      // Was geschrieben ist, liegt auf der Platte; die nächste Messung
      // sieht es.
      platz?.gib(geschrieben: true);
    }
    final versatz = await teil.length();
    if (gelesen > rest) {
      return Response(413, headers: {..._tus, 'upload-offset': '$versatz'});
    }
    final kopf = {..._tus, 'upload-offset': '$versatz'};
    if (versatz < laenge) return Response(204, headers: kopf);

    final fertig = abschluss;
    final Map<String, Object?> ergebnis;
    _importierend.add(id);
    try {
      ergebnis = fertig == null
          ? await _importiere(id, a)
          : await fertig(_teil(id), a);
      // Beim nächsten Versuch kann es klappen (#316). Als „failed“ gälte das
      // Foto auf dem Rechner als endgültig gescheitert. Die Datei ist fort,
      // darum zählt auch der Stand nicht mehr: Der Client fängt neu an.
      if (ergebnis['voruebergehend'] == true) {
        await _loesche(id);
        return Response(
          503,
          body: 'pv_import_voruebergehend',
          headers: {..._tus, 'retry-after': '5'},
        );
      }
      await _schreib(id, {...a, 'ergebnis': ergebnis});
    } finally {
      _importierend.remove(id);
    }
    // Was die Regeln taten (#528), kodiert wie Pv-Fehler. Nur, wenn es
    // klein bleibt: Ein Reverse Proxy nimmt von der Antwort nur wenige
    // Kilobyte Kopf (nginx: 4 oder 8 KB) und meldete sonst 502. Fehlt die
    // Zeile, steht es im Stand (GET).
    final regeln = switch (ergebnis['regeln']) {
      final Map<String, Object?> r => Uri.encodeComponent(jsonEncode(r)),
      _ => null,
    };
    return Response(
      204,
      headers: {
        ...kopf,
        if (regeln != null && regeln.length <= regelkopfHoechstens)
          'pv-regeln': regeln,
        'pv-ausgang': ergebnis['ausgang']! as String,
        if (ergebnis['aufnahme'] != null)
          'pv-aufnahme': ergebnis['aufnahme']! as String,
        // Warum nicht – sonst sah der Rechner nur „failed“ (#335).
        // Kodiert, weil eine Kopfzeile nur ASCII tragen darf.
        if (ergebnis['fehler'] case final String fehler)
          'pv-fehler': Uri.encodeComponent(fehler),
        if (ergebnis['kammer'] case final String k) 'pv-kammer': k,
      },
    );
  }

  /// Die vollständige Datei unter ihrem Namen in einen eigenen Ordner
  /// legen – der Import nimmt den Namen aus dem Pfad – und importieren.
  Future<Map<String, Object?>> _importiere(
    String id,
    Map<String, Object?> a,
  ) async {
    final ordner = Directory(p.join(eingang.path, id));
    await ordner.create();
    final datei = await _teil(
      id,
    ).rename(p.join(ordner.path, a['name']! as String));
    try {
      // Geprüft beim Anlegen; hier auch für Angaben von vorher.
      if (zeitpunktAus(a['geaendert']) case final zeit?) {
        await datei.setLastModified(zeit);
      }
      // In die Fotokammer statt in die Bibliothek (#336): Dort bleibt die
      // Datei, bis jemand sie freigibt – dann geht sie durch
      // [importiereDatei] wie jeder Upload.
      if (a['kammer'] == true) {
        if (kammer case final k?) {
          return await k.lege(
            datei,
            beilage: Beilagenangaben.ausText(a['xmp']),
          );
        }
      }
      return await importiereDatei(datei, a);
    } finally {
      await ordner.delete(recursive: true);
    }
  }

  /// [datei] – allein in einem Ordner, unter ihrem Namen – in die
  /// Bibliothek, mit Bearbeitungen vom Telefon, Plan und Nachbearbeitung.
  /// Auch der Weg aus der Fotokammer.
  Future<Map<String, Object?>> importiereDatei(
    File datei,
    Map<String, Object?> a,
  ) async {
    final b = bibliothek!;
    if (a['abgeleitetVon'] case final String von) {
      final original = await b.db.assetById(von);
      if (original == null || original.isTrashed) {
        return {'ausgang': 'failed', 'fehler': 'pv_original_weg'};
      }
      if (original.isLocked) {
        return {'ausgang': 'failed', 'fehler': 'pv_original_gesperrt'};
      }
    }
    final ausDerKamerarolle = a['quelle'] == 'kamerarolle';
    if (a['bearbeitungVon'] case final String von) {
      final r = await _bearbeitung(
        b,
        datei,
        von,
        vonAufnahme: a['bearbeitungVonAufnahme'] as String?,
        kennzeichen: a['videofassung'] as String?,
      );
      if (r != null) {
        nachImport?.call();
        // Die neue Datei bekommt ihre eigene leichte Fassung (#767), wie
        // jede neu aufgenommene (#394). Bis 3.91 galt bei einer Zeitlupe
        // sonst die des Clips weiter, oder es gab bis zum ersten Abruf
        // keine.
        if (r['ausgang'] == 'imported' && r['aufnahme'] is String) {
          neueAufnahme?.call(r['aufnahme']! as String);
        }
        return r;
      }
      // Kein Original dazu: wie jede andere Datei aufnehmen.
    }
    if (a['regelstand'] != null &&
        a['regelstand'] !=
            await ImportPlanDienst(b.db, b.importe).aktuellerRegelstand()) {
      return {'ausgang': 'failed', 'fehler': 'pv_import_regeln_geaendert'};
    }
    final dienst = ImportPlanDienst(b.db, b.importe);
    final plan = a['regelstand'] == null
        ? null
        : await dienst.erstelle([datei.path]);
    if (plan != null && plan.regelstand != a['regelstand']) {
      return {'ausgang': 'failed', 'fehler': 'pv_import_regeln_geaendert'};
    }
    final eintrag = plan?.eintraege.single;
    final r = await b.importe.importFile(
      datei.path,
      erwartetePruefsumme: a['sha256'] as String?,
      erwarteteAngaben: eintrag?.angaben,
      ausDerKamerarolle: ausDerKamerarolle,
      beiEintrag: plan == null
          ? null
          : (id) => dienst.uebernehme(plan, eintrag!, id),
    );
    var aufnahme = r.assetId;
    if (r.outcome == ImportOutcome.imported && aufnahme != null) {
      await _uebernimmVideoangaben(b, aufnahme, a);
      // Wie in der App: Scheitert die Nachbearbeitung, ist die Datei
      // trotzdem aufgenommen – das darf dem Client nicht als Fehler
      // erscheinen, sonst lädt er sie noch einmal hoch.
      try {
        await b.nachbearbeitung.neueAufnahme(
          aufnahme,
          regelnAnwenden: plan == null,
        );
      } catch (e) {
        protokoll('Nachbearbeitung von ${a['name']} gescheitert: $e');
      }
      // Was am Rechner neben dem Foto lag (#346).
      try {
        await Beilagenangaben.ausText(a['xmp'])?.wendeAn(b.db, aufnahme);
      } catch (e) {
        protokoll('Beilage von ${a['name']} nicht übernommen: $e');
      }
      nachImport?.call();
      neueAufnahme?.call(aufnahme);
    }
    if (r.outcome == ImportOutcome.duplicateSkipped) {
      if (aufnahme != null) {
        // Dieselbe Aufnahme mit anderen Bytes (#516).
        protokoll('${a['name']} liegt schon als dieselbe Aufnahme vor');
      } else {
        final summe = await sha256.bind(datei.openRead()).first;
        aufnahme = await b.kennungFuer(summe.toString());
      }
    }
    if (r.outcome == ImportOutcome.failed) {
      protokoll('Import von ${a['name']} gescheitert: ${r.error}');
    }
    return {
      'ausgang': r.outcome.name,
      'aufnahme': aufnahme,
      'fehler': r.error,
      if (r.voruebergehend) 'voruebergehend': true,
      // Was die Regeln dem neuen Foto gaben – für den Beleg im Browser
      // (#528). Nur mit Plan: Ohne ihn greifen die Regeln erst in der
      // Nachbearbeitung, und was sie taten, steht nirgends.
      if (r.outcome == ImportOutcome.imported && eintrag != null)
        'regeln': regelbeleg(eintrag),
    };
  }

  /// Was die Regeln und Kameravorgaben für [e] tun – im Plan vorher wie im
  /// Ergebnis danach (#528).
  static Map<String, Object?> regelbeleg(ImportPlanEintrag e) => {
    'regeln': e.regeln,
    'vorgabe': ?e.vorgabe,
    'alben': e.alben,
    'tags': e.tags,
    'favorit': e.favorit,
    'archivieren': e.archivieren,
    'ohneZiel': e.regelnOhneZiel,
  };

  /// Ein Standbild aus einem Video trägt Zeit, Ort und Kamera des Videos
  /// (#302): Es selbst hat keine Angaben und stünde sonst beim heutigen Tag.
  Future<void> _uebernimmVideoangaben(
    Bibliothek b,
    String aufnahme,
    Map<String, Object?> a,
  ) async {
    final von = a['videoVon'], zeit = zeitpunktAus(a['videoZeit']);
    if (von is! String || zeit == null) return;
    final video = await b.db.assetById(von);
    if (video == null || video.isLocked) return;
    await b.db.uebernimmVideoangaben(aufnahme, video, zeit);
  }

  /// Legt eine in der Fotos-App des Telefons bearbeitete Fassung über ihr
  /// Original (#271), wie eine Bearbeitung am Rechner (siehe
  /// [speichereBearbeitung]): Die Aufnahme behält Kennung, Alben,
  /// Schlagwörter, Personen und Sterne und zeigt danach die Bearbeitung;
  /// das bisherige Original liegt als Variante dahinter.
  ///
  /// Bis 3.50.3 sicherte das Telefon nur das Original – jede Bearbeitung
  /// aus der Fotos-App fehlte in Photo Vault.
  ///
  /// [vonSumme] ist die Prüfsumme des Originals, [vonAufnahme] die
  /// Aufnahme, als die der Server es erkannt hat, auch mit anderen Bytes
  /// (#516). Wurde das Foto schon einmal bearbeitet, liegt das Original als
  /// Variante hinter der ersten Bearbeitung; die neue gehört dann auf die
  /// Hauptversion, und die erste rückt ebenfalls als Variante dahinter.
  ///
  /// Ein Video (#750) – die Zeitlupe vom iPhone, wie die Fotos-App sie
  /// abspielt – gehört ebenso über sein Original, den Clip mit 120 oder
  /// 240 Bildern je Sekunde; bis 3.90 kam nur der, und jede Zeitlupe lief
  /// in Photo Vault in Echtzeit. `null`, wenn es kein passendes Original
  /// gibt, wenn ein Foto über ein Video gehörte oder umgekehrt, oder wenn
  /// die Datei weder JPEG noch MP4/QuickTime ist – dann wird sie gewöhnlich
  /// aufgenommen. Ist das Original gesperrt oder im Papierkorb, kommt sie
  /// gar nicht an: `duplicateSkipped` ohne Kennung (#765).
  ///
  /// Mit [kennzeichen] (#769): Ging dieselbe Fassung dieses Clips schon und
  /// liegt noch da, ist sie eine Dublette – `duplicateSkipped` mit der
  /// Hauptversion, auch wenn ihre Bytes andere sind. Bis 3.91 legte jedes
  /// neue Rendern (ein neu eingerichtetes Telefon, ein verlorener Stand)
  /// eine weitere Variante über die Zeitlupe. Bearbeitungen derselben
  /// Aufnahme laufen nacheinander: Zwei gleichzeitige sahen beide noch das
  /// alte Original, und die zweite legte sich über eine Datei, die es
  /// nicht mehr gab.
  Future<Map<String, Object?>?> _bearbeitung(
    Bibliothek b,
    File datei,
    String vonSumme, {
    String? vonAufnahme,
    String? kennzeichen,
  }) async {
    // Das Telefon liefert die Bearbeitung eines Fotos als JPEG,
    // speichereBearbeitung legt sie als .jpg ab. Kopf und Grösse zuerst
    // (#594): Bis 3.84 kam jede Datei mit `bearbeitungVon` ganz in den
    // Speicher, bevor sich zeigte, dass sie gar kein JPEG ist – ein Upload
    // darf bis zu [hoechstens] gross sein. Die eines Videos kommt als MP4
    // oder QuickTime (`ftyp` an vierter Stelle) und nie in den Speicher.
    final kopf = await datei
        .openRead(0, 12)
        .fold(<int>[], (alle, teil) => alle..addAll(teil));
    final jpeg = kopf.length >= 3 && kopf[0] == 0xFF && kopf[1] == 0xD8;
    final video =
        !jpeg &&
        kopf.length >= 8 &&
        String.fromCharCodes(kopf.sublist(4, 8)) == 'ftyp' &&
        videoEndungen.contains(p.extension(datei.path).toLowerCase());
    if (!jpeg && !video) return null;
    if (jpeg && await datei.length() > hoechstensBearbeitung) return null;
    final paar = video ? kennzeichen : null;
    // Vor dem Lesen: Eine schon bekannte Fassung braucht keine Prüfsumme.
    if (paar != null) {
      if (await _bekannteFassung(b, vonSumme, paar) case final r?) return r;
    }
    final bytes = jpeg ? await datei.readAsBytes() : null;
    final summe = bytes != null
        ? sha256.convert(bytes).toString()
        : await pruefsummeDerDatei(datei.path);
    Future<Map<String, Object?>> dublette(String schon) async {
      if (paar != null) await b.merkeVideofassung(vonSumme, paar, summe);
      return {
        'ausgang': 'duplicateSkipped',
        'aufnahme': await b.verborgen(schon) ? null : schon,
      };
    }

    if (await b.kennungFuer(summe) case final schon?) return dublette(schon);
    final kennung =
        await b.kennungFuer(vonSumme) ??
        (vonAufnahme != null && await b.db.assetById(vonAufnahme) != null
            ? vonAufnahme
            : null);
    if (kennung == null) return null;
    var ziel = await b.db.assetById(kennung);
    // Liegt es als Doppel aus der Sicherung im Papierkorb, gehört die
    // Bearbeitung auf die Aufnahme, die an seiner Stelle blieb (#517). Das
    // Telefon kennt nur die Kennung seines Uploads; ohne diesen Schritt kam
    // die Bearbeitung als eigene Aufnahme neben das Original.
    if (ziel != null && ziel.isTrashed) {
      ziel = await behalteneAufnahmeZu(b.db, b.pfade, ziel) ?? ziel;
    }
    final stapel = ziel?.stackId;
    if (ziel != null &&
        stapel != null &&
        istVariantenstapel(stapel) &&
        !ziel.isStackCover) {
      for (final m in await b.db.assetsInStack(stapel)) {
        if (m.isStackCover) ziel = m;
      }
    }
    if (ziel == null) return null;
    // Gesperrt oder im Papierkorb (#765): nicht darüber und auch nicht als
    // eigene Aufnahme. Bis 3.91 nahm der Rückfall in [importiereDatei] die
    // Fassung dann wie jede andere Datei auf – unter anderem Namen, also
    // ohne die Erkennung derselben Aufnahme (#516) –, und ein gesperrtes
    // oder gelöschtes Video stand als neues, offenes in der Zeitleiste.
    // Seit 1.6.1 holt das Telefon die Fassung jeder schon gesicherten
    // Zeitlupe nach. Ohne Kennung wie bei Beiträgen zu verborgenen
    // Aufnahmen (#426).
    if (ziel.isLocked || ziel.isTrashed) {
      protokoll(
        'Bearbeitung vom Telefon zu einer gesperrten oder gelöschten '
        'Aufnahme verworfen',
      );
      return {'ausgang': 'duplicateSkipped', 'aufnahme': null};
    }
    if (ziel.type != (video ? 'VIDEO' : 'IMAGE')) return null;
    final id = ziel.id;
    return _nacheinander(id, () async {
      // Was eine Bearbeitung davor schon getan hat (#769): dieselbe Fassung
      // abgelegt, oder die Aufnahme trägt inzwischen eine andere Datei.
      if (paar != null) {
        if (await _bekannteFassung(b, vonSumme, paar) case final r?) return r;
      }
      if (await b.kennungFuer(summe) case final schon?) return dublette(schon);
      final jetzt = await b.db.assetById(id);
      if (jetzt == null || jetzt.isLocked || jetzt.isTrashed) {
        return {'ausgang': 'duplicateSkipped', 'aufnahme': null};
      }
      await speichereBearbeitung(
        db: b.db,
        paths: b.pfade,
        asset: jetzt,
        jpeg: bytes,
        video: video ? datei : null,
        importe: b.importe,
        // Schon gerechnet (#766): Ein Video noch einmal ganz zu lesen
        // kostete Sekunden. Die Datei gehört dem Upload, der danach ohnehin
        // geht; sie wird verschoben statt kopiert, wo der Eingang auf
        // derselben Platte liegt.
        pruefsumme: summe,
        verschieben: true,
      );
      if (paar != null) await b.merkeVideofassung(vonSumme, paar, summe);
      protokoll(
        'Bearbeitung vom Telefon über ${jetzt.originalFileName} gelegt',
      );
      return {'ausgang': 'imported', 'aufnahme': id};
    });
  }

  /// Die laufende Bearbeitung je Aufnahme (siehe [_bearbeitung]).
  final _bearbeitungen = <String, Future<void>>{};

  /// [arbeit], sobald keine andere Bearbeitung der Aufnahme [id] mehr läuft.
  Future<T> _nacheinander<T>(String id, Future<T> Function() arbeit) async {
    final vorher = _bearbeitungen[id];
    final fertig = Completer<void>();
    _bearbeitungen[id] = fertig.future;
    try {
      if (vorher != null) await vorher;
      return await arbeit();
    } finally {
      fertig.complete();
      if (identical(_bearbeitungen[id], fertig.future)) {
        _bearbeitungen.remove(id);
      }
    }
  }

  /// `duplicateSkipped` mit der Hauptversion, wenn die Fassung [kennzeichen]
  /// des Clips [clip] schon ging und noch in der Bibliothek liegt (#769).
  Future<Map<String, Object?>?> _bekannteFassung(
    Bibliothek b,
    String clip,
    String kennzeichen,
  ) async {
    final fassung = await b.videofassung(clip, kennzeichen);
    if (fassung == null) return null;
    final schon = await b.kennungFuer(fassung);
    if (schon == null) return null;
    protokoll(
      'Dieselbe Videofassung kam noch einmal; nicht noch einmal abgelegt',
    );
    return {
      'ausgang': 'duplicateSkipped',
      'aufnahme': await b.verborgen(schon) ? null : schon,
    };
  }

  Future<Response> verwerfen(Request anfrage, String id) async {
    final a = await _lies(id);
    if (a == null) return Response.notFound(null, headers: _tus);
    await _loesche(id);
    return Response(204, headers: _tus);
  }

  Future<void> _loesche(String id) async {
    for (final f in [_teil(id), _angaben(id)]) {
      if (await f.exists()) await f.delete();
    }
  }

  /// Höchstens so lang ist die Kopfzeile `Pv-Regeln`.
  static const regelkopfHoechstens = 1024;

  /// Je Anfrage an [plane] höchstens so viele Dateien, Stücke je Datei und
  /// Bytes in allen Stücken. Der Körper ist JSON mit Base64 und darf 8 MB
  /// nicht überschreiten (Abgleichsgrenzen.stapelBytes).
  static const planDateien = 100;
  static const planStuecke = 16;
  static const planBytes = 5 * 1024 * 1024;

  /// Wie es um die Regeln steht, bevor der Browser hochlädt (#528): Der
  /// [ImportPlan.regelstand], den ein Upload mitträgt, und ob es Regeln und
  /// Kameravorgaben gibt, die beim Import greifen können. Gibt es keine,
  /// braucht es keine Vorschau.
  Future<Map<String, Object?>> planstand() async {
    final b = bibliothek!;
    final regeln = await b.db.allAutomationRules();
    return {
      'regelstand': await ImportPlanDienst(
        b.db,
        b.importe,
      ).aktuellerRegelstand(),
      'regeln': regeln.where((r) => r.triggerType != 'aiTag').length,
      'vorgaben': (await b.db.select(b.db.cameraPresets).get()).length,
      'spaetereRegeln': regeln.where((r) => r.triggerType == 'aiTag').length,
    };
  }

  /// Was der Import mit Dateien täte, die noch nicht hochgeladen sind
  /// (#528) – derselbe [ImportPlanDienst] wie in der Rechner-App.
  ///
  /// Der Browser liest keine Aufnahmedaten. Er schickt je Datei Name,
  /// Grösse, Änderungszeit, Prüfsumme und Auszüge: Anfang und Ende, bei
  /// Videos den `moov`-Kasten. Hier entsteht daraus eine Datei in voller
  /// Grösse, deren Rest Lücken sind (auf Linux ohne Platz zu belegen), und
  /// die gewohnten Leser finden darin, was sie suchen. Fehlt ihnen etwas,
  /// steht ein geschätztes Datum im Plan; was beim Import wirklich greift,
  /// meldet dann das Ergebnis (`regeln`).
  ///
  /// Wirft [FormatException] `pv_import_regeln_geaendert`, wenn sich die
  /// Regeln während der Prüfung ändern.
  Future<Map<String, Object?>> plane(List<Auszug> dateien) async {
    final b = bibliothek!;
    final kennung = const Uuid().v4();
    final ordner = Directory(p.join(eingang.path, kennung));
    _inArbeit.add(kennung);
    await ordner.create(recursive: true);
    try {
      // Je Datei ihr Pfad – `null`, wenn sie sich nicht anlegen liess, etwa
      // über 4 GB auf FAT32 oder ohne Platz auf einem Dateisystem ohne
      // Lücken. Dann ist nur diese Datei nicht prüfbar, nicht alle.
      final pfade = <String?>[];
      final summen = <String, String>{};
      for (var i = 0; i < dateien.length; i++) {
        final d = dateien[i];
        final datei = File(p.join(ordner.path, '$i', d.name));
        try {
          await datei.parent.create();
          final raf = await datei.open(mode: FileMode.write);
          try {
            await raf.truncate(d.groesse);
            for (final (ab, bytes) in d.stuecke) {
              await raf.setPosition(ab);
              await raf.writeFrom(bytes);
            }
          } finally {
            await raf.close();
          }
          if (d.geaendert case final zeit?) await datei.setLastModified(zeit);
        } on FileSystemException catch (e) {
          protokoll('Plan für ${d.name} nicht möglich: ${e.message}');
          pfade.add(null);
          try {
            await datei.delete();
          } on FileSystemException {
            // Dann räumt das finally den Ordner.
          }
          continue;
        }
        pfade.add(datei.path);
        if (d.sha256 case final s?) summen[datei.path] = s;
      }
      final plan = await ImportPlanDienst(
        b.db,
        b.importe,
      ).erstelle(pfade.nonNulls.toList(), pruefsummen: summen);
      final nachPfad = plan.nachPfad;
      return {
        'regelstand': plan.regelstand,
        'spaetereRegeln': plan.spaetereRegeln,
        'dateien': [
          for (final pfad in pfade)
            if (nachPfad[pfad] case final e?)
              {
                'art': e.art.name,
                if (e.angaben case final a?) ...{
                  'datum': a.datum.toIso8601String(),
                  'geschaetzt': a.datumGeschaetzt,
                },
                ...regelbeleg(e),
              }
            else
              {'art': ImportPlanArt.fehler.name},
        ],
      };
    } finally {
      try {
        await ordner.delete(recursive: true);
      } finally {
        _inArbeit.remove(kennung);
      }
    }
  }

  /// So lange darf ein Upload stehen, ohne dass ein Byte dazukommt, bevor
  /// [raeumeAuf] ihn verwirft (#703). Bis 3.89 waren es sieben Tage, und
  /// geprüft wurde nur beim Start: Im Browser abgebrochene Videos lagen als
  /// halbe Dateien im Eingang, und bei fast voller Platte fand jeder neue
  /// Versuch noch weniger Platz.
  static const restFrist = Duration(days: 2);

  /// So lange, wenn der Speicher knapp oder voll ist.
  static const restFristKnapp = Duration(hours: 12);

  /// Ordner im Eingang, an denen gerade gearbeitet wird (ein Plan, ein
  /// Foto in einem Stück): Die lässt [raeumeAuf] liegen.
  final _inArbeit = <String>{};

  /// Räumt Uploads weg, die seit [alter] nicht weitergingen (sonst
  /// [restFrist], bei knappem Speicher [restFristKnapp]), Angaben zu
  /// fertigen, die so lange niemand abgefragt hat, und Ordner von Importen,
  /// die ein Neustart abgebrochen hat. Läuft beim Öffnen der Bibliothek und
  /// im Takt des Papierkorbs; was gerade läuft, bleibt.
  ///
  /// Zählt die letzte Änderung an Angaben **oder** Teil: Die Angaben
  /// schreibt nur das Anlegen und der Abschluss. Eine Sicherung, die ein
  /// grosses Video über Tage in Hintergrundläufen fortsetzt, würde sonst
  /// mitten im Hochladen verworfen.
  Future<int> raeumeAuf({Duration? alter, DateTime? jetzt}) async {
    if (!await eingang.exists()) return 0;
    final frist =
        alter ??
        switch (speicher?.stufe) {
          Speicherstufe.knapp || Speicherstufe.voll => restFristKnapp,
          _ => restFrist,
        };
    var weg = 0;
    final grenze = (jetzt ?? DateTime.now()).subtract(frist);
    bool laeuft(String id) =>
        _importierend.contains(id) ||
        _inArbeit.contains(id) ||
        _laeufe.containsKey(id);
    Future<bool> alt(File f) async {
      try {
        return !(await f.lastModified()).isAfter(grenze);
      } on FileSystemException {
        return false;
      }
    }

    await for (final e in eingang.list()) {
      // Der Ordner eines Imports, den ein Neustart abgebrochen hat.
      if (e is Directory) {
        final id = p.basename(e.path);
        if (_kennungMuster.hasMatch(id) && !laeuft(id)) {
          try {
            await e.delete(recursive: true);
            weg++;
          } on FileSystemException {
            // Inzwischen fort.
          }
        }
        continue;
      }
      if (e is! File) continue;
      final name = p.basename(e.path);
      final String id;
      if (name.endsWith('.json')) {
        id = p.basenameWithoutExtension(name);
        if (!await alt(e)) continue;
        final teil = _teil(id);
        if (await teil.exists() && !await alt(teil)) continue;
      } else if (name.endsWith('.teil')) {
        // Ein Teil ohne Angaben: Der Server fiel zwischen beiden aus.
        id = p.basenameWithoutExtension(name);
        if (await _angaben(id).exists() || !await alt(e)) continue;
      } else {
        continue;
      }
      if (!_kennungMuster.hasMatch(id) || laeuft(id)) continue;
      await _loesche(id);
      weg++;
    }
    return weg;
  }

  /// `Upload-Metadata`: Paare aus Schlüssel und Base64-Wert, durch Kommas
  /// getrennt.
  static Map<String, String> _metadaten(String? kopf) {
    final aus = <String, String>{};
    for (final paar in (kopf ?? '').split(',')) {
      final teile = paar.trim().split(' ');
      if (teile.isEmpty || teile.first.isEmpty) continue;
      try {
        aus[teile.first] = teile.length > 1
            ? utf8.decode(base64.decode(teile[1]))
            : '';
      } on FormatException {
        // Ein unlesbarer Wert ist kein Grund, den Upload abzulehnen –
        // fehlt dadurch der Name, sagt das die Prüfung danach.
      }
    }
    return aus;
  }
}

/// Eine Datei, die erst noch hochgeladen wird, in Auszügen – für
/// [Hochladen.plane] (#528).
class Auszug {
  const Auszug({
    required this.name,
    required this.groesse,
    this.geaendert,
    this.sha256,
    this.stuecke = const [],
  });

  final String name;
  final int groesse;
  final DateTime? geaendert;
  final String? sha256;

  /// Ab welcher Stelle welche Bytes.
  final List<(int, Uint8List)> stuecke;

  int get bytes => stuecke.fold(0, (n, s) => n + s.$2.length);

  /// Aus der Anfrage: `{name, groesse, geaendert?, sha256?, stuecke: [[ab,
  /// base64], …]}`. `null`, wenn etwas nicht taugt – ein Stück ausserhalb
  /// der Datei, ein Name mit Pfad, eine Grösse über [hoechstens].
  static Auszug? ausJson(Object? j, {required int hoechstens}) {
    if (j is! Map) return null;
    final name = j['name'], groesse = j['groesse'], summe = j['sha256'];
    final roh = j['stuecke'] ?? const <Object?>[];
    if (name is! String ||
        name.isEmpty ||
        utf8.encode(name).length > 255 ||
        p.basename(name) != name ||
        name == '.' ||
        name == '..' ||
        name.contains('\u0000')) {
      return null;
    }
    if (groesse is! int || groesse < 0 || groesse > hoechstens) return null;
    if (summe != null &&
        (summe is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(summe))) {
      return null;
    }
    if (roh is! List || roh.length > Hochladen.planStuecke) return null;
    final stuecke = <(int, Uint8List)>[];
    for (final s in roh) {
      if (s is! List || s.length != 2) return null;
      final ab = s[0], text = s[1];
      if (ab is! int || text is! String || ab < 0) return null;
      final Uint8List bytes;
      try {
        bytes = base64.decode(text);
      } on FormatException {
        return null;
      }
      if (ab + bytes.length > groesse) return null;
      stuecke.add((ab, bytes));
    }
    return Auszug(
      name: name,
      groesse: groesse,
      geaendert: zeitpunktAus(j['geaendert']),
      sha256: summe as String?,
      stuecke: stuecke,
    );
  }
}
