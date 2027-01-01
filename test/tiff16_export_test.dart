import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/wasserzeichen.dart';
import 'package:photo_vault/services/raw_praezision.dart';
import 'package:photo_vault/services/tiff16_export.dart';

/// Das 16-Bit-TIFF mit Entwicklung (#788): Core Image liefert die Punkte,
/// Dart setzt die Datei zusammen – mit Farbprofil, Aufnahmeangaben,
/// verdeckten Gesichtern und Wasserzeichen wie beim JPEG.
void main() {
  /// Ein Verlauf, damit jeder Punkt anders ist; Werte über 255, damit
  /// 16 Bit auch gebraucht werden.
  Bild16 verlauf(int breite, int hoehe, {Uint8List? icc}) {
    final d = ByteData(breite * hoehe * 6);
    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        final i = (y * breite + x) * 6;
        d.setUint16(i, 1000 + x * 100, Endian.little);
        d.setUint16(i + 2, 2000 + y * 100, Endian.little);
        d.setUint16(i + 4, 0x1234, Endian.little);
      }
    }
    return Bild16(
      breite,
      hoehe,
      d.buffer.asUint8List(),
      icc ?? Uint8List.fromList(List.generate(40, (i) => i)),
    );
  }

  /// Die Einträge des ersten Verzeichnisses: Nummer → (Typ, Anzahl, Wert
  /// oder Versatz).
  Map<int, (int, int, int)> verzeichnis(Uint8List tiff) {
    final d = ByteData.sublistView(tiff);
    expect(tiff[0], 0x4d, reason: 'big endian');
    final start = d.getUint32(4);
    final anzahl = d.getUint16(start);
    return {
      for (var i = 0; i < anzahl; i++)
        d.getUint16(start + 2 + i * 12): (
          d.getUint16(start + 2 + i * 12 + 2),
          d.getUint32(start + 2 + i * 12 + 4),
          d.getUint32(start + 2 + i * 12 + 8),
        ),
    };
  }

  test('liest die Antwort von Core Image', () {
    final icc = Uint8List.fromList(List.generate(13, (i) => i + 1));
    const breite = 3, hoehe = 2;
    final start = (16 + icc.length + 7) ~/ 8 * 8;
    final antwort = Uint8List(start + breite * hoehe * 6);
    antwort.setAll(0, 'PV16'.codeUnits);
    ByteData.sublistView(antwort)
      ..setUint32(4, breite, Endian.little)
      ..setUint32(8, hoehe, Endian.little)
      ..setUint32(12, icc.length, Endian.little)
      ..setUint16(start, 0xabcd, Endian.little);
    antwort.setAll(16, icc);
    final bild = Bild16.aus(antwort)!;
    expect((bild.breite, bild.hoehe), (3, 2));
    expect(bild.icc, icc);
    expect(bild.rgb16.length, 36);
    expect(bild.rgb16.sublist(0, 2), [0xcd, 0xab]);
    // Abgeschnitten oder fremd: nichts.
    expect(Bild16.aus(Uint8List.sublistView(antwort, 0, 30)), isNull);
    expect(Bild16.aus(Uint8List(64)), isNull);
  });

  test('16 Bit je Kanal, in der richtigen Byte-Reihenfolge, mit Profil und '
      'sortierten Einträgen', () {
    final bild = verlauf(7, 5);
    final tiff = tiff16Schreiben((
      bild: bild,
      verdecken: const [],
      zeichen: null,
      angaben: null,
    ));
    expect(RawPraezision.istTiff16(tiff), isTrue);
    final tags = verzeichnis(tiff);
    expect(tags.keys.toList(), [...tags.keys]..sort(), reason: 'aufsteigend');
    expect(tags[258]!.$2, 3, reason: 'BitsPerSample je Kanal');
    expect(tags[277]!.$3 >> 16, 3, reason: 'drei Kanäle');
    expect(tags[259]!.$3 >> 16, 1, reason: 'unkomprimiert');
    // Das Profil steht unverändert drin.
    final (_, iccLaenge, iccAb) = tags[0x8773]!;
    expect(tiff.sublist(iccAb, iccAb + iccLaenge), bild.icc);
    // Die Punkte: big endian wie die Verzeichnisse.
    final ab = tags[273]!.$3;
    final d = ByteData.sublistView(tiff);
    expect(d.getUint16(ab), 1000);
    expect(d.getUint16(ab + 2), 2000);
    expect(d.getUint16(ab + 4), 0x1234);
    final letzter = ab + (4 * 7 + 6) * 6;
    expect(d.getUint16(letzter), 1600);
    expect(d.getUint16(letzter + 2), 2400);
    // Und ein fremder Leser sieht dasselbe.
    final gelesen = img.decodeTiff(tiff)!;
    expect(gelesen.bitsPerChannel, 16);
    expect(gelesen.getPixel(6, 4).r, 1600);
    expect(gelesen.getPixel(6, 4).g, 2400);
  });

  test('Aufnahmeangaben samt Ort landen in EXIF und GPS', () {
    final angaben = img.ExifData();
    angaben.imageIfd.make = 'Kamerawerk';
    angaben.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(
      '2026:07:01 10:00:00',
    );
    angaben.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
    final tiff = tiff16Schreiben((
      bild: verlauf(4, 4),
      verdecken: const [],
      zeichen: null,
      angaben: angaben,
    ));
    expect(RawPraezision.istTiff16(tiff), isTrue);
    final tags = verzeichnis(tiff);
    expect(tags.keys, containsAll([0x010f, 0x8769, 0x8825]));
    final exif = img.ExifData.fromInputBuffer(img.InputBuffer(tiff));
    expect(exif.imageIfd.make, 'Kamerawerk');
    expect(exif.exifIfd['DateTimeOriginal']?.toString(), '2026:07:01 10:00:00');
    expect(exif.gpsIfd['GPSLatitudeRef']?.toString(), 'N');
  });

  test('Gesichter verdeckt und Wasserzeichen eingerechnet, in 16 Bit', () {
    const breite = 64, hoehe = 48;
    final d = ByteData(breite * hoehe * 6);
    // Links hell, rechts dunkel – das Verwischen mischt es.
    for (var y = 0; y < hoehe; y++) {
      for (var x = 0; x < breite; x++) {
        final v = x < breite ~/ 2 ? 60000 : 3000;
        for (var k = 0; k < 3; k++) {
          d.setUint16((y * breite + x) * 6 + k * 2, v, Endian.little);
        }
      }
    }
    final bild = Bild16(breite, hoehe, d.buffer.asUint8List(), Uint8List(8));
    final zeichen = Zeichenpixel(
      2,
      2,
      Uint8List.fromList(List.filled(16, 255)),
    );
    final tiff = tiff16Schreiben((
      bild: bild,
      verdecken: const [(0.4, 0.4, 0.2, 0.2)],
      zeichen: (
        pixel: zeichen,
        wasserzeichen: const Wasserzeichen(
          text: 'x',
          lage: Wasserzeichenlage.untenRechts,
          deckkraft: 1,
        ),
      ),
      angaben: null,
    ));
    final gelesen = img.decodeTiff(tiff)!;
    expect(gelesen.bitsPerChannel, 16);
    // Mitten im verdeckten Bereich liegt nicht mehr die harte Kante.
    final links = gelesen.getPixel(breite ~/ 2 - 1, hoehe ~/ 2).r;
    final rechts = gelesen.getPixel(breite ~/ 2, hoehe ~/ 2).r;
    expect((links - rechts).abs(), lessThan(57000 ~/ 2));
    // Ausserhalb bleibt das Bild, wie es war.
    expect(gelesen.getPixel(2, 2).r, 60000);
    // Unten rechts weiss eingerechnet: volle 16 Bit.
    // Der Iterator des Bildpakets nimmt für jeden Punkt dasselbe Objekt;
    // also gleich die Lage merken.
    final weiss = [
      for (final p in gelesen)
        if (p.r == 65535) (p.x, p.y),
    ];
    expect(weiss, isNotEmpty);
    expect(weiss.every((w) => w.$1 > breite ~/ 2 && w.$2 > hoehe ~/ 2), isTrue);
  });

  test('ein Probebild für andere Programme', () {
    // Mit PV_TIFF16_PROBE=<Pfad> bleibt eine Datei liegen, die sich mit
    // sips, Vorschau oder GIMP öffnen lässt.
    final ziel = Platform.environment['PV_TIFF16_PROBE'];
    if (ziel == null) return;
    final iccDatei = Platform.environment['PV_TIFF16_ICC'];
    final angaben = img.ExifData();
    angaben.imageIfd.make = 'Kamerawerk';
    angaben.exifIfd['DateTimeOriginal'] = img.IfdValueAscii(
      '2026:07:01 10:00:00',
    );
    File(ziel).writeAsBytesSync(
      tiff16Schreiben((
        bild: verlauf(
          16,
          8,
          icc: iccDatei == null ? null : File(iccDatei).readAsBytesSync(),
        ),
        verdecken: const [],
        zeichen: null,
        angaben: angaben,
      )),
    );
  });
}
