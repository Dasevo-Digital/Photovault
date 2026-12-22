import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/services/blur_detection.dart';
import 'package:kern/services/bild_lesen.dart';
import 'package:kern/db/database.dart';
import 'package:kern/berechne.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/import_service.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:uuid/uuid.dart';

import 'bibliothek.dart';
import 'bibliotheken.dart';
import 'anmeldung_api.dart';
import 'dateiantwort.dart';
import 'vollbild.dart';

/// Die Schärfe einer Vorschau (#348), isolate-tauglich. Nur die Bildmitte:
/// Dort steht meist das Motiv, und eine Serie unterscheidet sich darin, ob es
/// sitzt, nicht ob der Hintergrund Struktur hat. Durch den Ausschnitt rechnet
/// [computeBlurScore] zudem mit doppelt so vielen Bildpunkten vom Motiv.
double? schaerfeDerVorschau(Uint8List bytes) {
  final bild = decodeImageBytes(bytes);
  if (bild == null) return null;
  final b = (bild.width * 0.6).round(), h = (bild.height * 0.6).round();
  return computeBlurScore(
    img.copyCrop(
      bild,
      x: (bild.width - b) ~/ 2,
      y: (bild.height - h) ~/ 2,
      width: b,
      height: h,
    ),
  );
}

/// Wohin Fotos beim Freigeben kommen (#349): wer 55 Bilder eines Spiels
/// sichtet, will die zehn guten nicht danach noch einsammeln.
class Freigabeziel {
  const Freigabeziel({
    this.album,
    this.schlagwoerter = const [],
    this.breite,
    this.laenge,
  });

  /// Nach dem Namen, damit mehrere Stapel im selben Album landen. Gibt es
  /// keines, entsteht es beim ersten Foto.
  final String? album;
  final List<String> schlagwoerter;
  final double? breite;
  final double? laenge;

  /// `null`, wenn nichts Brauchbares drinsteht.
  static Freigabeziel? aus(Object? j) {
    if (j is! Map) return null;
    final album = j['album'], tags = j['schlagwoerter'];
    final b = j['breite'], l = j['laenge'];
    final z = Freigabeziel(
      album: album is String && album.trim().isNotEmpty ? album.trim() : null,
      schlagwoerter: tags is List
          ? [
              for (final t in tags)
                if (t is String && t.trim().isNotEmpty) t.trim(),
            ]
          : const [],
      breite: b is num && b.abs() <= 90 ? b.toDouble() : null,
      laenge: l is num && l.abs() <= 180 ? l.toDouble() : null,
    );
    return z.album == null &&
            z.schlagwoerter.isEmpty &&
            (z.breite == null || z.laenge == null)
        ? null
        : z;
  }
}

/// Die Fotokammer eines Kontos (#336): Fotos, die schon auf dem Server
/// liegen, aber noch nicht in der Bibliothek – bis man sie freigibt oder
/// verwirft.
///
/// **Wozu.** Von einer Speicherkarte kommen 55 Fotos eines Fussballspiels,
/// von denen zehn taugen. Gingen alle gleich in die Bibliothek, stünden die
/// 45 anderen in der Zeitleiste, in der Suche, auf der Karte und auf dem
/// Handy, bis man sie wieder loswird. In der Kammer liegen sie schon auf dem
/// Server, aber nirgends sonst zu sehen. Die nächtliche Sicherung nimmt sie
/// trotzdem mit, in einem eigenen Ordner (`FotokammerSicherung`, #341).
///
/// **Warum neben der Bibliothek statt darin.** Eine Aufnahme in der
/// Bibliothek, die nur nicht erscheinen soll, bräuchte an jeder der über
/// hundert Stellen, die heute gesperrte Fotos ausblenden, eine zweite
/// Bedingung – und Handy, Browser und Rechner müssten sie alle kennen. Eine
/// vergessene Stelle zeigte genau die Fotos, die man noch nicht wollte.
/// Hier liegt nur die Datei mit zwei kleinen Bildern daneben; erst
/// „Freigeben“ führt sie durch denselben Import wie jeden Upload, samt
/// Regeln, Vorgaben und Auswertung.
///
/// Je Eintrag ein Ordner `fotokammer/<Kennung>/` mit der Datei unter ihrem
/// Namen, `miniatur.jpg`, `vorschau.jpg` und `angaben.json`. Die Angaben
/// werden zuletzt geschrieben: Ein Ordner ohne sie ist ein abgebrochener
/// Rest und zählt nicht.
class Fotokammer {
  Fotokammer(this.bibliothek)
    : ordner = Directory(p.join(bibliothek.ordner.path, 'fotokammer'));

