/// XMP lesen ohne Dateizugriff – für die Rechner-App und für den Server,
/// der damit die Beilagen einliest, die der Browser beim Hochladen
/// mitbringt (#524). Das Suchen nach Beilagen neben einer Datei bleibt in
/// der App (`lib/services/xmp_reader.dart`).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import '../db/database.dart' show AufnahmeDatierung;
import 'beilagenangaben.dart';
import 'xmp_regionen.dart';

/// Aus einem XMP-Paket ausgelesene Felder – Gegenstück zu
/// [buildXmpPacket] in xmp_writer.dart. Alle Felder optional, da ein
/// Paket (insbesondere eines, das nicht von dieser App selbst stammt,
/// z.B. aus Lightroom) nicht jedes Feld enthalten muss.
///
/// Gesichts-Regionen sind seit dem Schreiben von MWG-RS dabei. Vorher stand
/// hier, es gebe „nichts Verlässliches zum Zurücklesen" – was stimmte,
/// solange die Gegenseite nichts schrieb, und genau deshalb nie von selbst
/// aufhörte zu stimmen.
class XmpFields {
  /// 0 bis 5. Andere Werte werden nicht übernommen.
  final int? rating;
  final AufnahmeDatierung? datierung;

  /// In darktable oder Lightroom abgelehnt (`xmp:Rating` = -1).
  final bool abgelehnt;
  final String? colorLabel;
  final String? description;
  final List<String>? tags;
  final double? latitude;
  final double? longitude;

  /// Benannte Gesichter aus dem `mwg-rs:Regions`-Block. Leer, wenn das Paket
  /// keine enthält.
  final List<Gesichtsregion> gesichter;

  /// `dc:creator` (mehrere durch Komma verbunden) und `dc:rights` (#542).
  final String? urheber;
  final String? rechte;

  const XmpFields({
    this.rating,
    this.datierung,
    this.abgelehnt = false,
    this.colorLabel,
    this.description,
    this.tags,
    this.latitude,
    this.longitude,
    this.gesichter = const [],
    this.urheber,
    this.rechte,
  });

  bool get isEmpty =>
      rating == null &&
      datierung == null &&
      !abgelehnt &&
      colorLabel == null &&
      description == null &&
      tags == null &&
      latitude == null &&
      longitude == null &&
      gesichter.isEmpty &&
      urheber == null &&
      rechte == null;

  /// Was davon beim Import mitkommt. 0 Sterne heisst „nicht bewertet“.
  Beilagenangaben get alsBeilage => Beilagenangaben(
    datierung: datierung,
    sterne: rating != null && rating! > 0 ? rating : null,
    abgelehnt: abgelehnt,
    farbe: colorLabel,
    beschreibung: description,
    schlagwoerter: tags ?? const [],
    breite: latitude,
    laenge: longitude,
    urheber: urheber,
    rechte: rechte,
  );
}

