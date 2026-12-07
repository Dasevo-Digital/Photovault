import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:kern/db/database.dart' show AssetData;
import 'package:kern/services/asset_display_path.dart';
import 'package:path/path.dart' as p;

import 'fassungen_aufraeumen.dart';
import 'konten/passwort.dart' show Rechenampel;
import 'ohne_ort.dart';

/// JPEGs ohne Ort für andere Konten (#463), einmal erzeugt und auf der
/// Platte aufgehoben (#537).
///
/// **Warum.** Bis 3.80 las jeder Abruf eines geteilten Albums oder eines
/// Partners ohne Ortsfreigabe die ganze Datei in den Speicher und strich
/// den Ort im Haupt-Isolate heraus – für ein Original aus der Kamera 10 bis
/// 20 MB, bei jedem Blättern von vorn, und ohne `Range`: Ein Bild, das der
/// Browser nur teilweise holen wollte, bekam er immer ganz.
///
/// **Einmal, in einem eigenen Isolate.** [jpegOhneOrt] läuft neben dem
/// Server, nicht in ihm; das Ergebnis liegt unter `ohneort/` der
/// Bibliothek und geht wie `vollbild/` über `dateiAntwort` hinaus: mit
/// ETag, 304 und Teilabruf. Höchstens `gleichzeitig` auf einmal – eine
/// Zeitleiste fragt Dutzende Miniaturen in der Sekunde.
///
/// **Was schon ohne Ort ist, wird nicht kopiert.** Miniaturen und
/// Vorschauen tragen seit 3.67.5 keine Angaben mehr. Dann liegt statt der
/// Kopie nur eine leere Marke `….gleich` da, und die Quelle selbst geht
/// hinaus – Byte für Byte dasselbe, was [jpegOhneOrt] ergäbe.
///
/// **Schlüssel: Datei und Stand.** Der Name trägt die Kennung, den Pfad der
/// Quelle und ihren Stand (Zeit und Grösse):
/// `<id>-<12 Zeichen Pfad>-<8 Zeichen Stand>.jpg` (oder `.gleich`). Ändert
/// sich die Quelle, passt der Name nicht mehr, und es entsteht eine neue
/// Fassung. Die alten räumt [raeumeFassungenAuf] auf (Aufnahme gelöscht
/// oder gesperrt, Quelle geändert oder nicht mehr in Gebrauch), sonst die
/// [grenze].
class OhneOrtFassungen {
  OhneOrtFassungen({this.grenze = 2 * 1024 * 1024 * 1024, int gleichzeitig = 4})
    : _ampel = Rechenampel(gleichzeitig);

  /// Höchstens so viele Bytes je Bibliothek; die ältesten gehen zuerst.
  final int grenze;

  final Rechenampel _ampel;
  final _laufend = <String, Future<File?>>{};

  /// Was kein lesbares JPEG war, mit dem Stand im Namen: Es wird erst
  /// wieder versucht, wenn sich die Quelle ändert.
  final _gescheitert = <String>{};

  /// Bytes je Ordner seit dem letzten [begrenzeZwischenspeicher]: Der geht
  /// jede Datei im Ordner durch – bei Tausenden Miniaturen zu viel für
  /// jede neue Fassung.
  final _seitBegrenzung = <String, int>{};

  /// Der Ordner der Fassungen in der Bibliothek [ordner].
  static Directory ordnerIn(Directory ordner) =>
      Directory(p.join(ordner.path, 'ohneort'));

  /// Der Teil des Namens, der für den Pfad der Quelle steht.
  static String pfadTeil(String quelle) =>
      sha1.convert(utf8.encode(quelle)).toString().substring(0, 12);

  /// Der Teil des Namens, der für den Stand der Quelle steht.
  static String standTeil(FileStat stand) => sha1
      .convert(
        utf8.encode('${stand.modified.millisecondsSinceEpoch}|${stand.size}'),
      )
      .toString()
      .substring(0, 8);

  /// Wo die Fassung von [id] aus [quelle] mit [stand] liegt (oder liegen
  /// wird).
  static File ziel(
    Directory speicher,
    String id,
    String quelle,
    FileStat stand,
  ) => File(
    p.join(speicher.path, '$id-${pfadTeil(quelle)}-${standTeil(stand)}.jpg'),
  );