  final Bibliothek bibliothek;
  final Directory ordner;

  /// Nimmt eine Datei in die Bibliothek auf wie jeden Upload – gesetzt von
  /// [Hochladen], dessen Import das ist. Die Datei liegt dabei allein in
  /// einem Ordner, unter ihrem Namen.
  late Future<Map<String, Object?>> Function(
    File datei,
    Map<String, Object?> angaben,
  )
  importiere;

  static final _kennungMuster = RegExp(r'^[0-9a-f-]{36}$');

  /// Kantenlänge der Vorschau: dieselbe wie in der Bibliothek.
  static const vorschauKante = 2048;

  final _inArbeit = <String>{};

  Directory _platz(String id) => Directory(p.join(ordner.path, id));
  File _angaben(String id) => File(p.join(_platz(id).path, 'angaben.json'));
  File miniatur(String id) => File(p.join(_platz(id).path, 'miniatur.jpg'));
  File vorschau(String id) => File(p.join(_platz(id).path, 'vorschau.jpg'));
  File _sichtung(String id) => File(p.join(_platz(id).path, 'sichtung.json'));
  File _schaerfe(String id) => File(p.join(_platz(id).path, 'schaerfe.txt'));

  static bool gueltig(String id) => _kennungMuster.hasMatch(id);

  static const _belegteNamen = {
    'miniatur.jpg',
    'vorschau.jpg',
    'angaben.json',
    'sichtung.json',
    'schaerfe.txt',
    'vollbild',
  };

  /// Der Dateiname im Ordner eines Eintrags. Ein Foto namens `vorschau.jpg`
  /// würde sonst von seiner eigenen Vorschau überschrieben, und liegt es als
  /// harter Link hier (#337), träfe das auch das Original der Bibliothek.
  static String _platzName(String name) =>
      _belegteNamen.contains(name.toLowerCase()) ? 'foto_$name' : name;

  /// Legt [datei] in die Kammer – vollständig angekommen, mit Namen und
  /// Änderungszeit. Was die Bibliothek oder die Kammer schon hat, kommt
  /// nicht noch einmal hinein; die Antwort gleicht dann der eines Imports
  /// (`duplicateSkipped`).
  ///
  /// [beilage]: was neben dem Foto auf dem Rechner lag (#346). Sterne und
  /// Ablehnung gelten gleich als Sichtung, der Rest kommt beim Freigeben.
  Future<Map<String, Object?>> lege(
    File datei, {
    Beilagenangaben? beilage,
  }) async {
    final b = bibliothek;
    final ImportDateiangaben a;
    try {
      a = await b.importe.untersucheDatei(datei.path);
    } on Object catch (e) {
      return {'ausgang': 'failed', 'fehler': '$e'};
    }
    // Ohne `pruefsummeNoetig` rechnet die Untersuchung sie immer.
    final summe = a.pruefsumme!;
    if (await b.kennungFuer(summe) case final schon?) {
      return {'ausgang': 'duplicateSkipped', 'aufnahme': schon};
    }
    for (final e in await _alleAngaben()) {
      if (e['sha256'] == summe) {
        return {'ausgang': 'duplicateSkipped', 'kammer': e['id']};
      }
    }
    final id = const Uuid().v4();
    final platz = _platz(id);
    await platz.create(recursive: true);
    try {
      final ziel = await _verschiebe(
        datei,
        File(p.join(platz.path, _platzName(p.basename(datei.path)))),
      );
      final (breite, hoehe) = await _bilder(ziel, id, istBild: a.istBild);
      if (breite != null) await _misseSchaerfe(id);
      if (beilage != null && (beilage.sterne != null || beilage.abgelehnt)) {
        await _sichtung(id).writeAsString(
          jsonEncode({
            'sterne': beilage.sterne ?? 0,
            'abgelehnt': beilage.abgelehnt,
          }),
          flush: true,
        );
      }
      await _angaben(id).writeAsString(
        jsonEncode({
          'id': id,
          'name': p.basename(ziel.path),
          'groesse': a.bytes,
          'sha256': summe,
          'geaendert':
              (a.geaendert ?? await ziel.lastModified()).millisecondsSinceEpoch,
          'datum': a.datum.toUtc().toIso8601String(),
          'kamera': ?a.kamera,
          'modell': ?a.modell,
          'art': a.istBild ? 'IMAGE' : 'VIDEO',
          'breite': ?breite,
          'hoehe': ?hoehe,
          'angelegt': DateTime.now().toUtc().toIso8601String(),
          'beilage': ?beilage?.alsMap(),
        }),
        flush: true,
      );
      return {'ausgang': 'kammer', 'kammer': id};
    } on Object catch (e) {
      await platz.delete(recursive: true);
      return {
        'ausgang': 'failed',
        'fehler': '$e',
        if (importFehlerVoruebergehend(e)) 'voruebergehend': true,
      };
    }
  }

