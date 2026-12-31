import 'dart:io';

import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../sitzung.dart';
import 'als_jpeg.dart' show neuerTeilordner;

/// Wie Dateien an andere Apps gehen – das Teilen-Blatt des Systems, in
/// Tests eine Attrappe.
Future<void> Function(List<XFile> dateien, List<String> namen) teileDateien =
    _teileUeberDasSystem;

Future<void> _teileUeberDasSystem(List<XFile> dateien, List<String> namen) =>
    SharePlus.instance.share(
      ShareParams(files: dateien, fileNameOverrides: namen),
    );

/// Eine Aufnahme aus einer Privatzone, aus der sich der Ort nicht
/// entfernen lässt – ein Video (#542). Sie bleibt beim Teilen liegen, wie
/// am Rechner (dort `OrtNichtEntfernbar` im Export).
class OrtNichtEntfernbar implements Exception {
  const OrtNichtEntfernbar(this.dateiname);

  final String dateiname;

  @override
  String toString() => 'OrtNichtEntfernbar($dateiname)';
}

/// Was beim Teilen einer Aufnahme hinausgeht (#542): das Original – liegt
/// sie in einer Privatzone, eine Fassung ohne Ort vom Server.
///
/// **Warum.** Seit es Privatzonen gibt, geben Rechner und Server Fotos von
/// dort nur ohne Ort weiter: Export, Teilen, Freigabe-Link, geteiltes
/// Album, Partner. Das Telefon teilte das Original weiter samt GPS – wer
/// ein Foto aus dem Kinderzimmer verschickte, verschickte die Adresse mit.
///
/// **Wer entscheidet.** Ob eine Aufnahme in einer Zone liegt, sagt der Kern
/// (`inPrivatzone`) – dieselbe Rechnung wie am Rechner und auf dem Server,
/// mit den Zonen aus der Kopie. Eine Videohälfte eines Live Photos ohne
/// eigene Koordinate fragt dabei ihr Foto.
///
/// **Was hinausgeht.** Aus der Zone ein Foto über
/// `GET /api/v1/aufnahmen/<id>/ohneort`: ein JPEG Bit für Bit, nur ohne
/// GPS, XMP und IPTC; HEIC und RAW als JPEG mit Aufnahmezeit und Kamera.
/// Ein Video nicht ([OrtNichtEntfernbar]). Ohne Server geht aus der Zone
/// nichts – lieber nicht teilen als den Ort.
///
/// **Nicht für „Aufs Gerät“.** Die Fotomediathek des Telefons ist die
/// eigene Ablage, kein Weitergeben; dort bleibt das Original mit Ort, wie
/// es auch die Sicherung von dort holt.
class Weitergabe {
  Weitergabe(this.sitzung);

  final Sitzung sitzung;
  Privatzonen? _zonen;
  Directory? _ordner;

  AppDatabase get _db => sitzung.db;

  /// Die Zonen, einmal je Weitergabe gelesen.
  Future<Privatzonen> get _alleZonen async =>
      _zonen ??= await _db.privatzonen();

  /// Ob [a] in einer Privatzone liegt.
  Future<bool> inPrivatzone(AssetData a) async =>
      _db.inPrivatzone(a, zonen: await _alleZonen);

  /// Wie viele der Aufnahmen [ids] in einer Privatzone liegen.
  Future<int> zaehle(List<String> ids) async {
    if ((await _alleZonen).leer) return 0;
    var n = 0;
    for (final a in await _db.assetsByIds(ids)) {
      if (await inPrivatzone(a)) n++;
    }
    return n;
  }

  /// Datei und Name für die Zeile [z] (siehe [datei]). Ohne Privatzonen
  /// – bei den meisten – ohne Umweg das Original.
  Future<({File datei, String name, bool ohneOrt})> fuerZeile(
    Rasterzeile z,
  ) async {
    if ((await _alleZonen).leer) {
      return (
        datei: await sitzung.paths.bereit(z.relativePath),
        name: z.originalFileName,
        ohneOrt: false,
      );
    }
    final a = await _db.assetById(z.id);
    // Nicht mehr in der Kopie: Ob sie in einer Zone lag, weiss niemand.
    if (a == null) throw StateError('pv_aufnahme_fehlt');
    return datei(a);
  }

  /// Die Datei, die für [a] hinausgeht, und ihr Name. Wirft
  /// [OrtNichtEntfernbar] für ein Video in einer Privatzone.
  Future<({File datei, String name, bool ohneOrt})> datei(AssetData a) async {
    if (!await inPrivatzone(a)) {
      return (
        datei: await sitzung.paths.bereit(a.relativePath),
        name: a.originalFileName,
        ohneOrt: false,
      );
    }
    if (a.type != 'IMAGE') throw OrtNichtEntfernbar(a.originalFileName);
    final v = sitzung.abgleich?.verbindung;
    if (v == null) throw KeineVerbindung('ohne Server');
    final ordner = _ordner ??= await neuerTeilordner();
    // Je Aufnahme ein Ordner: Zwei Fotos können gleich heissen.
    final ziel = File(p.join(ordner.path, a.id, 'ohne_ort'));
    await v.ladeHerunter(
      'api/v1/aufnahmen/${Uri.encodeComponent(a.id)}/ohneort',
      ziel,
    );
    final name = nameOhneOrt(
      a.originalFileName,
      jpeg: await beginntWieJpeg(ziel),
    );
    // Unter dem Namen, unter dem sie ankommt – nur nie ausserhalb des
    // Ordners.
    final dateiname = p.basename(name);
    return (
      datei: await ziel.rename(
        p.join(
          ziel.parent.path,
          dateiname.isEmpty || dateiname.startsWith('.')
              ? 'aufnahme.jpg'
              : dateiname,
        ),
      ),
      name: name,
      ohneOrt: true,
    );
  }
}

/// Ob [f] mit dem Kopf eines JPEG beginnt – so erkennt das Teilen, ob
/// `ohneort` statt eines HEIC oder RAW ein JPEG schickte. Auch die Auswahl
/// für andere Apps (#761, lib/abgabe/holen.dart).
Future<bool> beginntWieJpeg(File f) async {
  final kopf = await f
      .openRead(0, 2)
      .fold(<int>[], (alle, teil) => alle..addAll(teil));
  return kopf.length == 2 && kopf[0] == 0xFF && kopf[1] == 0xD8;
}

/// Der Name der Fassung ohne Ort: der des Originals – kam statt eines HEIC
/// oder RAW ein JPEG ([jpeg]), mit `.jpg`.
String nameOhneOrt(String original, {required bool jpeg}) {
  const jpegEndungen = {'.jpg', '.jpeg', '.jpe'};
  if (!jpeg || jpegEndungen.contains(p.extension(original).toLowerCase())) {
    return original;
  }
  return '${p.basenameWithoutExtension(original)}.jpg';
}
