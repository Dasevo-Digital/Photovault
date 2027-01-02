import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Ein Bild mit acht Bit je Kanal für die Entwicklung auf dem Prozessor
/// (#793), Zeile 0 oben, die Kanäle je Punkt nebeneinander.
///
/// **Ausserhalb des Dart-Speichers.** Der Puffer liegt im Speicher des
/// Prozesses (`malloc`), nicht im Heap eines Isolats. So können alle
/// Helfer eines [Rechenkreis] dasselbe Bild lesen und jeder seinen Teil
/// hineinschreiben, ohne dass 135 MB (45 Megapixel zu drei Bytes) für
/// jeden Helfer kopiert werden. Über Isolatgrenzen reisen nur Masse und
/// [adresse].
///
/// **Acht Bit wie der Shader-Weg.** Zwischen zwei Stufen liegt jedes Bild
/// dort als RGBA mit acht Bit je Kanal (`toImageSync`); hier ebenso, nur
/// ohne den Alphakanal, den ein Foto nicht braucht. Fliesskomma je Punkt
/// wären bei 45 Megapixeln über 500 MB je Bild.
///
/// Wer einen Puffer anlegt, gibt ihn mit [freigeben] wieder frei – ein
/// vergessener ist verlorener Speicher bis zum Ende des Prozesses.
final class Bildpuffer {
  const Bildpuffer._(this.breite, this.hoehe, this.kanaele, this.adresse);

  /// Legt einen Puffer an; der Inhalt ist unbestimmt. Wirft
  /// [ArgumentError], wenn der Speicher nicht reicht.
  factory Bildpuffer.neu(int breite, int hoehe, {int kanaele = 3}) {
    if (breite <= 0 || hoehe <= 0 || kanaele <= 0 || kanaele > 4) {
      throw ArgumentError('pv_bildpuffer_masse');
    }
    final zeiger = malloc<Uint8>(breite * hoehe * kanaele);
    return Bildpuffer._(breite, hoehe, kanaele, zeiger.address);
  }

  /// Ein Puffer, den ein anderes Isolat angelegt hat (siehe [adresse]).
  factory Bildpuffer.vonAdresse(
    int adresse,
    int breite,
    int hoehe, {
    int kanaele = 3,
  }) => Bildpuffer._(breite, hoehe, kanaele, adresse);

  /// Die Punkte von [rgb] (drei Bytes je Punkt) in einem neuen Puffer.
  factory Bildpuffer.aus(Uint8List rgb, int breite, int hoehe) {
    if (rgb.length != breite * hoehe * 3) {
      throw ArgumentError('pv_bildpuffer_laenge');
    }
    return Bildpuffer.neu(breite, hoehe)..bytes.setAll(0, rgb);
  }

  final int breite;
  final int hoehe;

  /// 3 für ein Farbbild, 1 für eine Maske.
  final int kanaele;

  /// Wo der Puffer im Speicher liegt – für die Helfer.
  final int adresse;

  int get laenge => breite * hoehe * kanaele;

  /// Die Bytes als Liste – eine Sicht, keine Kopie. Gültig bis
  /// [freigeben].
  Uint8List get bytes =>
      Pointer<Uint8>.fromAddress(adresse).asTypedList(laenge);

  /// Ein neuer Puffer mit demselben Inhalt.
  Bildpuffer kopie() {
    final neu = Bildpuffer.neu(breite, hoehe, kanaele: kanaele);
    neu.bytes.setAll(0, bytes);
    return neu;
  }

  /// Gibt den Speicher frei. Danach darf niemand den Puffer mehr lesen,
  /// auch kein Helfer.
  void freigeben() => malloc.free(Pointer<Uint8>.fromAddress(adresse));
}