  /// Legt die Aufnahme [kennung] der Bibliothek zurück in die Kammer
  /// (#337) – etwa die 14 Fotos einer Karte, die schon hereinkamen, damit
  /// sie mit den übrigen gesichtet werden.
  ///
  /// **Warum über den Papierkorb.** Die Aufnahme verschwindet so sofort
  /// überall, auf jedem Gerät, ohne dass eine Abfrage etwas Neues lernen
  /// muss – und sie behält alles: Alben, Bewertungen, Personen,
  /// Bearbeitungen. „Freigeben“ holt sie aus dem Papierkorb zurück statt sie
  /// neu zu importieren. Leert sich der Papierkorb vorher, bleibt die Datei
  /// in der Kammer, und Freigeben importiert sie neu.
  ///
  /// Die Datei liegt als harter Link in der Kammer, wo das geht: kein
  /// zusätzlicher Platz, und sie überlebt das endgültige Löschen der
  /// Aufnahme.
  Future<Map<String, Object?>> ausDerBibliothek(String kennung) async {
    final b = bibliothek;
    final a = await b.db.assetById(kennung);
    if (a == null || a.isTrashed) {
      return {'aufnahme': kennung, 'ausgang': 'unbekannt'};
    }
    if (a.isLocked) return {'aufnahme': kennung, 'ausgang': 'gesperrt'};
    final quelle = b.pfade.absolute(a.relativePath);
    if (!await quelle.exists()) {
      return {
        'aufnahme': kennung,
        'ausgang': 'failed',
        'fehler': 'Original fehlt',
      };
    }
    // Schon einmal hierher gelegt (und der Papierkorb kam nicht mehr dazu)?
    String? id;
    for (final e in await liste()) {
      if (e['aufnahme'] == kennung) id = e['id'] as String?;
    }
    if (id == null) {
      id = const Uuid().v4();
      final platz = _platz(id);
      await platz.create(recursive: true);
      try {
        final name = p.basename(a.originalFileName);
        final ziel = File(
          p.join(platz.path, name.isEmpty ? 'foto' : _platzName(name)),
        );
        await _verknuepfe(quelle, ziel);
        final (breite, hoehe) = await _bilderAus(a, ziel, id);
        await _angaben(id).writeAsString(
          jsonEncode({
            'id': id,
            'name': p.basename(ziel.path),
            'groesse': await ziel.length(),
            'sha256': a.checksum,
            'geaendert': (await ziel.lastModified()).millisecondsSinceEpoch,
            'datum': a.fileCreatedAt.toUtc().toIso8601String(),
            'kamera': ?a.cameraMake,
            'modell': ?a.cameraModel,
            'art': a.type == 'VIDEO' ? 'VIDEO' : 'IMAGE',
            'breite': ?breite,
            'hoehe': ?hoehe,
            'angelegt': DateTime.now().toUtc().toIso8601String(),
            // Woher es kam: Freigeben holt diese Aufnahme zurück.
            'aufnahme': kennung,
          }),
          flush: true,
        );
      } on Object catch (e) {
        await platz.delete(recursive: true);
        return {'aufnahme': kennung, 'ausgang': 'failed', 'fehler': '$e'};
      }
    }
    await b.db.fuehreAus(InDenPapierkorb([kennung]));
    return {'aufnahme': kennung, 'ausgang': 'kammer', 'kammer': id};
  }

  /// Ein harter Link, sonst eine Kopie; die Änderungszeit bleibt.
  static Future<void> _verknuepfe(File von, File nach) async {
    if (!Platform.isWindows) {
      try {
        final r = await Process.run('ln', [von.path, nach.path]);
        if (r.exitCode == 0) return;
      } on ProcessException {
        // Kein ln – dann kopieren.
      }
    }
    final zeit = await von.lastModified();
    await von.copy(nach.path);
    await nach.setLastModified(zeit);
  }