  /// Die Marke neben [ziel]: Die Quelle ist schon ohne Ort.
  static File marke(File ziel) => File(
    '${ziel.path.substring(0, ziel.path.length - '.jpg'.length)}.gleich',
  );

  /// Kennung, Pfad- und Standteil aus dem Namen einer Fassung oder Marke.
  static ({String id, String pfad, String stand})? ausName(String name) {
    final m = RegExp(
      r'^(.+)-([0-9a-f]{12})-([0-9a-f]{8})\.(?:jpg|gleich)$',
    ).firstMatch(name);
    return m == null ? null : (id: m[1]!, pfad: m[2]!, stand: m[3]!);
  }

  /// Die Dateien, die für [a] ohne Ort ausgeliefert werden können – relativ
  /// zur Bibliothek: Miniatur, Vorschau, Ansicht, Original und die Quelle
  /// der vollen Auflösung (siehe `dateiAus` in api.dart).
  static Set<String> quellen(AssetData a) => {
    ?a.thumbnailRelativePath,
    ?a.previewRelativePath,
    a.relativePath,
    displayRelativePath(a),
    vollbildQuelle(a),
  };

  /// Was für [quelle] (ein JPEG) ohne Ort hinausgeht: die fertige Fassung –
  /// erzeugt, wenn sie fehlt – oder [quelle] selbst, wenn sie schon keinen
  /// Ort trägt. `null`, wenn [quelle] kein lesbares JPEG ist; dann wandelt
  /// der Aufrufer sie wie jedes andere Format.
  Future<File?> bereit(Directory speicher, String id, File quelle) async {
    final stand = await quelle.stat();
    if (stand.type == FileSystemEntityType.notFound) return null;
    final datei = ziel(speicher, id, quelle.path, stand);
    if (await datei.exists()) return datei;
    if (await marke(datei).exists()) return quelle;
    if (_gescheitert.contains(datei.path)) return null;
    return _laufend.putIfAbsent(datei.path, () async {
      try {
        return await _ampel.mit(() => _erzeuge(speicher, datei, quelle));
      } finally {
        _laufend.remove(datei.path);
      }
    });
  }

  Future<File?> _erzeuge(Directory speicher, File datei, File quelle) async {
    // Wer hinter anderen gewartet hat, findet sie vielleicht fertig.
    if (await datei.exists()) return datei;
    if (await marke(datei).exists()) return quelle;
    await speicher.create(recursive: true);
    final ziel = datei.path, von = quelle.path;
    final int ergebnis;
    try {
      ergebnis = await Isolate.run(() => _schreibeOhneOrt(von, ziel));
    } on Object {
      // Nicht lesbar oder kein Platz: wie ein Format, das sich nicht so
      // behandeln lässt – der Aufrufer wandelt.
      return null;
    }
    switch (ergebnis) {
      case _keinJpeg:
        _gescheitert.add(ziel);
        return null;
      case _schonOhneOrt:
        return quelle;
    }
    final bytes = (_seitBegrenzung[speicher.path] ?? 0) + await datei.length();
    if (bytes >= grenze ~/ 50 || !_seitBegrenzung.containsKey(speicher.path)) {
      _seitBegrenzung[speicher.path] = 0;
      await begrenzeZwischenspeicher(speicher, grenze, behalten: datei);
    } else {
      _seitBegrenzung[speicher.path] = bytes;
    }
    return datei;
  }
}

const _geschrieben = 0, _keinJpeg = 1, _schonOhneOrt = 2;

/// Im eigenen Isolate: liest [quelle], streicht den Ort und legt das
/// Ergebnis unter [ziel] ab – oder, wenn sich nichts ändert, nur die Marke
/// daneben (siehe [OhneOrtFassungen.marke]).
int _schreibeOhneOrt(String quelle, String ziel) {
  final ein = File(quelle).readAsBytesSync();
  final List<int> aus;
  try {
    aus = jpegOhneOrt(ein);
  } on FormatException {
    return _keinJpeg;
  }
  if (_gleich(ein, aus)) {
    OhneOrtFassungen.marke(File(ziel)).writeAsBytesSync(const []);
    return _schonOhneOrt;
  }
  final teil = File('$ziel.teil');
  teil.writeAsBytesSync(aus, flush: true);
  teil.renameSync(ziel);
  return _geschrieben;
}

bool _gleich(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
