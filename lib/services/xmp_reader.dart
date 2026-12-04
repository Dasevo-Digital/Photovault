import 'dart:io';

import 'package:kern/services/beilagenangaben.dart';
import 'package:kern/services/xmp_lesen.dart';
import 'package:path/path.dart' as p;

export 'package:kern/services/xmp_lesen.dart';

/// Die Beilage neben der Datei [pfad], unter dem Namen von Photo Vault und
/// Lightroom oder dem von darktable; `null`, wenn keine lesbare da ist.
Beilagenangaben? beilageNeben(String pfad) {
  try {
    final datei = neuesteXmpBeilage([
      File(p.setExtension(pfad, '.xmp')),
      File('$pfad.xmp'),
    ]);
    final angaben = datei == null ? null : parseXmpFile(datei)?.alsBeilage;
    return angaben == null || angaben.alsMap().isEmpty ? null : angaben;
  } on FileSystemException {
    return null;
  }
}

/// Ordnet [beilagen] aus einem frei gewählten Ordner den [fotos] nach Namen
/// zu (Kennung → Datei), ohne Rücksicht auf Gross- und Kleinschreibung.
///
/// Für verbundene Bibliotheken: Die Originale liegen dort am Server, neben
/// ihnen lässt sich also nichts finden (#346). Tragen zwei Fotos denselben
/// Namen (Kameras zählen nach 9999 von vorn), bleibt ihre Beilage unbenutzt:
/// Lieber nichts übernehmen als die Sterne des falschen Fotos. Aus demselben
/// Grund bleibt ein Foto ohne Beilage, wenn zwei Unterordner je eine für
/// seinen Namen haben. Im selben Ordner gilt wie sonst die neueste.
Map<String, File> ordneBeilagenZu(
  Iterable<File> beilagen,
  Iterable<({String id, String name})> fotos,
) {
  final jeName = <String, List<String>>{};
  for (final f in fotos) {
    final name = f.name.toLowerCase();
    jeName.putIfAbsent(name, () => []).add(f.id);
    final ohne = p.withoutExtension(name);
    if (ohne != name) jeName.putIfAbsent(ohne, () => []).add(f.id);
  }
  final kandidaten = <String, List<File>>{};
  for (final b in beilagen) {
    final name = p.withoutExtension(p.basename(b.path)).toLowerCase();
    final treffer = jeName[name];
    if (treffer != null && treffer.length == 1) {
      kandidaten.putIfAbsent(treffer.single, () => []).add(b);
    }
  }
  return {
    for (final e in kandidaten.entries)
      if (e.value.map((f) => f.parent.path).toSet().length == 1)
        e.key: e.value.length == 1
            ? e.value.single
            : neuesteXmpBeilage(e.value) ?? e.value.first,
  };
}

/// Liest [file] als XMP-Sidecar ein. Gibt `null` zurück, wenn die Datei
/// fehlt oder kein gültiges XML/keine `rdf:Description` enthält.
XmpFields? parseXmpFile(File file) {
  if (!file.existsSync()) return null;
  return parseXmpContent(file.readAsStringSync());
}

/// Von [kandidaten] die vorhandene Datei, bei mehreren die zuletzt
/// geänderte: Beide Beilagen können liegen, wenn darktable neben einer von
/// hier geschriebenen eine eigene anlegt (#343).
File? neuesteXmpBeilage(Iterable<File> kandidaten) {
  File? beste;
  DateTime? zeit;
  for (final f in kandidaten) {
    if (!f.existsSync()) continue;
    final t = f.lastModifiedSync();
    if (zeit == null || t.isAfter(zeit)) {
      beste = f;
      zeit = t;
    }
  }
  return beste;
}

/// Wie viele Bytes vom Dateianfang nach einem eingebetteten XMP-Paket
/// durchsucht werden.
///
/// Ein Megabyte. Bei JPEG steht das APP1-Segment mit dem Paket unmittelbar
/// hinter dem Dateikopf, bei TIFF-Ableitungen (DNG, CR3) zeigt die IFD0 zu
/// Beginn darauf, und HEIC legt seine Metadaten ebenfalls nach vorn. Eine
/// 40-MB-RAW-Datei ganz einzulesen, nur um die ersten Kilobyte zu
/// durchsuchen, wäre bei 8000 Aufnahmen der teuerste Teil des ganzen Laufs.
///
/// Der Preis steht hier, damit er nicht verschwiegen wird: Ein Paket, das
/// weiter hinten steht, wird nicht gefunden. Für diesen Fall gibt es
/// weiterhin den Beipackzettel daneben.
const int xmpSuchtiefe = 1024 * 1024;