  /// Vorschau und Miniatur einer Aufnahme: die vorhandenen, wo es sie
  /// gibt, sonst neu aus der Datei.
  Future<(int?, int?)> _bilderAus(AssetData a, File datei, String id) async {
    final pf = bibliothek.pfade;
    final vorhanden = a.previewRelativePath;
    if (vorhanden == null || !await pf.absolute(vorhanden).exists()) {
      return _bilder(datei, id, istBild: a.type != 'VIDEO');
    }
    await pf.absolute(vorhanden).copy(vorschau(id).path);
    final klein = a.thumbnailRelativePath;
    if (klein != null && await pf.absolute(klein).exists()) {
      await pf.absolute(klein).copy(miniatur(id).path);
    } else {
      final m = await berechne(
        decodeAndResizeThumbnail,
        await vorschau(id).readAsBytes(),
      );
      if (m != null) await miniatur(id).writeAsBytes(m.jpegBytes, flush: true);
    }
    return (a.widthPx, a.heightPx);
  }

  /// Umbenennen, über Dateisysteme hinweg kopieren.
  static Future<File> _verschiebe(File von, File nach) async {
    try {
      return await von.rename(nach.path);
    } on FileSystemException {
      final zeit = await von.lastModified();
      final kopie = await von.copy(nach.path);
      await kopie.setLastModified(zeit);
      await von.delete();
      return kopie;
    }
  }

  /// Vorschau und Miniatur; gibt die Masse der Vorschau zurück. Ohne
  /// Wandler bleibt es bei der Datei – die Kammer zeigt dann ein Zeichen.
  Future<(int?, int?)> _bilder(
    File datei,
    String id, {
    required bool istBild,
  }) async {
    final w = bibliothek.bildwerkzeuge;
    Uint8List? gross;
    try {
      gross = istBild
          ? await w.convertToJpegBytes(datei, maxDimension: vorschauKante)
          : (await w.generateVideoThumbnail(
              datei,
              maxDimension: vorschauKante,
            ))?.jpegBytes;
    } on Object catch (e) {
      protokoll('Fotokammer: keine Vorschau für ${p.basename(datei.path)}: $e');
    }
    if (gross == null) return (null, null);
    await vorschau(id).writeAsBytes(gross, flush: true);
    final klein = await berechne(decodeAndResizeThumbnail, gross);
    if (klein == null) return (null, null);
    await miniatur(id).writeAsBytes(klein.jpegBytes, flush: true);
    return (klein.width, klein.height);
  }

  /// Sterne und Ablehnung von [id]; leer, solange niemand gesichtet hat.
  /// In einer eigenen Datei: Die Angaben ändern sich nie, darauf verlässt
  /// sich die Sicherung (#345).
  Future<Map<String, Object?>> _sichtungVon(String id) async {
    try {
      final j = jsonDecode(await _sichtung(id).readAsString());
      if (j is Map) return j.cast<String, Object?>();
    } on Object {
      // Noch nicht gesichtet.
    }
    return const {};
  }

  /// Merkt sich das Urteil über [id]. Was nicht angegeben ist, bleibt.
  ///
  /// Der Reihe nach: Schnelle Tastendrücke kommen als Anfragen, die sich
  /// überholen können, und das spätere Urteil soll gelten.
  Future<bool> sichte(String id, {int? sterne, bool? abgelehnt}) {
    final fertig = _sichtReihe.then(
      (_) => _sichte(id, sterne: sterne, abgelehnt: abgelehnt),
    );
    _sichtReihe = fertig.then((_) {}, onError: (_) {});
    return fertig;
  }

  Future<void> _sichtReihe = Future.value();

  Future<bool> _sichte(String id, {int? sterne, bool? abgelehnt}) async {
    if (await eintrag(id) == null || _inArbeit.contains(id)) return false;
    final alt = await _sichtungVon(id);
    final teil = File('${_sichtung(id).path}.neu');
    try {
      await teil.writeAsString(
        jsonEncode({
          'sterne': sterne ?? alt['sterne'] ?? 0,
          'abgelehnt': abgelehnt ?? alt['abgelehnt'] ?? false,
        }),
        flush: true,
      );
      await teil.rename(_sichtung(id).path);
      return true;
    } on FileSystemException {
      // Inzwischen freigegeben oder verworfen.
      return false;
    }
  }

