import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kern/services/wasserzeichen.dart';

import 'export_service.dart' show verdeckeBereiche;

/// So viele Punkte darf ein 16-Bit-TIFF mit Entwicklung haben (#788) –
/// dieselbe Zahl wie `Ausgabe16.hoechstensPunkte` in ImageConverter.swift.
///
/// Das Bild liegt beim Zusammensetzen mehrfach im Speicher: Core Image
/// rechnet in RGBA (8 Byte je Punkt), Dart hält es mit 6 Byte je Punkt und
/// schreibt die Datei noch einmal so gross. Bei 100 MP sind das um 2 GB
/// für eine Aufnahme, deshalb läuft davon immer nur eine auf einmal
/// (siehe `ExportService`).
const tiff16HoechstensPixel = 100000000;

/// Ein entwickeltes Bild mit 16 Bit je Kanal, wie es Core Image für das
/// 16-Bit-TIFF liefert (#788): RGB, je Kanal zwei Byte little endian,
/// Zeile für Zeile von oben, und das Farbprofil, in dem die Werte stehen.
class Bild16 {
  Bild16(this.breite, this.hoehe, this.rgb16, this.icc)
    : assert(rgb16.length == breite * hoehe * 6);

  final int breite, hoehe;
  final Uint8List rgb16;
  final Uint8List icc;

  /// Liest die Antwort von `developImage` mit `sechzehnBit` (Aufbau siehe
  /// `Ausgabe16` in ImageConverter.swift). `null`, wenn sie nicht so
  /// aussieht.
  static Bild16? aus(Uint8List antwort) {
    if (antwort.length < 16 ||
        antwort[0] != 0x50 ||
        antwort[1] != 0x56 ||
        antwort[2] != 0x31 ||
        antwort[3] != 0x36) {
      return null;
    }
    final kopf = ByteData.sublistView(antwort, 0, 16);
    final breite = kopf.getUint32(4, Endian.little);
    final hoehe = kopf.getUint32(8, Endian.little);
    final profil = kopf.getUint32(12, Endian.little);
    if (breite == 0 ||
        hoehe == 0 ||
        breite * hoehe > tiff16HoechstensPixel ||
        profil == 0) {
      return null;
    }
    final start = (16 + profil + 7) ~/ 8 * 8;
    final laenge = breite * hoehe * 6;
    if (antwort.length != start + laenge) return null;
    return Bild16(
      breite,
      hoehe,
      Uint8List.sublistView(antwort, start),
      Uint8List.sublistView(antwort, 16, 16 + profil),
    );
  }
}

/// Was [tiff16Schreiben] braucht – als ein Wert, damit es mit `compute` in
/// ein Isolate geht.
typedef Tiff16Auftrag = ({
  Bild16 bild,

  /// Normierte Rechtecke zum Verwischen (Gesichter, Kennzeichen).
  List<(double, double, double, double)> verdecken,

  /// Das Zeichen, schon im Farbraum von [Bild16.icc], und wo es hin soll.
  ({Zeichenpixel pixel, Wasserzeichen wasserzeichen})? zeichen,

  /// Aufnahmezeit, Kamera, Rechte und gegebenenfalls der Ort –
  /// `aufnahmeangabenExif`; `null` beim Datenschutzexport.
  img.ExifData? angaben,
});