/// Liest das in [file] eingebettete XMP-Paket, falls eines vorhanden ist.
///
/// **Warum überhaupt.** Der Leser kannte bis hierher nur Beipackzettel.
/// Alles, was mit eingebettetem XMP und ohne `.xmp` daneben aus Lightroom,
/// digiKam oder einer Kamera kommt, kam damit ohne Schlagwörter, ohne
/// Bewertung und ohne Gesichtsnamen an – und man sah es der Datei nicht an.
///
/// Gesucht wird nach der Zeichenkette `<x:xmpmeta` bis `</x:xmpmeta>`. Das
/// ist bewusst kein Formatparser: Ein solcher müsste JPEG, HEIF, TIFF, CR3
/// und PNG einzeln beherrschen, und das XMP-Paket ist in allen dieser
/// Formate genau diese Zeichenfolge im Klartext. Der Zusatz „Extended XMP"
/// (Adobe verteilt sehr grosse Pakete über mehrere Segmente) bleibt
/// unberücksichtigt – dort steht typischerweise ein Vorschaubild, keine
/// Bewertung.
XmpFields? parseEingebettetesXmp(File file) {
  final roh = eingebettetesXmpPaket(file);
  return roh == null ? null : parseXmpContent(roh);
}

/// Das rohe Paket aus [file], oder `null`. Getrennt von
/// [parseEingebettetesXmp], damit sich das Suchen ohne Parsen prüfen lässt.
String? eingebettetesXmpPaket(File file) {
  if (!file.existsSync()) return null;
  final RandomAccessFile griff;
  try {
    griff = file.openSync();
  } on FileSystemException {
    return null;
  }
  try {
    final laenge = griff.lengthSync();
    final zuLesen = laenge < xmpSuchtiefe ? laenge : xmpSuchtiefe;
    if (zuLesen <= 0) return null;
    final bytes = griff.readSync(zuLesen);
    return xmpAusBytes(bytes);
  } on FileSystemException {
    return null;
  } finally {
    griff.closeSync();
  }
}

/// Wo für eine Aufnahme nach XMP gesucht wird: die möglichen Beilagen und,
/// falls keine davon trägt, die Datei selbst. [datei] ist `null`, wenn sie
/// nicht hier liegt oder nicht durchsucht werden soll.
typedef XmpQuelle = ({String id, List<String> beilagen, String? datei});

/// Was [leseXmpQuellen] je Aufnahme gefunden hat.
typedef XmpFund = ({XmpFields felder, bool eingebettet});

/// Liest für jede Quelle die neueste vorhandene Beilage, sonst das in die
/// Datei eingebettete Paket.
///
/// Nur Dateiarbeit und ohne Flutter, damit es in einem eigenen Isolate
/// laufen kann: Je Aufnahme ohne Beilage wird bis zu [xmpSuchtiefe]
/// gelesen, bei Tausenden Fotos sind das Gigabyte. Im Isolat der
/// Oberfläche stand das Fenster dabei minutenlang still.
///
/// Eine unlesbare Datei überspringt nur sich selbst, nicht den ganzen Lauf.
Map<String, XmpFund> leseXmpQuellen(List<XmpQuelle> quellen) {
  final ergebnis = <String, XmpFund>{};
  for (final q in quellen) {
    try {
      final beilage = neuesteXmpBeilage([for (final b in q.beilagen) File(b)]);
      final ausBeilage = beilage == null ? null : parseXmpFile(beilage);
      if (ausBeilage != null) {
        ergebnis[q.id] = (felder: ausBeilage, eingebettet: false);
        continue;
      }
      final datei = q.datei;
      if (datei == null) continue;
      final eingebettet = parseEingebettetesXmp(File(datei));
      if (eingebettet != null) {
        ergebnis[q.id] = (felder: eingebettet, eingebettet: true);
      }
    } on Object {
      // Kaputte Beilage oder nicht lesbare Datei: weiter mit der nächsten.
    }
  }
  return ergebnis;
}