  /// Legt die freigegebene Aufnahme ab, wo sie hin soll. Scheitert das, ist
  /// das Foto trotzdem in der Bibliothek, und das zählt.
  Future<void> _bringeAnsZiel(Freigabeziel? z, String? kennung) async {
    if (z == null || kennung == null) return;
    final db = bibliothek.db;
    try {
      // Auf die Fassung, die man sieht – die freigegebene Datei kann gerade
      // hinter dasselbe Foto in einem anderen Format gerückt sein.
      final aufnahme = await db.sichtbareFassung(kennung);
      if (z.album case final name?) {
        var album = (await db.alleAlben())
            .where((a) => a.name == name)
            .firstOrNull
            ?.id;
        if (album == null) {
          album = const Uuid().v4();
          await db.fuehreAus(AlbumAnlegen(album, name, DateTime.now()));
        }
        await db.fuehreAus(AlbumFuellen(album, [aufnahme]));
      }
      for (final t in z.schlagwoerter) {
        await db.fuehreAus(SchlagwortAnheften([aufnahme], t));
      }
      // Der Ort aus der Kamera bleibt: Er ist die genauere Angabe.
      if ((z.breite, z.laenge) case (final b?, final l?)) {
        final a = await db.assetById(aufnahme);
        if (a != null && a.latitude == null) {
          await db.fuehreAus(OrtSetzen([aufnahme], b, l));
        }
      }
    } on Object catch (e) {
      protokoll('Fotokammer: Ziel für $kennung nicht gesetzt: $e');
    }
  }

  /// Die Sterne aus der Sichtung gehen mit in die Bibliothek.
  Future<void> _uebertrageSterne(int? sterne, String? aufnahme) async {
    if (sterne == null || sterne <= 0 || aufnahme == null) return;
    final db = bibliothek.db;
    final ziel = await db.sichtbareFassung(aufnahme);
    // Die Hauptversion behält höhere Sterne, die sie schon hat.
    if (ziel != aufnahme &&
        ((await db.assetById(ziel))?.rating ?? 0) >= sterne) {
      return;
    }
    await db.fuehreAus(BewertungSetzen([ziel], sterne));
  }

  /// Die Datei von [id], wenn es ein Foto ist.
  Future<File?> original(String id) async {
    final e = await eintrag(id);
    if (e == null || e['art'] != 'IMAGE') return null;
    final f = File(p.join(_platz(id).path, p.basename('${e['name']}')));
    return await f.exists() ? f : null;
  }

  /// Wo die gewandelte Fassung von [id] liegt: im Ordner des Eintrags, also
  /// fort, sobald der Eintrag fort ist. Ein Unterordner, denn [Vollbilder]
  /// räumt in seinem Ordner auf und darf dabei nie das Original treffen.
  Directory vollbildOrdner(String id) =>
      Directory(p.join(_platz(id).path, 'vollbild'));

  /// Die Angaben aller vollständigen Einträge, ungeordnet. Liest je Eintrag
  /// nur eine Datei: Das läuft bei jedem Upload.
  Future<List<Map<String, Object?>>> _alleAngaben() async {
    if (!await ordner.exists()) return [];
    final r = <Map<String, Object?>>[];
    await for (final e in ordner.list(followLinks: false)) {
      if (e is! Directory || !gueltig(p.basename(e.path))) continue;
      final f = File(p.join(e.path, 'angaben.json'));
      try {
        final j = jsonDecode(await f.readAsString());
        if (j is Map) r.add(j.cast<String, Object?>());
      } on Object {
        // Noch nicht fertig oder kaputt: kein Eintrag.
      }
    }
    return r;
  }

  /// Alle vollständigen Einträge mit dem Urteil und der Schärfe, nach
  /// Aufnahmedatum.
  Future<List<Map<String, Object?>>> liste() async {
    final r = <Map<String, Object?>>[];
    final ohneSchaerfe = <String>[];
    for (final j in await _alleAngaben()) {
      final id = j['id']! as String;
      final schaerfe = await _schaerfeVon(id);
      if (schaerfe == null && j['breite'] != null) ohneSchaerfe.add(id);
      r.add({...j, ...await _sichtungVon(id), 'schaerfe': ?schaerfe});
    }
    r.sort(
      (x, y) =>
          '${x['datum']}${x['name']}'.compareTo('${y['datum']}${y['name']}'),
    );
    if (ohneSchaerfe.isNotEmpty) unawaited(_messeNach(ohneSchaerfe));
    return r;
  }

  Future<double?> _schaerfeVon(String id) async {
    try {
      return double.tryParse(await _schaerfe(id).readAsString());
    } on Object {
      return null;
    }
  }

  Future<void> _misseSchaerfe(String id) async {
    try {
      final s = await berechne(
        schaerfeDerVorschau,
        await vorschau(id).readAsBytes(),
      );
      if (s != null) await _schaerfe(id).writeAsString('$s', flush: true);
    } on Object catch (e) {
      protokoll('Fotokammer: Schärfe von $id nicht gemessen: $e');
    }
  }

