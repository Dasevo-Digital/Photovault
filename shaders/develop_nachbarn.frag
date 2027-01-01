#version 460 core
#include <flutter/runtime_effect.glsl>

// Die Entwickeln-Regler, die Nachbarpixel brauchen: Schärfe,
// Rauschminderung, Struktur, Klarheit und Vignettierung – dazu am Ende die
// Körnung, die den Ort des Punktes braucht. Je Aufruf EINE Stufe,
// in der Reihenfolge von Core Image (applyNonRawAdjustments in
// macos/Runner/ImageConverter.swift): erst schärfen, dann entrauschen,
// dann Klarheit und Vignette. Jede Stufe bekommt das Ergebnis der
// vorigen und dessen Weichbild (develop_weich.frag) mit dem Radius, den
// sie braucht. Eine Stufe mit Stärke 0 lässt das Bild, wie es ist.
//
// Die Formeln sind an Core Image gemessen, nicht nachgelesen – Apple
// beschreibt die Filter nur in Worten. Herleitung und Abweichungen stehen
// in lib/services/develop_nachbarn.dart.
uniform vec2 uSize;
uniform float uSchaerfe;  // Verstärkung der Helligkeitsdetails
uniform float uRauschen;  // Schwelle der Rauschminderung, 0 = aus
uniform float uKlarheit;  // Stärke der grossen Unschärfemaske
uniform float uVignette;  // Stärke wie CIVignette.inputIntensity
uniform float uClipWarn;  // Beschneidungswarnung, nur Anzeige
uniform float uStruktur;  // Stärke der Struktur (#663), 0 = aus
uniform float uKorn;      // Ausschlag der Körnung in sRGB (#616), 0 = aus
uniform float uKornZelle; // Kante eines Korns in Punkten
uniform float uSaumViolett; // Farbsaum entfernen, violett (#670), 0 = aus
uniform float uSaumGruen;   // Farbsaum entfernen, grün
uniform float uSaumAbstand; // Abstand der Nachbarn in ganzen Punkten

uniform sampler2D uBild;
uniform sampler2D uWeich;

out vec4 fragColor;

vec3 srgbToLinear(vec3 c) {
  return mix(c / 12.92,
             pow((c + 0.055) / 1.055, vec3(2.4)),
             step(vec3(0.04045), c));
}

vec3 linearToSrgb(vec3 c) {
  c = max(c, vec3(0.0));
  return mix(c * 12.92,
             1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055,
             step(vec3(0.0031308), c));
}

