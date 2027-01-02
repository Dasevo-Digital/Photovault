/// Die Umrechnungen zwischen sRGB und linearem Licht für die Entwicklung
/// auf dem Prozessor (#793) – dieselben Formeln wie `srgbToLinear` und
/// `linearToSrgb` in den Shadern (shaders/develop_*.frag), als Tabellen.
///
/// **Warum Tabellen.** Je Punkt und Stufe rechnet die Entwicklung diese
/// Umrechnung mehrfach; `pow` kostet in Dart ein Vielfaches einer
/// Tabellenabfrage. Die Tabellen sind so fein, dass der Fehler unter
/// einem Hundertstel einer Stufe von 255 bleibt (in den Tests gemessen).
///
/// Jedes Isolat baut sie beim ersten Gebrauch selbst – Dart legt
/// oberste Variablen je Isolat an.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// sRGB (0..1) nach linear, wie `srgbToLinear` im Shader (`step` nimmt
/// ab 0,04045 die Potenz).
double srgbZuLinear(double c) =>
    c < 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// Linear nach sRGB (0..1), wie `linearToSrgb` im Shader – ohne Grenze
/// nach oben, die setzt der Aufrufer.
double linearZuSrgb(double c) {
  if (c <= 0) return 0;
  return c < 0.0031308
      ? c * 12.92
      : 1.055 * math.pow(c, 1 / 2.4).toDouble() - 0.055;
}

/// Ein Byte (sRGB) als lineares Licht – genau, nicht genähert.
final Float64List linearAusByte = Float64List.fromList([
  for (var i = 0; i < 256; i++) srgbZuLinear(i / 255),
]);

/// Stützstellen der feinen Tabellen über 0..1.
const _fein = 4096;

final Float64List _srgbFein = Float64List.fromList([
  for (var i = 0; i <= _fein + 1; i++) linearZuSrgb(math.min(1, i / _fein)),
]);

final Float64List _linearFein = Float64List.fromList([
  for (var i = 0; i <= _fein + 1; i++) srgbZuLinear(math.min(1, i / _fein)),
]);

/// [c] (linear, beliebig) als sRGB in 0..1 – begrenzt wie
/// `linearToSrgb(clamp(c, 0, 1))` im Shader.
double srgbAus(double c) {
  if (!(c > 0)) return 0;
  if (c >= 1) return 1;
  final pos = c * _fein;
  final i = pos.toInt();
  final t = _srgbFein[i];
  return t + (_srgbFein[i + 1] - t) * (pos - i);
}

/// [s] (sRGB, beliebig) als lineares Licht – begrenzt auf 0..1 wie
/// `srgbToLinear(clamp(s, 0, 1))`.
double linearAus(double s) {
  if (!(s > 0)) return 0;
  if (s >= 1) return 1;
  final pos = s * _fein;
  final i = pos.toInt();
  final t = _linearFein[i];
  return t + (_linearFein[i + 1] - t) * (pos - i);
}

/// Die untere Grenze im linearen Licht, ab der ein Byte [k] herauskommt:
/// dort liegt `linearToSrgb(c) · 255` genau bei `k − ½`.
final Float64List _schwellen = Float64List.fromList([
  double.negativeInfinity,
  for (var k = 1; k < 256; k++) srgbZuLinear((k - 0.5) / 255),
  double.infinity,
]);

/// Je Abschnitt der feinen Tabelle das kleinste Byte darin.
final Uint8List _abschnittStart = () {
  final aus = Uint8List(_fein + 1);
  var k = 0;
  for (var i = 0; i <= _fein; i++) {
    final c = i / _fein;
    while (c >= _schwellen[k + 1]) {
      k++;
    }
    aus[i] = k;
  }
  return aus;
}();

/// [c] (linear) als sRGB-Byte, gerundet wie der Shader beim Schreiben
/// ins Zwischenbild: `round(linearToSrgb(clamp(c, 0, 1)) · 255)`.
///
/// Über die Schwellen statt über `pow` und Runden: Das Ergebnis ist
/// genau, und je Abschnitt gibt es höchstens eine Schwelle (der
/// steilste Teil der Kurve braucht 3·10⁻⁴ je Stufe, ein Abschnitt ist
/// 2,4·10⁻⁴ breit).
int byteAusLinear(double c) {
  if (!(c > 0)) return 0;
  if (c >= 1) return 255;
  var k = _abschnittStart[(c * _fein).toInt()];
  while (c >= _schwellen[k + 1]) {
    k++;
  }
  return k;
}

/// [s] (sRGB in 0..1, beliebig) als Byte: `round(clamp(s, 0, 1) · 255)`.
int byteAusSrgb(double s) {
  if (!(s > 0)) return 0;
  if (s >= 1) return 255;
  return (s * 255 + 0.5).toInt();
}

/// Helligkeit nach Rec. 709, wie `luma` in den Shadern.
const lumaR = 0.2126, lumaG = 0.7152, lumaB = 0.0722;

/// `smoothstep` aus GLSL.
double glatt(double von, double bis, double x) {
  var t = (x - von) / (bis - von);
  if (t < 0) t = 0;
  if (t > 1) t = 1;
  return t * t * (3 - 2 * t);
}

final _f32 = Float32List(1);

/// [x] auf einfache Genauigkeit gerundet, wie die GPU rechnet – für die
/// Stellen, an denen es auf das letzte Bit ankommt (die Zufallszahlen der
/// Körnung).
double f32(double x) {
  _f32[0] = x;
  return _f32[0];
}