  var _misstNach = false;

  /// Einträge von vor der Messung (#348), einer nach dem anderen und ohne
  /// dass jemand darauf wartet.
  Future<void> _messeNach(List<String> ids) async {
    if (_misstNach) return;
    _misstNach = true;
    try {
      for (final id in ids) {
        if (await vorschau(id).exists()) await _misseSchaerfe(id);
      }
    } finally {
      _misstNach = false;
    }
  }

  Future<Map<String, Object?>?> eintrag(String id) async {
    if (!gueltig(id)) return null;
    try {
      final j = jsonDecode(await _angaben(id).readAsString());
      return j is Map ? j.cast<String, Object?>() : null;
    } on Object {
      return null;
    }
  }

  /// Nimmt [id] in die Bibliothek auf. Danach ist der Eintrag fort – auch
  /// wenn die Bibliothek das Foto schon hatte. Scheitert der Import, bleibt
  /// er liegen.
  ///
  /// Mit [ohneAbgelehnte] bleibt, was beim Eintreffen abgelehnt ist
  /// (`ausgang: abgelehnt`) – das Gegenstück zu `nurAbgelehnte` beim
  /// Verwerfen (#396): Lehnte ein anderes Gerät ein Foto ab, nachdem die
  /// Sichtung ihre Liste geholt hatte, kam es sonst in die Bibliothek.
  Future<Map<String, Object?>> freigeben(
    String id, {
    Freigabeziel? ziel,
    bool ohneAbgelehnte = false,
  }) async {
    final e = await eintrag(id);
    if (e == null || !_inArbeit.add(id)) {
      return {'id': id, 'ausgang': 'unbekannt'};
    }
    final sichtung = await _sichtungVon(id);
    if (ohneAbgelehnte && sichtung['abgelehnt'] == true) {
      _inArbeit.remove(id);
      return {'id': id, 'ausgang': 'abgelehnt'};
    }
    final sterne = sichtung['sterne'] as int?;
    try {
      // Kam es aus der Bibliothek (#337) und liegt es noch im Papierkorb,
      // kehrt es zurück – mit allem, was daran hing.
      if (e['aufnahme'] case final String kennung) {
        final a = await bibliothek.db.assetById(kennung);
        if (a != null) {
          if (a.isTrashed) {
            await bibliothek.db.fuehreAus(AusDemPapierkorb([kennung]));
          }
          await _uebertrageSterne(sterne, kennung);
          await _bringeAnsZiel(ziel, kennung);
          await _platz(id).delete(recursive: true);
          return {'id': id, 'ausgang': 'imported', 'aufnahme': kennung};
        }
      }
      final datei = File(p.join(_platz(id).path, e['name']! as String));
      final ergebnis = await importiere(datei, {
        'name': e['name'],
        'geaendert': e['geaendert'],
      });
      final ausgang = ergebnis['ausgang'];
      if (ausgang == 'imported' || ausgang == 'duplicateSkipped') {
        if (ausgang == 'imported') {
          final neu = ergebnis['aufnahme'] as String?;
          if (neu != null) {
            await Beilagenangaben.aus(
              e['beilage'],
            )?.wendeAn(bibliothek.db, neu, mitSternen: false);
          }
          await _uebertrageSterne(sterne, neu);
        }
        await _bringeAnsZiel(ziel, ergebnis['aufnahme'] as String?);
        await _platz(id).delete(recursive: true);
      }
      return {'id': id, ...ergebnis};
    } on Object catch (x) {
      return {'id': id, 'ausgang': 'failed', 'fehler': '$x'};
    } finally {
      _inArbeit.remove(id);
    }
  }

  /// Löscht [id] samt Datei. Endgültig: Die Kammer hat keinen Papierkorb –
  /// die Oberfläche fragt vorher. Kam das Foto aus der Bibliothek, liegt die
  /// Aufnahme danach weiter im Papierkorb, bis der sich leert.
  /// Mit [nurAbgelehnte] nur, wenn [id] jetzt noch abgelehnt ist: Hat ein
  /// anderes Gerät die Ablehnung inzwischen aufgehoben, bleibt das Foto.
  /// Die Fotokammer hat keinen Papierkorb (#358).
  ///
  /// In der Reihe der Urteile und als Arbeit am Eintrag (#382): Sonst hob
  /// ein Gerät die Ablehnung zwischen Prüfen und Löschen auf, bekam
  /// „geändert“ gemeldet, und das Foto war trotzdem weg; ein laufendes
  /// Freigeben verlor seinen Ordner mitten im Import.
  Future<bool> verwerfen(String id, {bool nurAbgelehnte = false}) {
    final fertig = _sichtReihe.then(
      (_) => _verwerfen(id, nurAbgelehnte: nurAbgelehnte),
    );
    _sichtReihe = fertig.then((_) {}, onError: (_) {});
    return fertig;
  }