/// Das 16-Bit-TIFF eines Exports (#788): unkomprimiert, RGB mit 16 Bit je
/// Kanal, mit dem Farbprofil des Bildes und den Aufnahmeangaben; Gesichter
/// und Wasserzeichen wie beim JPEG-Weg ([verdeckeBereiche],
/// [rechneZeichenpixelEin] – beide rechnen in jedem Format des
/// Bildpakets).
///
/// **Selbst zusammengesetzt statt über `encodeTiff`.** Der Kodierer des
/// Bildpakets schreibt die Verzeichnisse in „big endian“ (`MM`), die
/// Punkte aber so, wie sie im Speicher liegen – bei 16 Bit also in der
/// falschen Reihenfolge –, und trägt die Bittiefe nur einmal statt je
/// Kanal ein; strenge Leser lehnen das ab. Hier stehen die Verzeichnisse
/// über `ExifData.write` (das gleiche Gerüst), die Punkte werden vorher
/// auf „big endian“ gedreht, und jede Angabe steht, wie TIFF 6.0 sie
/// verlangt.
Uint8List tiff16Schreiben(Tiff16Auftrag a) {
  final b = a.bild;
  final bild = img.Image.fromBytes(
    width: b.breite,
    height: b.hoehe,
    bytes: b.rgb16.buffer,
    bytesOffset: b.rgb16.offsetInBytes,
    format: img.Format.uint16,
    numChannels: 3,
  );
  if (a.verdecken.isNotEmpty) verdeckeBereiche(bild, a.verdecken);
  if (a.zeichen case final z?) {
    rechneZeichenpixelEin(bild, z.pixel, z.wasserzeichen);
  }

  final punkte = bild.toUint8List();
  _aufBigEndian(punkte);

  final exif = img.ExifData();
  final ifd = exif.imageIfd;
  if (a.angaben case final angaben?) ifd.copy(angaben.imageIfd);
  ifd['ImageWidth'] = img.IfdValueLong(b.breite);
  ifd['ImageHeight'] = img.IfdValueLong(b.hoehe);
  ifd['BitsPerSample'] = img.IfdValueShort.list(const [16, 16, 16]);
  ifd['Compression'] = img.IfdValueShort(1);
  ifd['PhotometricInterpretation'] = img.IfdValueShort(2);
  ifd['StripOffsets'] = img.IfdValueUndefined.view(punkte);
  ifd['Orientation'] = img.IfdValueShort(1);
  ifd['SamplesPerPixel'] = img.IfdValueShort(3);
  ifd['RowsPerStrip'] = img.IfdValueLong(b.hoehe);
  ifd['StripByteCounts'] = img.IfdValueLong(punkte.length);
  ifd['PlanarConfiguration'] = img.IfdValueShort(1);
  ifd['SampleFormat'] = img.IfdValueShort.list(const [1, 1, 1]);
  ifd[0x8773] = img.IfdValueUndefined.view(b.icc);
  // Die Zeiger auf EXIF und GPS setzt `write` selbst; hier stehen sie nur,
  // damit sie mit den übrigen aufsteigend einsortiert werden – TIFF
  // verlangt die Einträge eines Verzeichnisses in dieser Reihenfolge.
  if (ifd.sub.containsKey('exif')) ifd[0x8769] = img.IfdValueLong(0);
  if (ifd.sub.containsKey('gps')) ifd[0x8825] = img.IfdValueLong(0);
  final sortiert = ifd.data.entries.toList()
    ..sort((x, y) => x.key.compareTo(y.key));
  ifd.data
    ..clear()
    ..addEntries(sortiert);

  final aus = img.OutputBuffer(size: punkte.length + b.icc.length + 0x4000);
  exif.write(aus);
  return aus.getBytes();
}

/// Dreht je zwei Byte um – die Punkte liegen little endian im Speicher,
/// die Datei ist big endian. Vier Byte auf einmal, der Rest einzeln.
void _aufBigEndian(Uint8List b) {
  final ganz = b.length ~/ 4 * 4;
  if (b.offsetInBytes % 4 == 0) {
    final w = Uint32List.view(b.buffer, b.offsetInBytes, ganz ~/ 4);
    for (var i = 0; i < w.length; i++) {
      final v = w[i];
      w[i] = ((v & 0x00ff00ff) << 8) | ((v >> 8) & 0x00ff00ff);
    }
  } else {
    for (var i = 0; i < ganz; i += 2) {
      final t = b[i];
      b[i] = b[i + 1];
      b[i + 1] = t;
    }
  }
  for (var i = ganz; i + 1 < b.length; i += 2) {
    final t = b[i];
    b[i] = b[i + 1];
    b[i + 1] = t;
  }
}