float luma(vec3 c) {
  return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// Die Körnung (#616): Wertrauschen aus zwei Lagen. Die Zufallszahl ist
// „hash without sine“ – nur fract und Produkte, damit jede GPU und Core
// Image (Entwicklungseffekte.swift) dieselben Zahlen bekommen.
float kornZufall(vec2 p) {
  vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

float kornWert(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = kornZufall(i);
  float b = kornZufall(i + vec2(1.0, 0.0));
  float c = kornZufall(i + vec2(0.0, 1.0));
  float d = kornZufall(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 uv = pos / uSize;
  vec4 quelle = texture(uBild, uv);
  vec3 x = srgbToLinear(quelle.rgb);
  vec3 weich = srgbToLinear(texture(uWeich, uv).rgb);

  // Farbsaum entfernen (#670): An einer harten Kante (grosser Unterschied
  // der Helligkeit zwischen den Nachbarn im Abstand uSaumAbstand) verliert
  // ein violetter oder grüner Punkt seine Farbe, zur Helligkeit hin. Fern
  // von Kanten bleibt Violett und Grün, wie es ist. In sRGB-Werten, wie
  // Entwicklungseffekte.swift.
  if (uSaumViolett > 0.0 || uSaumGruen > 0.0) {
    vec2 dx = vec2(uSaumAbstand, 0.0) / uSize;
    vec2 dy = vec2(0.0, uSaumAbstand) / uSize;
    float l1 = luma(texture(uBild, uv + dx).rgb);
    float l2 = luma(texture(uBild, uv - dx).rgb);
    float l3 = luma(texture(uBild, uv + dy).rgb);
    float l4 = luma(texture(uBild, uv - dy).rgb);
    float l0 = luma(quelle.rgb);
    float hoch = max(max(max(l1, l2), max(l3, l4)), l0);
    float tief = min(min(min(l1, l2), min(l3, l4)), l0);
    float kante = smoothstep(0.08, 0.3, hoch - tief);
    vec3 s = quelle.rgb;
    float violett = smoothstep(0.02, 0.15, min(s.r, s.b) - s.g);
    float gruen = smoothstep(0.02, 0.15, s.g - max(s.r, s.b));
    float anteil = kante * clamp(uSaumViolett * violett + uSaumGruen * gruen,
                                 0.0, 1.0);
    x = srgbToLinear(mix(s, vec3(l0), anteil));
  }

  // Schärfe (CISharpenLuminance): nur die Helligkeit, damit an Kanten
  // keine Farbsäume entstehen.
  if (uSchaerfe != 0.0) {
    x += vec3(uSchaerfe * (luma(x) - luma(weich)));
  }

  // Rauschminderung (CINoiseReduction): Was unter der Schwelle liegt,
  // gilt als Rauschen und wird geglättet; was darüber liegt, ist eine
  // Kante und wird mit 0,4 nachgeschärft wie bei Core Image.
  if (uRauschen > 0.0) {
    vec3 detail = x - weich;
    float rauschen = 1.0 - smoothstep(0.7 * uRauschen, 1.3 * uRauschen,
                                      abs(luma(detail)));
    x += detail * (-rauschen + (1.0 - rauschen) * 0.4);
  }

  // Struktur (#663): feiner Kontrast der Helligkeit mit einem Radius
  // zwischen Schärfe und Klarheit, gemessen in sRGB-Werten – im linearen
  // Licht wirkte er fast nur in den Lichtern. Harte Kanten werden
  // gedämpft (d / (1 + 4|d|)), damit Struktur die Fläche betont und keine
  // Säume zieht. Dieselbe Rechnung in Entwicklungseffekte.swift.
  if (uStruktur != 0.0) {
    vec3 xs = linearToSrgb(clamp(x, 0.0, 1.0));
    float d = luma(xs) - luma(texture(uWeich, uv).rgb);
    d = d / (1.0 + 4.0 * abs(d));
    x = srgbToLinear(clamp(xs + vec3(uStruktur * d), 0.0, 1.0));
  }

  // Klarheit (CIUnsharpMask mit grossem Radius): positiv hebt, negativ
  // senkt den Kontrast über grössere Flächen.
  if (uKlarheit != 0.0) {
    x += uKlarheit * (x - weich);
  }

  // Vignettierung (CIVignette): Faktor auf das lineare Licht, abhängig
  // vom Abstand zur Mitte in halben kurzen Seiten. Positiv dunkelt ab,
  // negativ hellt auf.
  if (uVignette != 0.0) {
    float r = length(pos - 0.5 * uSize) / (0.5 * min(uSize.x, uSize.y));
    float r2 = r * r;
    float abfall = r2 * (0.2235 + r2 * (0.01083 + r2 * 0.0016));
    x *= exp(-uVignette * abfall);
  }

  vec3 srgb = linearToSrgb(clamp(x, 0.0, 1.0));

  // Körnung (#616) als letzter Schritt, in sRGB-Werten und für alle drei
  // Kanäle gleich (Korn ohne Farbe). Am stärksten in den Mitteltönen, in
  // Schatten und Lichtern ein Viertel davon. Unter einem Punkt je Korn
  // wird der Ausschlag kleiner, wie beim Verkleinern eines Filmscans.
  if (uKorn != 0.0) {
    vec2 p = pos / uKornZelle;
    float n = 0.65 * kornWert(p) + 0.35 * kornWert(p * 2.0 + vec2(17.0, 31.0));
    n = 2.0 * n - 1.0;
    float y = luma(srgb);
    float gewicht = 0.25 + 3.0 * y * (1.0 - y);
    srgb = clamp(srgb + vec3(uKorn * min(uKornZelle, 1.0) * gewicht * n),
                 0.0, 1.0);
  }

  // Wie in develop_adjustments.frag, aber hier ganz am Ende: Beurteilt
  // wird, was tatsächlich herauskommt.
  if (uClipWarn > 0.5) {
    float hoch = max(max(srgb.r, srgb.g), srgb.b);
    float tief = min(min(srgb.r, srgb.g), srgb.b);
    if (hoch >= 0.996) {
      srgb = vec3(1.0, 0.0, 0.0);
    } else if (tief <= 0.004) {
      srgb = vec3(0.0, 0.35, 1.0);
    }
  }

  fragColor = vec4(srgb, quelle.a);
}