  Future<bool> _verwerfen(String id, {required bool nurAbgelehnte}) async {
    if (!gueltig(id) || !_inArbeit.add(id)) return false;
    try {
      final platz = _platz(id);
      if (!await platz.exists()) return false;
      if (nurAbgelehnte && (await _sichtungVon(id))['abgelehnt'] != true) {
        return false;
      }
      await platz.delete(recursive: true);
      return true;
    } finally {
      _inArbeit.remove(id);
    }
  }

  /// Reste abgebrochener Einträge (ohne Angaben) wegräumen.
  Future<int> raeumeAuf({Duration alter = const Duration(days: 1)}) async {
    if (!await ordner.exists()) return 0;
    var n = 0;
    final grenze = DateTime.now().subtract(alter);
    await for (final e in ordner.list(followLinks: false)) {
      if (e is! Directory) continue;
      if (await File(p.join(e.path, 'angaben.json')).exists()) continue;
      if ((await e.stat()).modified.isAfter(grenze)) continue;
      await e.delete(recursive: true);
      n++;
    }
    return n;
  }
}

/// Die Fotokammer über HTTP: `GET /api/v1/kammer`, die Bilder je Eintrag,
/// `POST /api/v1/kammer/freigeben` und `…/verwerfen` mit `{ids}`.
class Fotokammerapi {
  Fotokammerapi(this.bibliotheken, this.vollbilder);
  final Bibliotheken bibliotheken;

  /// Dieselben wie für die Bibliothek: immer nur eine Wandlung auf einmal.
  final Vollbilder vollbilder;

  Future<Fotokammer> _kammer(Request r) async =>
      (await bibliotheken.fuer(kontoVon(r).id)).kammer;

  /// → `{eintraege: [...], anzahl, bytes}`.
  Future<Response> liste(Request r) async {
    final l = await (await _kammer(r)).liste();
    return _json({
      'eintraege': [
        for (final e in l)
          {...e}
            ..remove('sha256')
            ..remove('beilage'),
      ],
      'anzahl': l.length,
      'bytes': l.fold<int>(0, (n, e) => n + ((e['groesse'] as int?) ?? 0)),
    });
  }

  Future<Response> miniatur(Request r, String id) async =>
      _bild((await _kammer(r)), id, klein: true);

  Future<Response> vorschau(Request r, String id) async =>
      _bild((await _kammer(r)), id, klein: false);

  /// Das Foto in voller Auflösung (#342): In der Vorschau lässt sich die
  /// Schärfe eines 24-MP-Fotos nicht beurteilen, und genau darum geht es
  /// in der Kammer. `422`, wenn es sich nicht wandeln lässt.
  Future<Response> vollbild(Request r, String id) async {
    final k = await _kammer(r);
    final quelle = await k.original(id);
    if (quelle == null) return Response.notFound(null);
    if (istDirektAnzeigbar(quelle.path)) return dateiAntwort(r, quelle);
    final fertig = await vollbilder.bereit(
      k.vollbildOrdner(id),
      id,
      quelle,
      () => k.bibliothek.bildwerkzeuge.convertToJpegBytes(
        quelle,
        maxDimension: null,
      ),
    );
    if (fertig == null) {
      return _json({'fehler': 'nicht umwandelbar'}, status: 422);
    }
    return dateiAntwort(r, fertig);
  }

  Future<Response> _bild(Fotokammer k, String id, {required bool klein}) async {
    if (!Fotokammer.gueltig(id)) return Response.notFound(null);
    final f = klein ? k.miniatur(id) : k.vorschau(id);
    if (!await f.exists()) return Response.notFound(null);
    return Response.ok(
      f.openRead(),
      headers: {
        'content-type': 'image/jpeg',
        'content-length': '${await f.length()}',
        // Der Inhalt zu einer Kennung ändert sich nie.
        'cache-control': 'private, max-age=86400',
      },
    );
  }

