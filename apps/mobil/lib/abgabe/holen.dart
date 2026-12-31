import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../seiten/weitergabe.dart' show beginntWieJpeg, nameOhneOrt;
import 'anfrage.dart';
import 'archiv.dart';

/// Die lange Kante der Fotos ohne Ort: so gross wie die Aufnahme eines
/// Telefons, und ein RAW mit 50 Megapixeln wird kein JPEG von 20 MB, das
/// ein Formular ablehnt. Eine Stufe des Servers (`JpegFassungen`).
const abgabeKante = 4096;

/// Wie weit das Holen ist: die wievielte von wie vielen, ob der Server
/// gerade ein Video umwandelt, und die Bytes der laufenden Datei.
typedef Ladestand = ({
  int nr,
  int von,
  bool wandelt,
  int erhalten,
  int? gesamt,
});

/// Was beim Holen herauskam.
typedef Abgabeergebnis = ({
  List<Abgabedatei> dateien,

  /// Videos aus einer Privatzone, die im Original nicht hinausgehen.
  int ausgelassen,

  /// Was nicht kam – mit dem ersten Grund.
  int gescheitert,
  Object? fehler,
  bool abgebrochen,
});

/// Der Ordner im Zwischenspeicher der App (`getCacheDir()`), unter dem die
/// Auswahl ihre Dateien ablegt – nur dort gibt `Abgabedatei` (Abgabe.kt) eine
/// Adresse heraus (res/xml/abgabe_pfade.xml).
const abgabeOrdnername = 'abgabe';

/// Statt [abgabeOrdnername] im Zwischenspeicher – für Tests.
@visibleForTesting
Directory? abgabeWurzelFuerTests;

Future<Directory> _wurzel() async =>
    abgabeWurzelFuerTests ??
    Directory(p.join((await getTemporaryDirectory()).path, abgabeOrdnername));

/// Ein neuer Ordner für eine Auswahl.
Future<Directory> neuerAbgabeordner() async {
  final w = await _wurzel();
  await w.create(recursive: true);
  return w.createTemp('a');
}

/// Räumt die Dateien früherer Auswahlen weg – älter als [aelterAls], ohne
/// die Angabe alle – und gibt zurück, wie viele Bytes darin lagen.
///
/// **Nicht gleich nach dem Übergeben:** Die App, die gefragt hat, liest
/// die Datei womöglich erst später – ein Formular im Browser etwa erst
/// beim Absenden. Darum räumt die Auswahl beim nächsten Mal weg, was älter
/// als einen Tag ist; die App beim Abmelden (die Dateien gehören zum
/// Konto) und mit „Zwischenspeicher leeren“ alles.
Future<int> raeumeAbgabenAuf({Duration? aelterAls, DateTime? jetzt}) async {
  final Directory w;
  try {
    w = await _wurzel();
  } on Object {
    // Ohne path_provider (Tests der Sitzung): nichts zu räumen.
    return 0;
  }
  if (!await w.exists()) return 0;
  final grenze = aelterAls == null
      ? null
      : (jetzt ?? DateTime.now()).subtract(aelterAls);
  var frei = 0;
  try {
    await for (final e in w.list(followLinks: false)) {
      if (e is! Directory) continue;
      if (grenze != null && (await e.stat()).modified.isAfter(grenze)) {
        continue;
      }
      try {
        await for (final d in e.list(recursive: true, followLinks: false)) {
          if (d is File) frei += await d.length();
        }
      } on FileSystemException {
        // Gezählt wird, was sich zählen liess.
      }
      try {
        await e.delete(recursive: true);
      } on FileSystemException {
        // Beim nächsten Mal.
      }
    }
  } on FileSystemException {
    // Beim nächsten Mal.
  }
  return frei;
}

/// Die Art einer Datei nach ihrer Endung – `null`, wenn sie unbekannt ist:
/// Dann schliesst Android selbst darauf.
String? abgabeart(String name) => switch (p.extension(name).toLowerCase()) {
  '.jpg' || '.jpeg' || '.jpe' => 'image/jpeg',
  '.png' => 'image/png',
  '.gif' => 'image/gif',
  '.webp' => 'image/webp',
  '.heic' => 'image/heic',
  '.heif' => 'image/heif',
  '.avif' => 'image/avif',
  '.bmp' => 'image/bmp',
  '.tif' || '.tiff' => 'image/tiff',
  '.dng' => 'image/x-adobe-dng',
  '.mp4' => 'video/mp4',
  '.m4v' => 'video/x-m4v',
  '.mov' => 'video/quicktime',
  '.3gp' => 'video/3gpp',
  '.webm' => 'video/webm',
  '.mkv' => 'video/x-matroska',
  '.avi' => 'video/x-msvideo',
  _ => null,
};

/// Ein Dateiname, der im Ordner bleibt.
String _sicher(String name, String ersatz) {
  final n = p.basename(name.trim());
  return n.isEmpty || n.startsWith('.') ? ersatz : n;
}

/// Holt die gewählten Aufnahmen vom Server (#761) und legt sie unter
/// [ordner] ab, jede in einem eigenen Ordner – zwei können gleich heissen,
/// und der Name ist der, den die aufrufende App sieht.
///
/// - **Ohne Ort** (die Vorgabe): Fotos als JPEG mit der Bearbeitung
///   (`jpeg`, Datum und Kamera kommen mit, der Ort nicht), Videos als MP4
///   ohne Metadaten (`abspielbar`). Entsteht diese Fassung erst, wartet es
///   – mit [Ladestand.wandelt] – höchstens [hoechstensWarten].
/// - **Original**: wie aufgenommen; aus einer Privatzone ein Foto ohne Ort
///   (`ohneort`), ein Video gar nicht ([abgabefassung]).
///
/// Was nicht kommt, fehlt nur selbst. [abgebrochen] wird vor jeder Datei
/// und beim Warten gefragt; die laufende Übertragung bricht der Aufrufer
/// ab, indem er die [verbindung] schliesst.
class Abgabeholer {
  Abgabeholer(
    this.verbindung, {
    required this.ordner,
    this.takt = const Duration(seconds: 1),
    this.hoechstensWarten = const Duration(minutes: 15),
  });

