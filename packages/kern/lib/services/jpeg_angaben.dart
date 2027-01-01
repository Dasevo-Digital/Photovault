import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../db/database.dart';

/// Schreibt in eine gewandelte JPEG-Datei, was ein anderes Programm über die
/// Aufnahme wissen sollte (#210): den Aufnahmezeitpunkt, die Kamera, Urheber
/// und Rechte (#542) und die Ausrichtung „oben“ – die Pixel sind beim
/// Wandeln schon gedreht.
///
/// **Warum nachträglich.** Der Wandler streift jeden EXIF-Anhang ab (siehe
/// `DesktopImageTools.convertToJpeg`), weil der Datenschutzexport und das
/// Fotobuch sich darauf verlassen. Wer ein DNG als JPEG herunterlädt, will
/// aber, dass es im nächsten Programm am richtigen Tag steht.
///
/// **Ohne Ort, solange [mitOrt] ihn nicht verlangt.** Die Datei verlässt
/// die Bibliothek, wird geteilt und weitergeschickt; der Ort steht weiter
/// in der Bibliothek und im Original. Mit [mitOrt] kommt er als GPS-Angabe
/// dazu – so, wie die XMP-Beilage desselben Exports ihn trägt (BEA-128).
///
/// **Den Zeitzonenversatz nur mit [mitZeitversatz]** (`OffsetTimeOriginal`,
/// siehe `zeitversatz.dart`) – für eine Datei, die wieder in die Bibliothek
/// kommt, etwa ein hochskaliertes (#500) oder zusammengefügtes Foto (#498):
/// Der Import liest ihn so wieder ein. Steht die Zeit nicht im EXIF
/// (Kalenderdatierung), auch der Versatz nicht.
///
/// Gibt [jpeg] unverändert zurück, wenn sich der Anhang nicht einsetzen
/// lässt.
Uint8List mitAufnahmeangaben(
  Uint8List jpeg,
  AssetData a, {
  bool mitOrt = false,
  bool mitZeitversatz = false,
}) {
  try {
    return img.injectJpgExif(
          jpeg,
          aufnahmeangabenExif(
            a,
            mitOrt: mitOrt,
            mitZeitversatz: mitZeitversatz,
          ),
        ) ??
        jpeg;
  } catch (_) {
    return jpeg;
  }
}

/// Die Angaben von [mitAufnahmeangaben] als EXIF-Block – auch für das
/// 16-Bit-TIFF des Exports (#788), das sie in seine eigenen Verzeichnisse
/// schreibt.
img.ExifData aufnahmeangabenExif(
  AssetData a, {
  bool mitOrt = false,
  bool mitZeitversatz = false,
}) {
  final ort = a.fileCreatedAt.toLocal();
  String zwei(int n) => n.toString().padLeft(2, '0');
  final zeit =
      '${ort.year.toString().padLeft(4, '0')}:${zwei(ort.month)}:'
      '${zwei(ort.day)} ${zwei(ort.hour)}:${zwei(ort.minute)}:'
      '${zwei(ort.second)}';
  final exif = img.ExifData();
  exif.imageIfd.orientation = 1;
  if (a.datumVon == null) exif.imageIfd['DateTime'] = img.IfdValueAscii(zeit);
  if (a.cameraMake case final m? when m.trim().isNotEmpty) {
    exif.imageIfd.make = m;
  }
  if (a.cameraModel case final m? when m.trim().isNotEmpty) {
    exif.imageIfd.model = m;
  }
  // Urheber und Rechte (#542) – als UTF-8: Das Bildpaket schriebe sonst
  // jedes Zeichen als ein Byte, und „Łukasz“ käme als „Aukasz“ an. Der
  // Import liest UTF-8 zuerst (siehe `urheberAusExif`).
  if (a.urheber case final u? when u.trim().isNotEmpty) {
    exif.imageIfd['Artist'] = img.IfdValueAscii.list(utf8.encode(u));
  }
  if (a.rechte case final r? when r.trim().isNotEmpty) {
    exif.imageIfd['Copyright'] = img.IfdValueAscii.list(utf8.encode(r));
  }
  if (a.datumVon == null) {
    exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(zeit);
    exif.exifIfd['DateTimeDigitized'] = img.IfdValueAscii(zeit);
    if (a.zeitversatzMinuten case final v? when mitZeitversatz) {
      exif.exifIfd['OffsetTimeOriginal'] = img.IfdValueAscii(_versatzText(v));
    }
  }
  if ((a.latitude, a.longitude) case (final lat?, final lon?) when mitOrt) {
    final gps = exif.gpsIfd;
    gps['GPSLatitudeRef'] = img.IfdValueAscii(lat < 0 ? 'S' : 'N');
    gps['GPSLatitude'] = _gradMinutenSekunden(lat);
    gps['GPSLongitudeRef'] = img.IfdValueAscii(lon < 0 ? 'W' : 'E');
    gps['GPSLongitude'] = _gradMinutenSekunden(lon);
  }
  return exif;
}

/// Grad, Minuten und Sekunden als drei Brüche – die Form, die EXIF für
/// GPS-Angaben vorschreibt. `setGpsLocation` aus `package:image` schreibt
/// stattdessen eine Kommazahl, die übliche Leser nicht verstehen.
img.IfdValueRational _gradMinutenSekunden(double wert) {
  final a = wert.abs();
  final grad = a.floor();
  final minuten = ((a - grad) * 60).floor();
  final sekunden = ((a - grad) * 60 - minuten) * 60;
  // `package:image` gibt den Bruch selbst nicht heraus, nur Werte, die
  // ihn tragen (wie in der Gastprüfung des Servers).
  return img.IfdValueRational(grad, 1)
    ..value.addAll(img.IfdValueRational(minuten, 1).value)
    ..value.addAll(
      img.IfdValueRational((sekunden * 10000).round(), 10000).value,
    );
}

/// Der Versatz in Minuten als EXIF-Text: `+02:00`, `-04:30`; null als `Z`
/// – ein geschriebenes `+00:00` liest der Import als Werkseinstellung einer
/// Kamera und verwirft es (siehe `zeitversatzAusText`).
String _versatzText(int minuten) {
  if (minuten == 0) return 'Z';
  String zwei(int n) => n.toString().padLeft(2, '0');
  final b = minuten.abs();
  return '${minuten < 0 ? '-' : '+'}${zwei(b ~/ 60)}:${zwei(b % 60)}';
}