  /// `{ids, ziel?, ohneAbgelehnte?}` → `{ergebnisse: [{id, ausgang,
  /// aufnahme?, fehler?}]}`. Der Import dauert je Foto einige Sekunden –
  /// Clients schicken wenige auf einmal. Mit `ohneAbgelehnte` bleibt, was
  /// beim Eintreffen abgelehnt ist (`ausgang: abgelehnt`, #396).
  Future<Response> freigeben(Request r) async {
    final Object? anfrage;
    try {
      anfrage = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'ids fehlt'}, status: 400);
    }
    final ids = _idsAus(anfrage);
    if (ids == null) return _json({'fehler': 'ids fehlt'}, status: 400);
    final ziel = Freigabeziel.aus(anfrage is Map ? anfrage['ziel'] : null);
    final schalter = (anfrage as Map)['ohneAbgelehnte'];
    if (schalter != null && schalter is! bool) {
      return _json({
        'fehler': 'ohneAbgelehnte muss true oder false sein',
      }, status: 400);
    }
    final k = await _kammer(r);
    final ergebnisse = <Map<String, Object?>>[];
    for (final id in ids) {
      ergebnisse.add(
        await k.freigeben(id, ziel: ziel, ohneAbgelehnte: schalter == true),
      );
    }
    return _json({'ergebnisse': ergebnisse});
  }

  /// `{ids}` mit Kennungen der Bibliothek → `{ergebnisse: [{aufnahme,
  /// ausgang, kammer?, fehler?}]}`; `ausgang` ist `kammer`, `unbekannt`
  /// (nicht in dieser Bibliothek oder schon im Papierkorb), `gesperrt`
  /// oder `failed` (#337).
  Future<Response> aufnehmen(Request r) async {
    final ids = await _ids(r);
    if (ids == null) return _json({'fehler': 'ids fehlt'}, status: 400);
    final k = await _kammer(r);
    final ergebnisse = <Map<String, Object?>>[];
    for (final id in ids) {
      ergebnisse.add(await k.ausDerBibliothek(id));
    }
    return _json({'ergebnisse': ergebnisse});
  }

  /// `{ids, sterne?, abgelehnt?}` → `{geaendert}`: das Urteil beim Sichten
  /// (#345).
  Future<Response> sichten(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    if (k is! Map || k['ids'] is! List) {
      return _json({'fehler': 'ids fehlt'}, status: 400);
    }
    final ids = (k['ids'] as List).whereType<String>().toList();
    final sterne = k['sterne'], abgelehnt = k['abgelehnt'];
    if (ids.length > 500 ||
        (sterne != null && (sterne is! int || sterne < 0 || sterne > 5)) ||
        (abgelehnt != null && abgelehnt is! bool)) {
      return _json({'fehler': 'ungültig'}, status: 400);
    }
    final kammer = await _kammer(r);
    var n = 0;
    for (final id in ids) {
      if (await kammer.sichte(
        id,
        sterne: sterne as int?,
        abgelehnt: abgelehnt as bool?,
      )) {
        n++;
      }
    }
    return _json({'geaendert': n});
  }

  /// `{ids, nurAbgelehnte?}` → `{verworfen}`. Mit `nurAbgelehnte` nur, was
  /// beim Eintreffen noch abgelehnt ist (#358).
  Future<Response> verwerfen(Request r) async {
    final Object? k;
    try {
      k = jsonDecode(await r.readAsString());
    } on FormatException {
      return _json({'fehler': 'kein JSON'}, status: 400);
    }
    final ids = _idsAus(k);
    if (ids == null) return _json({'fehler': 'ids fehlt'}, status: 400);
    // Ein falsch geschriebener Schalter („true“, 1) fiel sonst still auf
    // „alles Genannte verwerfen“ zurück – endgültig (#382).
    final schalter = (k as Map)['nurAbgelehnte'];
    if (schalter != null && schalter is! bool) {
      return _json({
        'fehler': 'nurAbgelehnte muss true oder false sein',
      }, status: 400);
    }
    final nurAbgelehnte = schalter == true;
    final kammer = await _kammer(r);
    var n = 0;
    for (final id in ids) {
      if (await kammer.verwerfen(id, nurAbgelehnte: nurAbgelehnte)) n++;
    }
    return _json({'verworfen': n});
  }

  static Future<List<String>?> _ids(Request r) async {
    try {
      return _idsAus(jsonDecode(await r.readAsString()));
    } on FormatException {
      return null;
    }
  }

  static List<String>? _idsAus(Object? k) {
    if (k is! Map || k['ids'] is! List) return null;
    final ids = (k['ids'] as List).whereType<String>().toList();
    return ids.length > 500 ? null : ids;
  }
}

Response _json(Object? daten, {int status = 200}) => Response(
  status,
  body: jsonEncode(daten),
  headers: {'content-type': 'application/json; charset=utf-8'},
);