  final Serververbindung verbindung;
  final Directory ordner;

  /// Wie oft beim Umwandeln eines Videos nachgefragt wird.
  final Duration takt;
  final Duration hoechstensWarten;

  Future<Abgabeergebnis> hole(
    List<Abgabezeile> zeilen, {
    required bool original,
    required Privatzonen? zonen,
    void Function(Ladestand stand)? stand,
    bool Function()? abgebrochen,
  }) async {
    final dateien = <Abgabedatei>[];
    var ausgelassen = 0;
    var gescheitert = 0;
    Object? fehler;
    for (final (i, z) in zeilen.indexed) {
      if (abgebrochen?.call() ?? false) {
        return (
          dateien: dateien,
          ausgelassen: ausgelassen,
          gescheitert: gescheitert,
          fehler: fehler,
          abgebrochen: true,
        );
      }
      void melde({bool wandelt = false, int erhalten = 0, int? gesamt}) =>
          stand?.call((
            nr: i + 1,
            von: zeilen.length,
            wandelt: wandelt,
            erhalten: erhalten,
            gesamt: gesamt,
          ));
      melde();
      final fassung = abgabefassung(z, original: original, zonen: zonen);
      if (fassung == Abgabefassung.auslassen) {
        ausgelassen++;
        continue;
      }
      try {
        final d = await _hole(
          z,
          fassung,
          p.join(ordner.path, '$i'),
          melde,
          abgebrochen,
        );
        if (d != null) dateien.add(d);
      } on Object catch (f) {
        if (abgebrochen?.call() ?? false) {
          return (
            dateien: dateien,
            ausgelassen: ausgelassen,
            gescheitert: gescheitert,
            fehler: fehler,
            abgebrochen: true,
          );
        }
        debugPrint('Auswahl für eine andere App: ${z.id}: $f');
        gescheitert++;
        fehler ??= f;
      }
    }
    return (
      dateien: dateien,
      ausgelassen: ausgelassen,
      gescheitert: gescheitert,
      fehler: fehler,
      abgebrochen: false,
    );
  }

  Future<Abgabedatei?> _hole(
    Abgabezeile z,
    Abgabefassung fassung,
    String ziel,
    void Function({bool wandelt, int erhalten, int? gesamt}) melde,
    bool Function()? abgebrochen,
  ) async {
    final id = Uri.encodeComponent(z.id);
    final basis = p.basenameWithoutExtension(z.name.trim());
    final (String pfad, String name) = switch (fassung) {
      Abgabefassung.jpeg => (
        'api/v1/aufnahmen/$id/jpeg?kante=$abgabeKante',
        '${basis.isEmpty ? 'aufnahme' : basis}.jpg',
      ),
      Abgabefassung.mp4 => (
        'api/v1/aufnahmen/$id/abspielbar',
        '${basis.isEmpty ? 'video' : basis}.mp4',
      ),
      Abgabefassung.original => ('api/v1/aufnahmen/$id/original', z.name),
      Abgabefassung.originalOhneOrt => ('api/v1/aufnahmen/$id/ohneort', z.name),
      Abgabefassung.auslassen => throw StateError('auslassen'),
    };
    if (fassung == Abgabefassung.mp4 &&
        !await _warteAufVideo(pfad, melde, abgebrochen)) {
      return null;
    }
    final datei = File(p.join(ziel, 'teil'));
    await verbindung.ladeHerunter(
      pfad,
      datei,
      fortschritt: (erhalten, gesamt) =>
          melde(erhalten: erhalten, gesamt: gesamt),
    );
    // Aus einer Zone kommt statt eines HEIC oder RAW ein JPEG: dann mit
    // dessen Endung.
    final endname = fassung == Abgabefassung.originalOhneOrt
        ? nameOhneOrt(name, jpeg: await beginntWieJpeg(datei))
        : name;
    final fertig = await datei.rename(
      p.join(ziel, _sicher(endname, z.video ? 'video.mp4' : 'aufnahme.jpg')),
    );
    return (
      pfad: fertig.path,
      name: p.basename(fertig.path),
      art: abgabeart(fertig.path),
    );
  }

  /// Wartet, bis die Fassung von `abspielbar` bereitliegt (`pruefen=1`:
  /// 200 bereit, 202 entsteht gerade). `false`, wenn abgebrochen; wirft,
  /// wenn sie sich nicht erzeugen lässt oder die Zeit um ist.
  Future<bool> _warteAufVideo(
    String pfad,
    void Function({bool wandelt, int erhalten, int? gesamt}) melde,
    bool Function()? abgebrochen,
  ) async {
    final bis = DateTime.now().add(hoechstensWarten);
    var gemeldet = false;
    while (true) {
      if (abgebrochen?.call() ?? false) return false;
      final r = await verbindung.anfrage(
        'GET',
        '$pfad?pruefen=1',
        zeitlimit: const Duration(seconds: 30),
      );
      if (r.statusCode == 200) return true;
      if (r.statusCode != 202) {
        throw Serverfehler.aus(r.statusCode, r.body, r.headers);
      }
      if (DateTime.now().isAfter(bis)) {
        throw TimeoutException('Video nicht umgewandelt', hoechstensWarten);
      }
      if (!gemeldet) melde(wandelt: true);
      gemeldet = true;
      await Future<void>.delayed(takt);
    }
  }
}
