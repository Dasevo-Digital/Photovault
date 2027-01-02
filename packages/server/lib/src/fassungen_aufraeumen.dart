import 'dart:io';

import 'package:drift/drift.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:path/path.dart' as p;

import 'bibliothek.dart';
import 'jpeg_fassung.dart';
import 'ohne_ort_fassung.dart';
import 'teilbilder.dart';
import 'videofassung.dart';
import 'vollbild.dart';
import 'vollentwicklung.dart';

/// Hält [speicher] unter [grenze] Bytes: die ältesten zuerst, bis vier
/// Fünftel frei sind, damit nicht jede nächste Wandlung wieder aufräumt.
/// [behalten] (die gerade fertige Fassung) bleibt in jedem Fall.
///
/// Die Zeit wird beim Ausliefern nicht aufgefrischt – sie steckt im ETag,
/// und der Browser soll seine Kopie behalten dürfen.
///
/// [beilage]: die Endung kleiner Begleitdateien `<datei><beilage>`, etwa des
/// Stands einer Kartenkachel beim Anbieter (#379). Sie zählen nicht mit und
/// gehen mit ihrer Datei. Nach ihrer eigenen Zeit gingen sie sonst zuerst:
/// Geschrieben werden sie jetzt, die Zeit einer Kachel ist ihre Frist.
Future<void> begrenzeZwischenspeicher(
  Directory speicher,
  int grenze, {
  required File behalten,
  String? beilage,
}) async {
  final dateien = <(File, int, DateTime)>[];
  var summe = 0;
  await for (final e in speicher.list(followLinks: false)) {
    if (e is! File || e.path == behalten.path) continue;
    // Eine Wandlung, die gerade schreibt.
    if (e.path.endsWith('.teil')) continue;
    if (beilage != null && e.path.endsWith(beilage)) continue;
    try {
      final s = await e.stat();
      dateien.add((e, s.size, s.modified));
      summe += s.size;
    } on FileSystemException {
      // Zwischen Auflisten und Messen gelöscht.
    }
  }
  summe += await behalten.length();
  if (summe <= grenze) return;
  dateien.sort((a, b) => a.$3.compareTo(b.$3));
  final ziel = grenze * 4 ~/ 5;
  for (final (f, bytes, _) in dateien) {
    if (summe <= ziel) break;
    try {
      await f.delete();
      summe -= bytes;
    } on FileSystemException {
      // Gerade weg – dann eben beim nächsten Mal.
    }
    if (beilage == null) continue;
    try {
      await File('${f.path}$beilage').delete();
    } on FileSystemException {
      // Keine da.
    }
  }
}

