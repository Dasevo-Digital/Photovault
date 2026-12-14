import 'dart:io';

import 'package:kern/db/database.dart';
import 'package:path/path.dart' as p;

import 'vollbild.dart';

/// Die gewandelten JPEGs von `GET /aufnahmen/<id>/jpeg` (#594).
///
/// **Warum aufheben.** Bis 3.84 wurde jedes JPEG bei jedem Abruf neu
/// gerechnet – dcraw_emu, vips oder das Dekodieren in Dart, bei einem RAW
/// mit 50 bis 100 Megapixeln rund 1 GB Speicher je Wandlung. Seit #576
/// holt die Handy-App darüber ihre schärferen Kacheln, und jedes
/// Zurückrollen fragte neu. Jetzt liegt jede Fassung (Aufnahme, Kante,
/// Qualität) einmal im Ordner `jpeg/` der Bibliothek, zusammen höchstens
/// [grenze] Bytes, und höchstens zwei Wandlungen laufen zugleich
/// ([Vollbilder.gleichzeitig]).
///
/// **Ohne Aufnahmeangaben.** Abgelegt wird, was der Wandler liefert (ohne
/// EXIF); Aufnahmezeit und Kamera kommen erst beim Ausliefern dazu
/// (`mitAufnahmeangaben`). So gilt eine von Hand geänderte Aufnahmezeit
/// sofort, ohne dass das Bild neu gerechnet wird.
///
/// **Aktuell.** Der Pfad der Quelle steckt im Namen ([Vollbilder.ziel]),
/// ihr Stand in der Zeit der Datei: Nach einer neuen Entwicklung oder
/// Restaurierung ist es eine andere Fassung. Die alten räumt
/// `raeumeFassungenAuf` weg.
abstract final class JpegFassungen {
  /// Zusammen höchstens 1 GB – die meisten sind Kacheln mit 800 bis
  /// 1600 Punkten.
  static const grenze = 1024 * 1024 * 1024;

  static Vollbilder neu() => Vollbilder(grenze: grenze, gleichzeitig: 2);

  static Directory ordnerIn(Directory bibliothek) =>
      Directory(p.join(bibliothek.path, 'jpeg'));

  /// Was gewandelt wird: was man sieht – restauriert, sonst entwickelt,
  /// sonst das Original; nie die verkleinerte Vorschau.
  static String quelle(AssetData a) =>
      a.restoredRelativePath ?? a.developedRelativePath ?? a.relativePath;

  /// Die Kantenlängen, die abgelegt werden (#618). Sonst wäre jede
  /// beliebige Zahl eine eigene Wandlung und ein eigener Eintrag im
  /// Zwischenspeicher. Alle Apps fragen nur diese: die Handy-Kacheln 800,
  /// 1200 und 1600, die Downloads 1024, 2048 und 4096 (oder 0 für die
  /// volle Grösse).
  static const kantenstufen = [
    256,
    512,
    800,
    1024,
    1200,
    1600,
    2048,
    2560,
    3200,
    4096,
    6144,
    8192,
  ];

  /// [kante] auf die grösste Stufe aus [kantenstufen], die nicht darüber
  /// liegt – die Kante ist ein Höchstmass („lange Kante höchstens …“).
  /// 0 (volle Auflösung) und was unter der kleinsten Stufe liegt, bleiben,
  /// wie sie sind.
  static int kantenstufe(int kante) {
    if (kante < kantenstufen.first) return kante;
    return kantenstufen.lastWhere((k) => k <= kante);
  }

  /// Die Qualität auf das nächste Vielfache von 5 aufgerundet (#618).
  static int qualitaetsstufe(int qualitaet) =>
      ((qualitaet + 4) ~/ 5 * 5).clamp(5, 100);

  /// Der Teil des Namens vor dem Stand der Quelle (siehe [Vollbilder.ziel]).
  static String schluessel(String id, int kante, int qualitaet) =>
      '$id-k$kante-q$qualitaet';

  static final _name = RegExp(r'^(.+)-k\d+-q\d+-([0-9a-f]{12})\.jpg$');

  /// Kennung der Aufnahme und Prüfteil der Quelle aus einem Dateinamen;
  /// `null` für alles andere.
  static ({String id, String quellteil})? ausName(String name) {
    final m = _name.firstMatch(name);
    return m == null ? null : (id: m.group(1)!, quellteil: m.group(2)!);
  }

  /// Der Prüfteil, den eine Fassung aus [quelle] im Namen trägt.
  static String quellteil(String quelle) {
    final name = p.basename(Vollbilder.ziel(Directory('/'), 'x', quelle).path);
    return name.substring(2, 14);
  }
}
