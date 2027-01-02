/// Radien und Stärken der Regler, die Nachbarpunkte brauchen – Schärfe,
/// Rauschminderung, Struktur, Klarheit, Vignettierung und Körnung.
///
/// **Eine Stelle für alle Wege ohne Core Image.** Der Shader-Weg (Paket
/// zierbild, `entwickeln_nachbarn.dart`) und die Entwicklung auf dem
/// Prozessor am Server (`entwickeln_cpu/`, #793) rechnen mit denselben
/// Zahlen; bis 3.91 standen sie nur im Shader-Weg, und der Server hätte
/// eine zweite Liste gebraucht. Die Herleitung der Formeln aus Messungen
/// an Core Image steht bei `NachbarShader` im Paket zierbild.
library;

import 'dart:math' as math;

import 'entwicklungswerte.dart';

/// Radius von CISharpenLuminance (Vorgabe von Core Image).
const schaerfeSigma = 1.69;

/// Glättungsradius von CINoiseReduction – gemessen: Rauschen gleich
/// welcher Stärke sinkt unterhalb der Schwelle auf das 0,24-Fache, das
/// entspricht einem Gauß mit σ 1,2.
const rauschenSigma = 1.2;

/// Klarheitsradius bei einer Bildkante von 1600 Punkten.
const klarheitRadiusBei1600 = 20.0;

/// Der Klarheitsradius für ein Bild dieser Grösse.
///
/// **Mit der Bildgrösse, nicht fest.** Die Vorschau rechnet mit 1600
/// Punkten Kante, das Speichern mit 4096. Bei festen 20 Pixeln wirkte die
/// Klarheit im gespeicherten Bild nur auf ein Sechstel der Fläche, die
/// man in der Vorschau beurteilt hat. Schärfe und Rauschminderung bleiben
/// in Pixeln: Sie arbeiten an der feinsten Struktur, die das Bild hat.
double klarheitSigma(int breite, int hoehe) =>
    klarheitRadiusBei1600 * math.max(breite, hoehe) / 1600;

/// Radius der Struktur (#663) bei einer Bildkante von 1600 Punkten:
/// zwischen Schärfe (1,69, fest) und Klarheit (20). Er wächst mit dem Bild
/// wie der der Klarheit, damit das gespeicherte Bild dieselbe Struktur
/// trägt wie die Vorschau.
const strukturRadiusBei1600 = 5.0;

/// Der Strukturradius für ein Bild dieser Grösse.
double strukturSigma(int breite, int hoehe) =>
    strukturRadiusBei1600 * math.max(breite, hoehe) / 1600;

/// Stärke der Struktur zum Regler: positiv anderthalbfach wie die
/// Klarheit, negativ halb so stark – bei −1 bleibt ein Viertel der feinen
/// Struktur, genug gegen unruhige Haut, ohne dass das Bild verwaschen wirkt.
double strukturStaerke(double structure) =>
    structure > 0 ? 1.5 * structure : 0.75 * structure;

/// Verstärkung der Schärfe-Stufe zum Regler (CISharpenLuminance mit
/// `inputSharpness = 2·s`; gemessen entspricht das genau dieser Zahl).
double schaerfeStaerke(double sharpness) => 2 * sharpness;

/// Stärke der Klarheit zum Regler.
///
/// Positiv wie unter macOS (CIUnsharpMask, Stärke 1,5·c). Negativ halb so
/// stark: −1 nimmt die Hälfte des Kontrasts über grössere Flächen weg.
/// Mit −1,5 bliebe nicht weniger, sondern ein umgekehrtes Detail übrig.
double klarheitStaerke(double clarity) =>
    clarity > 0 ? 1.5 * clarity : 0.5 * clarity;

/// Stärke der Vignette zum Regler, wie `CIVignette.inputIntensity`:
/// positiv dunkelt die Ränder ab, negativ hellt sie auf.
double vignettenStaerke(double vignette) => 2 * vignette;

/// Der Faktor, mit dem die Vignette das lineare Licht im Abstand [r] von
/// der Mitte malnimmt; [r] in halben kurzen Bildseiten. Dieselbe Rechnung
/// wie im Shader, hier für die Tests.
double vignettenFaktor(double r, double vignette) {
  final r2 = r * r;
  final abfall = r2 * (0.2235 + r2 * (0.01083 + r2 * 0.0016));
  return math.exp(-vignettenStaerke(vignette) * abfall);
}

/// Ob einer der Regler gesetzt ist, die Nachbarpixel brauchen.
bool brauchtNachbarn(DevelopAdjustments a) =>
    a.sharpness != 0 ||
    a.noiseReduction > 0 ||
    a.clarity != 0 ||
    a.vignette != 0 ||
    a.dehaze != 0 ||
    a.structure != 0 ||
    a.grain != 0 ||
    a.defringePurple > 0 ||
    a.defringeGreen > 0;

/// Höchste Auslenkung des Korns in sRGB-Werten bei Körnung 1 (#616), wie
/// kornHub in Entwicklungseffekte.swift.
const kornHub = 0.15;
