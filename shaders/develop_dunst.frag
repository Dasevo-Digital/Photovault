#version 460 core
#include <flutter/runtime_effect.glsl>

// Dunst entfernen (#663): die Dunkelkanal-Schätzung, angewandt mit der
// Karte aus packages/kern/lib/services/dunstkarte.dart. Die Karte trägt die
// Beiwerte a und b des Führungsfilters in kleiner Auflösung; die
// Durchlässigkeit t = a·G + b entsteht erst hier mit der Helligkeit G des
// vollen Bildes, damit sie an Kanten nicht verschmiert. Dieselbe Rechnung
// steht in macos/Runner/Entwicklungseffekte.swift und im Browser
// (packages/server/web/entwickeln.js).
uniform vec2 uSize;
uniform vec3 uLicht;  // Dunstlicht A, linear
uniform float uDunst; // -1..1: positiv entfernen, negativ Nebel

uniform sampler2D uBild;
uniform sampler2D uKarteA; // a als 16 Bit: R oben, G unten
uniform sampler2D uKarteB; // b ebenso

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

// Die Umkehrung von kodiereDunstwert: 16 Bit auf -8..8.
float beiwert(vec4 t) {
  return (t.r * 255.0 * 256.0 + t.g * 255.0) / 65535.0 * 16.0 - 8.0;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 quelle = texture(uBild, uv);
  vec3 x = srgbToLinear(quelle.rgb);
  float g = dot(quelle.rgb, vec3(0.2126, 0.7152, 0.0722));
  float t = clamp(beiwert(texture(uKarteA, uv)) * g +
                  beiwert(texture(uKarteB, uv)), 0.0, 1.0);
  if (uDunst > 0.0) {
    // J = (I - A) / t + A, mit dem Regler als Anteil des geschätzten
    // Dunstes und einer unteren Grenze gegen verstärktes Rauschen.
    float ts = max(1.0 - uDunst * (1.0 - t), 0.1);
    x = (x - uLicht) / ts + uLicht;
  } else {
    // Nebel: zum Dunstlicht hin, in der Ferne (kleines t) stärker.
    float h = -uDunst * (0.3 + 0.6 * (1.0 - t));
    x = mix(x, uLicht, h);
  }
  fragColor = vec4(linearToSrgb(clamp(x, 0.0, 1.0)), quelle.a);
}