/// Räumt die gewandelten Fassungen von [b] auf (#261): Vollbilder
/// (`vollbild/`), Videofassungen (`abspielbar/`) und die Bilder ohne Ort
/// für andere Konten (`ohneort/`, #537), dazu die JPEGs zum Herunterladen
/// (`jpeg/`, #594) und die Entwicklungen aus dem Original (`entwicklung/`,
/// #793). Gibt zurück, wie viele Dateien gingen.
///
/// **Warum.** Bis 3.52 blieb eine Fassung liegen, bis die Grenze sie
/// verdrängte – auch die einer Aufnahme, die es nicht mehr gibt oder die
/// inzwischen gesperrt ist. Erreichbar war sie nicht mehr, aber sie lag
/// auf der Platte und in jeder Sicherung des Containers, ohne Schlüssel.
///
/// Gehen darf, was zu keiner Aufnahme mehr gehört, was zu einer
/// gesperrten gehört, und was nicht mehr der Fassung entspricht, die der
/// Betrachter heute zeigt (etwa das Vollbild vor einer neuen Entwicklung,
/// die Fassung des ganzen Videos neben der gekürzten). Was im Papierkorb
/// liegt, bleibt: Es lässt sich zurückholen.
///
/// [beimOeffnen]: Läuft, bevor eine Anfrage die Bibliothek erreicht. Nur dann
/// gehen auch halbe Dateien (`.teil`) einer abgebrochenen Wandlung; im
/// laufenden Betrieb gehörten sie einer Wandlung, die gerade schreibt.
///
/// [zeichen]: die Kennungen der Wasserzeichen, die Links des Kontos noch
/// tragen (`Freigabedienst.zeichenVon`, #497). Die Bilder für Gäste mit
/// einem anderen Zeichen gehen, auch wenn es die Aufnahme noch gibt – etwa
/// die eines Links, der gelöscht wurde, während ein Bild für ihn gerechnet
/// wurde, oder der abgelaufen ist. `null`: unbekannt, dann bleiben sie.
Future<int> raeumeFassungenAuf(
  Bibliothek b, {
  bool beimOeffnen = false,
  Set<String>? zeichen,
}) async {
  final vollbild = Directory(p.join(b.ordner.path, 'vollbild'));
  final abspielbar = Directory(p.join(b.ordner.path, 'abspielbar'));
  // Die Bilder für Gäste geteilter Links: unverschlüsselt und bis zu 2560 px
  // gross. Sie gehen mit, sobald das Foto gelöscht oder gesperrt ist.
  final geteilt = Directory(p.join(b.ordner.path, 'geteilt'));
  // Ohne Ort (#537): Sie gehen auch, sobald sich ihre Quelle ändert oder
  // nicht mehr gezeigt wird – der Stand steckt im Namen.
  final ohneOrt = OhneOrtFassungen.ordnerIn(b.ordner);
  // JPEG (#594): Sie gehen auch, sobald sich die Quelle ändert – der Pfad
  // der Quelle steckt im Namen.
  final jpeg = JpegFassungen.ordnerIn(b.ordner);
  // Entwicklungen aus dem Original (#793): Sie gehen mit der Aufnahme, und
  // sobald sie nicht mehr entwickelt oder restauriert ist. Eine mit altem
  // Stand ersetzt die nächste Rechnung; bis dahin hält die Grenze sie klein.
  final entwicklung = Vollentwicklungen.ordnerIn(b.ordner);
  final dateien = [
    for (final d in [vollbild, abspielbar, geteilt, ohneOrt, jpeg, entwicklung])
      if (await d.exists())
        ...(await d.list(followLinks: false).toList()).whereType<File>().where(
          (f) => beimOeffnen || !f.path.endsWith('.teil'),
        ),
  ];
  if (dateien.isEmpty) return 0;

  // Die Kennungen aus den Namen: `<id>-<12 Zeichen>.jpg`, `<id>.s<Stand>.mp4`
  // und `<id>-gekuerzt.s<Stand>.mp4` (vor Stand 2 ohne `.s<Stand>`), beide
  // auch mit `-klein` vor dem Stand (#726).
  String? kennung(File f) {
    var name = p.basename(f.path);
    if (name.endsWith('.teil')) return null;
    if (p.dirname(f.path) == geteilt.path) {
      return teilbildAusName(name)?.id;
    }
    if (p.dirname(f.path) == ohneOrt.path) {
      return OhneOrtFassungen.ausName(name)?.id;
    }
    if (p.dirname(f.path) == jpeg.path) {
      return JpegFassungen.ausName(name)?.id;
    }
    if (p.dirname(f.path) == entwicklung.path) {
      return Vollentwicklungen.kennungAus(name);
    }
    if (p.dirname(f.path) == vollbild.path) {
      return RegExp(r'^(.+)-[0-9a-f]{12}\.jpg$').firstMatch(name)?.group(1);
    }
    if (!name.endsWith('.mp4')) return null;
    name = name
        .substring(0, name.length - 4)
        .replaceFirst(RegExp(r'\.s\d+$'), '');
    if (name.endsWith(Videofassungen.kleinZusatz)) {
      name = name.substring(0, name.length - Videofassungen.kleinZusatz.length);
    }
    return name.endsWith('-gekuerzt')
        ? name.substring(0, name.length - '-gekuerzt'.length)
        : name;
  }

  final ids = {for (final f in dateien) ?kennung(f)};
  final behalten = <String>{};
  // Je Aufnahme mit einer Fassung ohne Ort: Pfad- und Standteil jeder
  // Quelle, die heute so hinausgehen kann.
  final mitOhneOrt = {
    for (final f in dateien)
      if (p.dirname(f.path) == ohneOrt.path) ?kennung(f),
  };
  final ohneOrtAktuell = <String>{};
  // Je Aufnahme der Prüfteil der Quelle, aus der `jpeg` heute wandelt.
  final jpegQuelle = <String, String>{};
  // Die Aufnahmen, deren Entwicklung aus dem Original noch gilt.
  final entwickelt = <String>{};
  // Die Bilder für Gäste gehen nach der Aufnahme, nicht nach dem Namen:
  // Neben `<id>-a.jpg` und `<id>-m.jpg` liegen die Fassungen der Links mit
  // Wasserzeichen (`<id>-a-<kennung>.jpg`, #497). Welche Kennungen noch ein
  // Link trägt, weiss die Bibliothek nicht – das sagt [zeichen].
  final lebendig = <String>{};
  final liste = ids.toList();
  for (var i = 0; i < liste.length; i += 500) {
    final teil = liste.sublist(i, (i + 500).clamp(0, liste.length));
    final zeilen = await (b.db.select(
      b.db.assets,
    )..where((t) => t.id.isIn(teil) & t.isLocked.equals(false))).get();
    for (final a in zeilen) {
      lebendig.add(a.id);
      if (a.type == 'VIDEO') {
        final name = a.trimmedRelativePath != null ? '${a.id}-gekuerzt' : a.id;
        behalten.add(Videofassungen.ziel(abspielbar, name).path);
        behalten.add(Videofassungen.ziel(abspielbar, name, klein: true).path);
      } else {
        final quelle = b.pfade.absolute(vollbildQuelle(a)).path;
        behalten.add(Vollbilder.ziel(vollbild, a.id, quelle).path);
        jpegQuelle[a.id] = JpegFassungen.quellteil(
          b.pfade.absolute(JpegFassungen.quelle(a)).path,
        );
        if (a.developedRelativePath != null && a.restoredRelativePath == null) {
          entwickelt.add(a.id);
        }
      }
      if (!mitOhneOrt.contains(a.id)) continue;
      for (final relativ in OhneOrtFassungen.quellen(a)) {
        final quelle = b.pfade.absolute(relativ);
        final stand = await quelle.stat();
        if (stand.type == FileSystemEntityType.notFound) continue;
        final ziel = OhneOrtFassungen.ziel(ohneOrt, a.id, quelle.path, stand);
        ohneOrtAktuell
          ..add(ziel.path)
          ..add(OhneOrtFassungen.marke(ziel).path);
      }
    }
  }

  var weg = 0;
  for (final f in dateien) {
    if (behalten.contains(f.path) || ohneOrtAktuell.contains(f.path)) continue;
    if (p.dirname(f.path) == jpeg.path) {
      final teile = JpegFassungen.ausName(p.basename(f.path));
      if (teile != null && jpegQuelle[teile.id] == teile.quellteil) continue;
    }
    if (p.dirname(f.path) == entwicklung.path &&
        entwickelt.contains(kennung(f))) {
      continue;
    }
    if (p.dirname(f.path) == geteilt.path && lebendig.contains(kennung(f))) {
      final mit = teilbildAusName(p.basename(f.path))?.kennung;
      if (mit == null || zeichen == null || zeichen.contains(mit)) continue;
    }
    try {
      await f.delete();
      weg++;
    } on FileSystemException {
      // Schon weg.
    }
  }
  return weg;
}