/// Reine Parsing-Funktion ohne Dateizugriff (Muster: [buildXmpPacket]) –
/// gut isoliert testbar. Sammelt Attribute/Elemente über ALLE
/// `rdf:Description`-Blöcke hinweg (nicht nur den ersten): reale, z.B. aus
/// Lightroom stammende XMP-Dateien verteilen Namensräume häufig auf
/// mehrere Description-Blöcke statt (wie xmp_writer.dart) alles in einen
/// einzigen zu schreiben.
XmpFields? parseXmpContent(String xmlContent) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(xmlContent);
  } catch (_) {
    return null;
  }

  final descriptions = doc.findAllElements('rdf:Description').toList();
  if (descriptions.isEmpty) return null;

  String? findAttribute(String name) {
    for (final d in descriptions) {
      final value = d.getAttribute(name);
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  XmlElement? findChild(String name) {
    for (final d in descriptions) {
      final match = d.findElements(name).firstOrNull;
      if (match != null) return match;
    }
    return null;
  }

  final ratingRaw = findAttribute('xmp:Rating');
  final bewertung = ratingRaw != null ? int.tryParse(ratingRaw) : null;
  // -1 heisst „abgelehnt“ und ist keine Bewertung (#344).
  final rating = bewertung != null && bewertung >= 0 && bewertung <= 5
      ? bewertung
      : null;

  final labelRaw = findAttribute('xmp:Label');
  // darktable schreibt seine Farbmarken in ein eigenes Feld (#357) und lässt
  // ein älteres xmp:Label dabei stehen. Darum zählt seines zuerst.
  final colorLabel =
      _darktableFarbe(doc) ??
      (labelRaw != null ? _internalColorLabel(labelRaw) : null);

  final latRaw = findAttribute('exif:GPSLatitude');
  final lngRaw = findAttribute('exif:GPSLongitude');
  final latitude = latRaw != null
      ? _parseXmpGps(latRaw, isLatitude: true)
      : null;
  final longitude = lngRaw != null
      ? _parseXmpGps(lngRaw, isLatitude: false)
      : null;

  String? description;
  final descriptionElement = findChild('dc:description');
  if (descriptionElement != null) {
    final li = descriptionElement.findAllElements('rdf:li').firstOrNull;
    final text = li?.innerText.trim();
    if (text != null && text.isNotEmpty) description = text;
  }

  List<String>? tags;
  final subjectElement = findChild('dc:subject');
  if (subjectElement != null) {
    final items = subjectElement
        .findAllElements('rdf:li')
        .map((e) => e.innerText.trim())
        .where((t) => t.isNotEmpty && !_darktableEigene(doc).contains(t))
        .toList();
    if (items.isNotEmpty) tags = items;
  }

  // Urheber und Rechte (#542): `dc:creator` als Liste (rdf:Seq), `dc:rights`
  // als Sprachalternative – die Fassung „x-default“, sonst die erste.
  String? urheber;
  final creator = findChild('dc:creator');
  if (creator != null) {
    final namen = [
      for (final li in creator.findAllElements('rdf:li'))
        if (li.innerText.trim() case final n when n.isNotEmpty) n,
    ];
    if (namen.isNotEmpty) urheber = namen.join(', ');
  }
  String? rechte;
  final rights = findChild('dc:rights');
  if (rights != null) {
    final fassungen = rights.findAllElements('rdf:li').toList();
    final li =
        fassungen
            .where((l) => l.getAttribute('xml:lang') == 'x-default')
            .firstOrNull ??
        fassungen.firstOrNull;
    final text = li?.innerText.trim();
    if (text != null && text.isNotEmpty) rechte = text;
  }

  AufnahmeDatierung? datierung;
  try {
    final d = findAttribute('pv:Dating');
    if (d != null) {
      datierung = AufnahmeDatierung.aus(
        (jsonDecode(d) as Map).cast<String, Object?>(),
      );
    }
  } on Object {
    /* Eine defekte Datierung verwirft keine anderen Angaben. */
  }
  final fields = XmpFields(
    datierung: datierung,
    rating: rating,
    abgelehnt: bewertung == -1,
    colorLabel: colorLabel,
    description: description,
    tags: tags,
    latitude: latitude,
    longitude: longitude,
    gesichter: _regionen(doc),
    urheber: urheber,
    rechte: rechte,
  );
  return fields.isEmpty ? null : fields;
}

/// Die erste Farbmarke aus `darktable:colorlabels`. darktable erlaubt mehrere
/// je Foto, hier gibt es eine. Die Zahlen sind seine Reihenfolge.
String? _darktableFarbe(XmlDocument doc) {
  const farben = ['red', 'yellow', 'green', 'blue', 'purple'];
  for (final e in doc.findAllElements('darktable:colorlabels')) {
    for (final li in e.findAllElements('rdf:li')) {
      final i = int.tryParse(li.innerText.trim());
      if (i != null && i >= 0 && i < farben.length) return farben[i];
    }
  }
  return null;
}

/// Was darktable sich selbst anheftet (`darktable|format|cr3`,
/// `darktable|exported`) und flach auch in `dc:subject` wiederholt. Das sind
/// keine Schlagwörter des Menschen, der sortiert hat (#346).
Set<String> _darktableEigene(XmlDocument doc) {
  final eigene = <String>{};
  for (final e in doc.findAllElements('lr:hierarchicalSubject')) {
    for (final li in e.findAllElements('rdf:li')) {
      final teile = li.innerText.trim().split('|');
      if (teile.first == 'darktable') eigene.addAll(teile);
    }
  }
  return eigene;
}

/// Die benannten Gesichter aus dem `mwg-rs:Regions`-Block.
///
/// Gesucht wird über den ganzen Baum und nicht unterhalb eines bestimmten
/// `rdf:Description`: Wo der Block hängt, unterscheidet sich je nach
/// schreibendem Programm, und `rdf:parseType="Resource"` erlaubt beide
/// Schreibweisen.
///
/// Übersprungen wird jede Region ohne Namen (die sagt nichts, was die eigene
/// Erkennung nicht selbst fände) und jede, die nicht `Face` ist – MWG kennt
/// im selben Block auch Haustiere und Sachbezeichnungen.
List<Gesichtsregion> _regionen(XmlDocument doc) {
  final gefunden = <Gesichtsregion>[];
  for (final li in doc.findAllElements('rdf:li')) {
    final flaeche = li.findElements('mwg-rs:Area').firstOrNull;
    if (flaeche == null) continue;

    final art = li.findElements('mwg-rs:Type').firstOrNull?.innerText.trim();
    if (art != null && art.isNotEmpty && art.toLowerCase() != 'face') continue;

    final name = li.findElements('mwg-rs:Name').firstOrNull?.innerText.trim();
    if (name == null || name.isEmpty) continue;

    final x = double.tryParse(flaeche.getAttribute('stArea:x') ?? '');
    final y = double.tryParse(flaeche.getAttribute('stArea:y') ?? '');
    final w = double.tryParse(flaeche.getAttribute('stArea:w') ?? '');
    final h = double.tryParse(flaeche.getAttribute('stArea:h') ?? '');
    if (x == null || y == null || w == null || h == null) continue;
    if (w <= 0 || h <= 0) continue;

    gefunden.add(
      Gesichtsregion.ausMitte(
        name: name,
        mitteX: x,
        mitteY: y,
        breite: w,
        hoehe: h,
      ),
    );
  }
  return gefunden;
}

/// Sucht das Paket in bereits gelesenen Bytes. Reine Funktion.
///
/// Latin-1 und nicht UTF-8 zum Suchen: Ringsum stehen beliebige Bildbytes,
/// die als UTF-8 ungültig sind und das Dekodieren zum Werfen brächten. Für
/// die reine Suche nach ASCII-Marken genügt eine Zuordnung Byte für Byte;
/// der gefundene Ausschnitt wird danach als UTF-8 gelesen, denn XMP ist
/// laut Norm UTF-8.
String? xmpAusBytes(Uint8List bytes) {
  const anfangsmarken = ['<x:xmpmeta', '<?xpacket begin'];
  final text = latin1.decode(bytes, allowInvalid: true);
  for (final marke in anfangsmarken) {
    final start = text.indexOf(marke);
    if (start < 0) continue;
    final ende = text.indexOf('</x:xmpmeta>', start);
    if (ende < 0) continue;
    final schnitt = bytes.sublist(start, ende + '</x:xmpmeta>'.length);
    try {
      return utf8.decode(schnitt);
    } on FormatException {
      return latin1.decode(schnitt);
    }
  }
  return null;
}

/// Umkehrung von `_xmpLabelName` in xmp_writer.dart. `null` bei einem
/// unbekannten Label-Namen (z.B. eine in Lightroom frei vergebene
/// zusätzliche Farbe, die photo_vaults feste 5er-Palette nicht kennt) statt
/// eines rätselhaften internen Werts.
String? _internalColorLabel(String xmpLabel) => switch (xmpLabel) {
  'Red' => 'red',
  'Yellow' => 'yellow',
  'Green' => 'green',
  'Blue' => 'blue',
  'Purple' => 'purple',
  _ => null,
};

/// Umkehrung von `_toXmpGps` in xmp_writer.dart (Format
/// `"Grad,Minuten.mmmmmmR"`, R = Himmelsrichtung N/S/E/W). Gibt `null` bei
/// nicht parsbaren Werten zurück, statt zu werfen – ein einzelnes
/// kaputtes GPS-Feld soll nicht den ganzen Sidecar unbrauchbar machen.
double? _parseXmpGps(String value, {required bool isLatitude}) {
  final match = RegExp(
    r'^(\d+),(\d+(?:\.\d+)?)([NSEW])$',
  ).firstMatch(value.trim());
  if (match == null) return null;
  final degrees = double.tryParse(match.group(1)!);
  final minutes = double.tryParse(match.group(2)!);
  final ref = match.group(3)!;
  if (degrees == null || minutes == null) return null;
  final expectedRefs = isLatitude ? const {'N', 'S'} : const {'E', 'W'};
  if (!expectedRefs.contains(ref)) return null;
  final decimal = degrees + minutes / 60;
  return (ref == 'S' || ref == 'W') ? -decimal : decimal;
}
