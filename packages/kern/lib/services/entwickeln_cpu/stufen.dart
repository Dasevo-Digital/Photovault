/// Die Stufen der Entwicklung auf dem Prozessor (#793) – je eine für
/// jeden Shader des Shader-Wegs, Zeile für Zeile nachgerechnet:
///
/// | Stufe | Shader |
/// |---|---|
/// | [Entwickelnstufe] | develop_adjustments.frag (samt Objektiv) |
/// | [Verzerrungsstufe] | develop_adjustments.frag, nur das Objektiv |
/// | [WeichWaagerecht], [WeichSenkrecht] | develop_weich.frag |
/// | [Nachbarstufe] | develop_nachbarn.frag |
/// | [Dunststufe] | develop_dunst.frag |
/// | [Maskenmischung] | develop_maske.frag |
/// | [Verkleinerung] | `drawImageRect` mit `FilterQuality.low` |
/// | [Zuschnittstufe] | `schneideAufDerGpu` |
///
/// Maßgeblich ist der Shader-Weg von Linux, Windows und der Handy-App
/// (Paket zierbild); was die Shader rechnen, steht dort. Hier steht nur,
/// wo und warum die Rechnung anders aussieht. Der Abgleich mit dem Shader
/// steht in test/entwickeln_cpu_abgleich_test.dart.
///
/// Jede Stufe rechnet auf [Bildpuffer]n mit acht Bit je Kanal – wie die
/// Zwischenbilder des Shader-Wegs. Innerhalb einer Stufe rechnet sie mit
/// Fliesskomma.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'bildpuffer.dart';
import 'farbwerte.dart';
import 'rechenkreis.dart';

// --- Entwickeln-Shader ------------------------------------------------------

/// Belichtung, Weißabgleich, Kontrast, Schatten, Lichter, Tonwertkurve
/// und Farbwürfel – develop_adjustments.frag, an Ort und Stelle.
///
/// Kurve und Würfel sind dieselben gepackten Texturen mit acht Bit wie im
/// Shader (`packCurveLutForTexture`, `packColorCubeForTexture`) und werden
/// gemittelt wie dort: die Kurve zwischen zwei Stützstellen, der Würfel
/// in Rot und Grün wie die Textur, in Blau zwischen zwei Scheiben.
class Entwickelnstufe extends Teilaufgabe {
  const Entwickelnstufe(
    this.bild, {
    required this.belichtung,
    this.weiss,
    this.kontrast = 0,
    this.schatten = 0,
    this.lichter = 0,
    this.kurve,
    this.wuerfel,
    this.wuerfelKante = 0,
    this.quelle,
    this.abbildung,
  });

  final Bildpuffer bild;

  /// Mit [abbildung] das Bild vor dem Objektiv (#792), gleich gross wie
  /// [bild], das dann nur Ziel ist: Jeder Punkt holt seine Farbe über die
  /// Abbildung aus [quelle] und rechnet ohne Runden weiter – wie der
  /// Shader, der das Objektiv im selben Durchgang nimmt. Ein eigener
  /// Schritt davor ([Verzerrungsstufe]) legte das entzerrte Bild in Bytes
  /// ab, und Belichtung und Kontrast verstärkten dieses Runden.
  final Bildpuffer? quelle;
  final Objektivabbildung? abbildung;

  /// `pow(2, EV)`.
  final double belichtung;

  /// Die Faktoren des Weißabgleichs je Kanal, `null` ohne.
  final Float64List? weiss;
  final double kontrast;
  final double schatten;
  final double lichter;

  /// 256 × 4 Bytes, `null` ohne Kurve.
  final Uint8List? kurve;

  /// (n·n) × n × 4 Bytes, `null` ohne Mischer und Farbtabelle.
  final Uint8List? wuerfel;
  final int wuerfelKante;

  @override
  void rechne(int von, int bis) {
    final d = bild.bytes;
    final lin = linearAusByte;
    final w = weiss;
    final wr = w?[0] ?? 1, wg = w?[1] ?? 1, wb = w?[2] ?? 1;
    final k = 1 + kontrast;
    final mitSchatten = schatten.abs() > 0.001;
    final mitLichtern = lichter.abs() > 0.001;
    final kv = kurve, wv = wuerfel;
    final ab = abbildung, q = quelle;
    final aus = Float64List(7);
    final breite = bild.breite;
    final ende = bis * breite * 3;
    for (var i = von * breite * 3; i < ende; i += 3) {
      double r, g, b;
      if (ab != null && q != null) {
        final punkt = i ~/ 3;
        aus[6] = 1;
        ab.quelle(punkt % breite + 0.5, punkt ~/ breite + 0.5, aus);
        final f = aus[6] * belichtung;
        r = linearAus(_abgetastet(q, aus[0], aus[1], 0) / 255) * f;
        g = linearAus(_abgetastet(q, aus[2], aus[3], 1) / 255) * f;
        b = linearAus(_abgetastet(q, aus[4], aus[5], 2) / 255) * f;
      } else {
        r = lin[d[i]] * belichtung;
        g = lin[d[i + 1]] * belichtung;
        b = lin[d[i + 2]] * belichtung;
      }
      if (w != null) {
        r *= wr;
        g *= wg;
        b *= wb;
      }
      r = (r - 0.5) * k + 0.5;
      g = (g - 0.5) * k + 0.5;
      b = (b - 0.5) * k + 0.5;
      if (mitSchatten) {
        final l = _luma01(r, g, b);
        final z = schatten * 0.35 * (1 - glatt(0, 0.6, l));
        r += z;
        g += z;
        b += z;
      }
      if (mitLichtern) {
        final l = _luma01(r, g, b);
        final z = lichter * 0.35 * glatt(0.4, 1.0, l);
        r += z;
        g += z;
        b += z;
      }
      if (kv == null && wv == null) {
        d[i] = byteAusLinear(r);
        d[i + 1] = byteAusLinear(g);
        d[i + 2] = byteAusLinear(b);
        continue;
      }
      var sr = srgbAus(r), sg = srgbAus(g), sb = srgbAus(b);
      if (kv != null) {
        sr = _kurve(kv, sr, 0);
        sg = _kurve(kv, sg, 1);
        sb = _kurve(kv, sb, 2);
      }
      if (wv != null) {
        _farbwuerfel(wv, wuerfelKante, sr, sg, sb, _w);
        sr = _w[0];
        sg = _w[1];
        sb = _w[2];
      }
      d[i] = byteAusSrgb(sr);
      d[i + 1] = byteAusSrgb(sg);
      d[i + 2] = byteAusSrgb(sb);
    }
  }
}

final _w = Float64List(3);

double _luma01(double r, double g, double b) =>
    lumaR * r.clamp(0.0, 1.0) +
    lumaG * g.clamp(0.0, 1.0) +
    lumaB * b.clamp(0.0, 1.0);

/// Die Kurve an [s] für den Kanal [kanal] – `tonwertkurve()` im Shader:
/// die Textur bei `s · 255` in Punkten, zwischen zwei Stützstellen
/// gemittelt.
double _kurve(Uint8List kurve, double s, int kanal) {
  final x = s * 255;
  final i = x.toInt();
  final f = x - i;
  final j = i < 255 ? i + 1 : 255;
  final a = kurve[4 * i + kanal], b = kurve[4 * j + kanal];
  return (a + (b - a) * f) / 255;
}

/// `farbwuerfel()` im Shader, Ergebnis nach [aus].
void _farbwuerfel(
  Uint8List w,
  int n,
  double r,
  double g,
  double b,
  Float64List aus,
) {
  final rr = r.clamp(0.0, 1.0), gg = g.clamp(0.0, 1.0);
  final bf = b.clamp(0.0, 1.0) * (n - 1);
  final unten = bf.floor();
  final oben = math.min(unten + 1, n - 1);
  final t = bf - unten;
  final breite = n * n;
  // In Rot und Grün mittelt die Textur: Punkt (x, y) liegt bei
  // `scheibe · n + r · (n − 1)` und `g · (n − 1)`.
  final xr = rr * (n - 1), yg = gg * (n - 1);
  final xi = xr.toInt(), yi = yg.toInt();
  final fx = xr - xi, fy = yg - yi;
  final y1 = yi < n - 1 ? yi + 1 : yi;
  final u0 = unten * n + xi, o0 = oben * n + xi;
  final u1 = math.min(u0 + 1, breite - 1), o1 = math.min(o0 + 1, breite - 1);
  final z0 = yi * breite, z1 = y1 * breite;
  for (var k = 0; k < 3; k++) {
    final a = _scheibe(w, z0, z1, u0, u1, fx, fy, k);
    aus[k] = a + (_scheibe(w, z0, z1, o0, o1, fx, fy, k) - a) * t;
  }
}

/// Eine Blau-Scheibe des Würfels, bilinear wie die Textur.
double _scheibe(
  Uint8List w,
  int z0,
  int z1,
  int x0,
  int x1,
  double fx,
  double fy,
  int k,
) {
  final a = w[(z0 + x0) * 4 + k], b = w[(z0 + x1) * 4 + k];
  final c = w[(z1 + x0) * 4 + k], d = w[(z1 + x1) * 4 + k];
  final o = a + (b - a) * fx;
  final u = c + (d - c) * fx;
  return (o + (u - o) * fy) / 255;
}

/// Die Faktoren des Weißabgleichs – `whiteBalanceGain()` im Shader.
Float64List weissabgleichGewichte(double kelvin, double tint) {
  final t = kelvin.clamp(2000.0, 21125.0) / 6500;
  return Float64List.fromList([
    math.pow(t, 0.55).toDouble(),
    1 - tint.clamp(-100.0, 100.0) / 400,
    math.pow(1 / t, 0.55).toDouble(),
  ]);
}

// --- Weichzeichner ----------------------------------------------------------

/// Die Stützstellen des Weichzeichners aus develop_weich.frag.
///
/// Der Shader nimmt höchstens 32 Stützstellen je Seite; ab σ ≈ 10,7
/// rücken sie auf `3σ / 32` auseinander und liegen zwischen den Punkten.
/// Dort mittelt die Textur zwei Nachbarn **in sRGB**, erst danach rechnet
/// der Shader ins lineare Licht. Hier ebenso – eine Mittelung im linearen
/// Licht wäre billiger, wich aber an harten Kanten um bis zu fünf Stufen
/// ab (im Abgleich gemessen, an Karos mit 12 Punkten Kante).
///
/// Bei ganzen Abständen ([ganz]) ist beides dasselbe; dann rechnen die
/// Durchgänge mit einem festen Kern im linearen Licht, eine
/// Vektoroperation je Stützstelle.
class Weichkern {
  Weichkern._(
    this.versatz,
    this.gewicht,
    this.rand,
    this.ganz,
    this.stelle,
    this.anteil,
  );

  factory Weichkern(double sigma) {
    // Wie im Shader mit einfacher Genauigkeit: Die Zahl der Stützstellen
    // hängt an `ceil`.
    final s = f32(sigma);
    final schritt = math.max(1.0, f32(f32(3 * s) / 32));
    final reichweite = f32(f32(3 * s) / schritt).ceil();
    final nenner = f32(2 * s * s);
    // Die Mitte, dann je Stützstelle vor und zurück: der linke der beiden
    // Nachbarn und der Anteil des rechten.
    final stellen = <int>[0], anteile = <double>[0], gewichte = <double>[1];
    var summe = 1.0;
    for (var i = 1; i <= 32 && i <= reichweite; i++) {
      final d = f32(i * schritt);
      final g = math.exp(-(d * d) / nenner);
      for (final p in [d, -d]) {
        final o = p.floor();
        stellen.add(o);
        anteile.add(p - o);
        gewichte.add(g);
      }
      summe += 2 * g;
    }
    final ganz = anteile.every((f) => f == 0);
    final rand = stellen.map((o) => o.abs() + 1).reduce(math.max);
    // Für den schnellen Weg: das Gewicht je ganzen Versatz.
    final je = <int, double>{};
    for (var k = 0; k < stellen.length; k++) {
      je[stellen[k]] = (je[stellen[k]] ?? 0) + gewichte[k] / summe;
    }
    final versatz = je.keys.toList()..sort();
    return Weichkern._(
        Int32List.fromList(versatz),
        Float32List.fromList([for (final o in versatz) je[o]!]),
        rand,
        ganz,
        Int32List.fromList(stellen),
        Float64List.fromList(anteile),
      )
      .._gewichtJeStelle = Float64List.fromList([
        for (final g in gewichte) g / summe,
      ]);
  }

  /// Nur bei [ganz]: die ganzen Versätze und ihre Gewichte.
  final Int32List versatz;
  final Float32List gewicht;

  /// So viele Punkte Rand braucht eine Zeile.
  final int rand;

  /// Ob alle Stützstellen auf Punkten liegen (σ bis ≈ 10,7).
  final bool ganz;

  /// Je Stützstelle der linke Nachbar (Versatz zur Mitte) …
  final Int32List stelle;

  /// … der Anteil des rechten …
  final Float64List anteil;

  /// … und das Gewicht.
  Float64List get gewichtJeStelle => _gewichtJeStelle;
  late final Float64List _gewichtJeStelle;
}

/// sRGB als Byte mit 16 Zwischenstufen → lineares Licht: für die Werte,
/// die die Textur zwischen zwei Punkten mittelt. Der Fehler bleibt unter
/// einem Dreissigstel einer Stufe.
final Float64List _linearSechzehntel = Float64List.fromList([
  for (var i = 0; i <= 255 * 16; i++) srgbZuLinear(i / (255 * 16)),
]);

/// Der waagerechte Durchgang: [quelle] → [ziel], je Zeile.
class WeichWaagerecht extends Teilaufgabe {
  const WeichWaagerecht(this.quelle, this.ziel, this.kern);

  final Bildpuffer quelle;
  final Bildpuffer ziel;
  final Weichkern kern;

  @override
  void rechne(int von, int bis) =>
      kern.ganz ? _linear(von, bis) : _zwischen(von, bis);

  void _linear(int von, int bis) {
    final q = quelle.bytes, z = ziel.bytes;
    final b = quelle.breite, rand = kern.rand;
    final n = kern.versatz.length;
    final versatz = kern.versatz;
    final gew = Float32x4List(n);
    for (var k = 0; k < n; k++) {
      gew[k] = Float32x4.splat(kern.gewicht[k]);
    }
    final lin = linearAusByte;
    final zeile = Float32x4List(b + 2 * rand);
    for (var y = von; y < bis; y++) {
      final o = y * b * 3;
      for (var x = 0; x < b; x++) {
        final i = o + 3 * x;
        zeile[rand + x] = Float32x4(lin[q[i]], lin[q[i + 1]], lin[q[i + 2]], 0);
      }
      // Am Rand geht der letzte Punkt weiter, wie `clamp` im Shader.
      final links = zeile[rand], rechts = zeile[rand + b - 1];
      for (var x = 0; x < rand; x++) {
        zeile[x] = links;
        zeile[rand + b + x] = rechts;
      }
      for (var x = 0; x < b; x++) {
        var summe = Float32x4.zero();
        final m = rand + x;
        for (var k = 0; k < n; k++) {
          summe += zeile[m + versatz[k]] * gew[k];
        }
        final i = o + 3 * x;
        z[i] = byteAusLinear(summe.x);
        z[i + 1] = byteAusLinear(summe.y);
        z[i + 2] = byteAusLinear(summe.z);
      }
    }
  }

  void _zwischen(int von, int bis) {
    final q = quelle.bytes, z = ziel.bytes;
    final b = quelle.breite, rand = kern.rand;
    final n = kern.stelle.length;
    final stelle = kern.stelle, anteil = kern.anteil;
    final gew = kern.gewichtJeStelle;
    final lin = _linearSechzehntel;
    // Je Kanal eine Zeile mit Rand, in Sechzehnteln einer Stufe.
    final breit = b + 2 * rand;
    final zeile = [Int32List(breit), Int32List(breit), Int32List(breit)];
    // Anteile in Sechzehnteln: (a · (16 − f16) + b · f16) ist der Wert in
    // Sechzehnteln, genau wie a + (b − a) · f auf 1/16 gerundet.
    final f16 = Float64List.fromList([for (final f in anteil) 16 * f]);
    for (var y = von; y < bis; y++) {
      final o = y * b * 3;
      for (var k = 0; k < 3; k++) {
        final zk = zeile[k];
        for (var x = 0; x < b; x++) {
          zk[rand + x] = q[o + 3 * x + k];
        }
        final links = zk[rand], rechts = zk[rand + b - 1];
        for (var x = 0; x < rand; x++) {
          zk[x] = links;
          zk[rand + b + x] = rechts;
        }
        for (var x = 0; x < b; x++) {
          var summe = 0.0;
          final m = rand + x;
          for (var t = 0; t < n; t++) {
            final j = m + stelle[t];
            final a = zk[j];
            final wert = a * 16 + (zk[j + 1] - a) * f16[t];
            summe += gew[t] * lin[(wert + 0.5).toInt()];
          }
          z[o + 3 * x + k] = byteAusLinear(summe);
        }
      }
    }
  }
}

/// Der senkrechte Durchgang an Ort und Stelle, in Spaltenstreifen von
/// [streifen] Punkten: Jeder Helfer holt seinen Streifen erst ganz
/// heraus und schreibt ihn dann zurück, so stören sich die Helfer nicht,
/// und gelesen wird Zeile für Zeile statt quer durch den Speicher.
class WeichSenkrecht extends Teilaufgabe {
  const WeichSenkrecht(this.bild, this.kern, {this.streifen = 32});

  final Bildpuffer bild;
  final Weichkern kern;
  final int streifen;

  /// Wie viele Streifen das Bild hat – die Teile für [Rechenkreis.verteile].
  int get teile => (bild.breite + streifen - 1) ~/ streifen;

  @override
  void rechne(int von, int bis) =>
      kern.ganz ? _linear(von, bis) : _zwischen(von, bis);

  void _linear(int von, int bis) {
    final d = bild.bytes;
    final b = bild.breite, h = bild.hoehe, rand = kern.rand;
    final n = kern.versatz.length;
    final versatz = kern.versatz;
    final gew = Float32x4List(n);
    for (var k = 0; k < n; k++) {
      gew[k] = Float32x4.splat(kern.gewicht[k]);
    }
    final lin = linearAusByte;
    final spalte = Float32x4List((h + 2 * rand) * streifen);
    final summe = Float32x4List(streifen);
    for (var s = von; s < bis; s++) {
      final x0 = s * streifen;
      final sb = math.min(streifen, b - x0);
      for (var y = 0; y < h; y++) {
        final zeile = (rand + y) * streifen;
        final o = (y * b + x0) * 3;
        for (var x = 0; x < sb; x++) {
          final i = o + 3 * x;
          spalte[zeile + x] = Float32x4(
            lin[d[i]],
            lin[d[i + 1]],
            lin[d[i + 2]],
            0,
          );
        }
      }
      for (var r = 0; r < rand; r++) {
        for (var x = 0; x < sb; x++) {
          spalte[r * streifen + x] = spalte[rand * streifen + x];
          spalte[(rand + h + r) * streifen + x] =
              spalte[(rand + h - 1) * streifen + x];
        }
      }
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < sb; x++) {
          summe[x] = Float32x4.zero();
        }
        for (var k = 0; k < n; k++) {
          final zeile = (rand + y + versatz[k]) * streifen;
          final g = gew[k];
          for (var x = 0; x < sb; x++) {
            summe[x] += spalte[zeile + x] * g;
          }
        }
        final o = (y * b + x0) * 3;
        for (var x = 0; x < sb; x++) {
          final v = summe[x];
          final i = o + 3 * x;
          d[i] = byteAusLinear(v.x);
          d[i + 1] = byteAusLinear(v.y);
          d[i + 2] = byteAusLinear(v.z);
        }
      }
    }
  }

  void _zwischen(int von, int bis) {
    final d = bild.bytes;
    final b = bild.breite, h = bild.hoehe, rand = kern.rand;
    final n = kern.stelle.length;
    final stelle = kern.stelle;
    final gew = kern.gewichtJeStelle;
    final f16 = Float64List.fromList([for (final f in kern.anteil) 16 * f]);
    final lin = _linearSechzehntel;
    // Der Streifen mit Rand oben und unten, die Kanäle nebeneinander.
    final breit = streifen * 3;
    final spalte = Int32List((h + 2 * rand) * breit);
    final summe = Float64List(breit);
    for (var s = von; s < bis; s++) {
      final x0 = s * streifen;
      final sb = math.min(streifen, b - x0) * 3;
      for (var y = 0; y < h; y++) {
        final zeile = (rand + y) * breit;
        final o = (y * b + x0) * 3;
        for (var x = 0; x < sb; x++) {
          spalte[zeile + x] = d[o + x];
        }
      }
      for (var r = 0; r < rand; r++) {
        for (var x = 0; x < sb; x++) {
          spalte[r * breit + x] = spalte[rand * breit + x];
          spalte[(rand + h + r) * breit + x] =
              spalte[(rand + h - 1) * breit + x];
        }
      }
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < sb; x++) {
          summe[x] = 0;
        }
        for (var t = 0; t < n; t++) {
          final oben = (rand + y + stelle[t]) * breit;
          final unten = oben + breit;
          final g = gew[t], f = f16[t];
          for (var x = 0; x < sb; x++) {
            final a = spalte[oben + x];
            final wert = a * 16 + (spalte[unten + x] - a) * f;
            summe[x] += g * lin[(wert + 0.5).toInt()];
          }
        }
        final o = (y * b + x0) * 3;
        for (var x = 0; x < sb; x++) {
          d[o + x] = byteAusLinear(summe[x]);
        }
      }
    }
  }
}

// --- Nachbarpixel-Stufe -------------------------------------------------------

/// Farbsaum, Schärfe, Rauschminderung, Struktur, Klarheit, Vignettierung
/// und Körnung – develop_nachbarn.frag. Wie dort rechnet ein Aufruf, was
/// gesetzt ist; der Weg über die Stufen entscheidet, was zusammen läuft.
///
/// [ziel] darf [bild] sein, ausser beim Farbsaum: Der liest Nachbarn.
class Nachbarstufe extends Teilaufgabe {
  const Nachbarstufe(
    this.bild,
    this.weich,
    this.ziel, {
    this.schaerfe = 0,
    this.rauschen = 0,
    this.klarheit = 0,
    this.vignette = 0,
    this.struktur = 0,
    this.korn = 0,
    this.kornZelle = 1,
    this.saumViolett = 0,
    this.saumGruen = 0,
    this.saumAbstand = 1,
  });

  final Bildpuffer bild;
  final Bildpuffer weich;
  final Bildpuffer ziel;
  final double schaerfe;
  final double rauschen;
  final double klarheit;
  final double vignette;
  final double struktur;
  final double korn;
  final double kornZelle;
  final double saumViolett;
  final double saumGruen;
  final int saumAbstand;

  @override
  void rechne(int von, int bis) {
    final q = bild.bytes, wq = weich.bytes, z = ziel.bytes;
    final b = bild.breite, h = bild.hoehe;
    final lin = linearAusByte;
    final mitSaum = saumViolett > 0 || saumGruen > 0;
    final mx = 0.5 * b, my = 0.5 * h;
    final halbKurz = 0.5 * math.min(b, h);
    final korn32 = _Korn(f32(kornZelle));
    final kornFaktor = korn * math.min(kornZelle, 1.0);
    for (var y = von; y < bis; y++) {
      final py = y + 0.5;
      for (var x = 0; x < b; x++) {
        final i = (y * b + x) * 3;
        final q0 = q[i], q1 = q[i + 1], q2 = q[i + 2];
        var r = lin[q0], g = lin[q1], bl = lin[q2];
        final wr = lin[wq[i]], wg = lin[wq[i + 1]], wb = lin[wq[i + 2]];

        if (mitSaum) {
          final l1 = _lumaBei(q, b, h, x + saumAbstand, y);
          final l2 = _lumaBei(q, b, h, x - saumAbstand, y);
          final l3 = _lumaBei(q, b, h, x, y + saumAbstand);
          final l4 = _lumaBei(q, b, h, x, y - saumAbstand);
          final sr = q0 / 255, sg = q1 / 255, sb = q2 / 255;
          final l0 = lumaR * sr + lumaG * sg + lumaB * sb;
          final hoch = math.max(
            math.max(math.max(l1, l2), math.max(l3, l4)),
            l0,
          );
          final tief = math.min(
            math.min(math.min(l1, l2), math.min(l3, l4)),
            l0,
          );
          final kante = glatt(0.08, 0.3, hoch - tief);
          final violett = glatt(0.02, 0.15, math.min(sr, sb) - sg);
          final gruen = glatt(0.02, 0.15, sg - math.max(sr, sb));
          final anteil =
              kante *
              (saumViolett * violett + saumGruen * gruen).clamp(0.0, 1.0);
          r = _linearRoh(sr + (l0 - sr) * anteil);
          g = _linearRoh(sg + (l0 - sg) * anteil);
          bl = _linearRoh(sb + (l0 - sb) * anteil);
        }

        if (schaerfe != 0) {
          final d =
              schaerfe *
              (lumaR * (r - wr) + lumaG * (g - wg) + lumaB * (bl - wb));
          r += d;
          g += d;
          bl += d;
        }

        if (rauschen > 0) {
          final dr = r - wr, dg = g - wg, db = bl - wb;
          final l = (lumaR * dr + lumaG * dg + lumaB * db).abs();
          final w = 1 - glatt(0.7 * rauschen, 1.3 * rauschen, l);
          final f = -w + (1 - w) * 0.4;
          r += dr * f;
          g += dg * f;
          bl += db * f;
        }

        if (struktur != 0) {
          final xr = srgbAus(r), xg = srgbAus(g), xb = srgbAus(bl);
          var d =
              lumaR * xr +
              lumaG * xg +
              lumaB * xb -
              (lumaR * wq[i] + lumaG * wq[i + 1] + lumaB * wq[i + 2]) / 255;
          d = d / (1 + 4 * d.abs());
          r = linearAus(xr + struktur * d);
          g = linearAus(xg + struktur * d);
          bl = linearAus(xb + struktur * d);
        }

        if (klarheit != 0) {
          r += klarheit * (r - wr);
          g += klarheit * (g - wg);
          bl += klarheit * (bl - wb);
        }

        if (vignette != 0) {
          final dx = x + 0.5 - mx, dy = py - my;
          final rr = math.sqrt(dx * dx + dy * dy) / halbKurz;
          final r2 = rr * rr;
          final abfall = r2 * (0.2235 + r2 * (0.01083 + r2 * 0.0016));
          final f = math.exp(-vignette * abfall);
          r *= f;
          g *= f;
          bl *= f;
        }

        if (korn == 0) {
          z[i] = byteAusLinear(r);
          z[i + 1] = byteAusLinear(g);
          z[i + 2] = byteAusLinear(bl);
          continue;
        }
        final sr = srgbAus(r), sg = srgbAus(g), sb = srgbAus(bl);
        final n = 2 * korn32.wert(x + 0.5, py) - 1;
        final l = lumaR * sr + lumaG * sg + lumaB * sb;
        final zu = kornFaktor * (0.25 + 3 * l * (1 - l)) * n;
        z[i] = byteAusSrgb(sr + zu);
        z[i + 1] = byteAusSrgb(sg + zu);
        z[i + 2] = byteAusSrgb(sb + zu);
      }
    }
  }
}

/// Die Helligkeit (sRGB) des Punktes ([x], [y]), am Rand fortgesetzt wie
/// die Textur.
double _lumaBei(Uint8List q, int b, int h, int x, int y) {
  final j = (y.clamp(0, h - 1) * b + x.clamp(0, b - 1)) * 3;
  return (lumaR * q[j] + lumaG * q[j + 1] + lumaB * q[j + 2]) / 255;
}

/// `srgbToLinear` eines Werts, der in 0..1 liegt – im Shader ohne
/// Begrenzung, aber die Mischung beim Farbsaum bleibt innerhalb.
double _linearRoh(double s) => linearAus(s);

/// Das Filmkorn (#616) aus develop_nachbarn.frag: `kornZufall` und
/// `kornWert` mit einfacher Genauigkeit wie auf der GPU – die Zufallszahl
/// („hash without sine“) hängt am letzten Bit, in doppelter Genauigkeit
/// käme ein anderes Muster heraus.
///
/// Die vier Ecken einer Zelle gelten für alle Punkte darin; ein Korn ist
/// bei 45 Megapixeln gut fünf Punkte breit. Deshalb bleibt die letzte
/// Zelle je Lage stehen.
class _Korn {
  _Korn(this.zelle);

  final double zelle;
  final _ecken = [_Ecken(), _Ecken()];

  /// `0,65 · kornWert(p) + 0,35 · kornWert(2p + (17, 31))` an der Stelle
  /// ([px], [py]) in Punkten.
  double wert(double px, double py) {
    final ux = f32(px / zelle), uy = f32(py / zelle);
    final a = _wert(_ecken[0], ux, uy);
    final b = _wert(_ecken[1], f32(f32(ux * 2) + 17), f32(f32(uy * 2) + 31));
    return 0.65 * a + 0.35 * b;
  }

  static double _wert(_Ecken e, double px, double py) {
    final ix = px.floorToDouble(), iy = py.floorToDouble();
    if (ix != e.x || iy != e.y) {
      e
        ..x = ix
        ..y = iy
        ..a = _zufall(ix, iy)
        ..b = _zufall(f32(ix + 1), iy)
        ..c = _zufall(ix, f32(iy + 1))
        ..d = _zufall(f32(ix + 1), f32(iy + 1));
    }
    final fx = f32(px - ix), fy = f32(py - iy);
    final ux = f32(f32(fx * fx) * f32(3 - f32(2 * fx)));
    final uy = f32(f32(fy * fy) * f32(3 - f32(2 * fy)));
    final o = e.a + (e.b - e.a) * ux;
    final u = e.c + (e.d - e.c) * ux;
    return o + (u - o) * uy;
  }

  /// Die Zahlen aus dem Shader, wie die GPU sie hält.
  static final _k = f32(0.1031), _c = f32(33.33);

  static double _fract(double v) => f32(v - v.floorToDouble());

  /// `kornZufall` – jeder Schritt auf einfache Genauigkeit gerundet.
  static double _zufall(double px, double py) {
    var x = _fract(f32(px * _k));
    var y = _fract(f32(py * _k));
    var z = x;
    // p3 += dot(p3, p3.yzx + 33.33)
    final d = f32(
      f32(f32(x * f32(y + _c)) + f32(y * f32(z + _c))) + f32(z * f32(x + _c)),
    );
    x = f32(x + d);
    y = f32(y + d);
    z = f32(z + d);
    return _fract(f32(f32(x + y) * z));
  }
}

class _Ecken {
  double x = double.nan, y = double.nan;
  double a = 0, b = 0, c = 0, d = 0;
}

// --- Dunst -------------------------------------------------------------------

/// Dunst entfernen oder Nebel (#663) mit der Karte aus `dunstkarte.dart` –
/// develop_dunst.frag, an Ort und Stelle. [a] und [b] sind die Beiwerte
/// der Karte ([kb] × [kh]), schon aus den 16 Bit zurückgerechnet; die
/// Textur mittelt sie bilinear, hier ebenso.
class Dunststufe extends Teilaufgabe {
  const Dunststufe(
    this.bild, {
    required this.licht,
    required this.staerke,
    required this.a,
    required this.b,
    required this.kb,
    required this.kh,
  });

  final Bildpuffer bild;
  final Float64List licht;
  final double staerke;
  final Float32List a;
  final Float32List b;
  final int kb;
  final int kh;

  @override
  void rechne(int von, int bis) {
    final d = bild.bytes;
    final w = bild.breite, h = bild.hoehe;
    final lin = linearAusByte;
    final lr = licht[0], lg = licht[1], lb = licht[2];
    for (var y = von; y < bis; y++) {
      final v = (y + 0.5) / h * kh - 0.5;
      final y0 = v.floor();
      final fy = v - y0;
      final ya = y0.clamp(0, kh - 1) * kb, yb = (y0 + 1).clamp(0, kh - 1) * kb;
      for (var x = 0; x < w; x++) {
        final u = (x + 0.5) / w * kb - 0.5;
        final x0 = u.floor();
        final fx = u - x0;
        final xa = x0.clamp(0, kb - 1), xb = (x0 + 1).clamp(0, kb - 1);
        final i = (y * w + x) * 3;
        final g = (lumaR * d[i] + lumaG * d[i + 1] + lumaB * d[i + 2]) / 255;
        final ka = _bilinear(a, ya, yb, xa, xb, fx, fy);
        final kb2 = _bilinear(b, ya, yb, xa, xb, fx, fy);
        final t = (ka * g + kb2).clamp(0.0, 1.0);
        var r = lin[d[i]], gg = lin[d[i + 1]], bb = lin[d[i + 2]];
        if (staerke > 0) {
          final ts = math.max(1 - staerke * (1 - t), 0.1);
          r = (r - lr) / ts + lr;
          gg = (gg - lg) / ts + lg;
          bb = (bb - lb) / ts + lb;
        } else {
          final m = -staerke * (0.3 + 0.6 * (1 - t));
          r += (lr - r) * m;
          gg += (lg - gg) * m;
          bb += (lb - bb) * m;
        }
        d[i] = byteAusLinear(r);
        d[i + 1] = byteAusLinear(gg);
        d[i + 2] = byteAusLinear(bb);
      }
    }
  }
}

double _bilinear(
  Float32List k,
  int ya,
  int yb,
  int xa,
  int xb,
  double fx,
  double fy,
) {
  final o = k[ya + xa] + (k[ya + xb] - k[ya + xa]) * fx;
  final u = k[yb + xa] + (k[yb + xb] - k[yb + xa]) * fx;
  return o + (u - o) * fy;
}

/// Verkleinert [quelle] auf die Grösse von [ziel], bilinear an den
/// Mitten der Zielpunkte abgetastet – wie `drawImageRect` mit
/// `FilterQuality.low` (verkleinereFuerDunst im Shader-Weg). Gemittelt
/// wird in den gespeicherten Werten, nicht im linearen Licht.
class Verkleinerung extends Teilaufgabe {
  const Verkleinerung(this.quelle, this.ziel);

  final Bildpuffer quelle;
  final Bildpuffer ziel;

  @override
  void rechne(int von, int bis) {
    final q = quelle.bytes, z = ziel.bytes;
    final sw = quelle.breite, sh = quelle.hoehe;
    final dw = ziel.breite, dh = ziel.hoehe;
    final k = quelle.kanaele;
    for (var y = von; y < bis; y++) {
      final v = (y + 0.5) * sh / dh - 0.5;
      final y0 = v.floor();
      final fy = v - y0;
      final ya = y0.clamp(0, sh - 1) * sw, yb = (y0 + 1).clamp(0, sh - 1) * sw;
      for (var x = 0; x < dw; x++) {
        final u = (x + 0.5) * sw / dw - 0.5;
        final x0 = u.floor();
        final fx = u - x0;
        final xa = x0.clamp(0, sw - 1), xb = (x0 + 1).clamp(0, sw - 1);
        final zi = (y * dw + x) * k;
        for (var c = 0; c < k; c++) {
          final a = q[(ya + xa) * k + c], b = q[(ya + xb) * k + c];
          final cc = q[(yb + xa) * k + c], d = q[(yb + xb) * k + c];
          final o = a + (b - a) * fx;
          final un = cc + (d - cc) * fx;
          z[zi + c] = (o + (un - o) * fy + 0.5).toInt().clamp(0, 255);
        }
      }
    }
  }
}

// --- Masken -----------------------------------------------------------------

/// Legt [oben] über [unten] (an Ort und Stelle), wo [maske] deckt –
/// develop_maske.frag: im linearen Licht gemischt, Deckung = Helligkeit
/// der Maske, bilinear auf die Grösse des Bildes gebracht.
class Maskenmischung extends Teilaufgabe {
  const Maskenmischung(this.unten, this.oben, this.maske);

  final Bildpuffer unten;
  final Bildpuffer oben;

  /// Ein Kanal: die Helligkeit der Maske (siehe `ladeMaske`).
  final Bildpuffer maske;

  @override
  void rechne(int von, int bis) {
    final u = unten.bytes, o = oben.bytes, m = maske.bytes;
    final w = unten.breite, h = unten.hoehe;
    final mw = maske.breite, mh = maske.hoehe;
    final lin = linearAusByte;
    for (var y = von; y < bis; y++) {
      final v = (y + 0.5) / h * mh - 0.5;
      final y0 = v.floor();
      final fy = v - y0;
      final ya = y0.clamp(0, mh - 1) * mw, yb = (y0 + 1).clamp(0, mh - 1) * mw;
      for (var x = 0; x < w; x++) {
        final uu = (x + 0.5) / w * mw - 0.5;
        final x0 = uu.floor();
        final fx = uu - x0;
        final xa = x0.clamp(0, mw - 1), xb = (x0 + 1).clamp(0, mw - 1);
        final a = m[ya + xa], b = m[ya + xb], c = m[yb + xa], d = m[yb + xb];
        final i = (y * w + x) * 3;
        if (a == 0 && b == 0 && c == 0 && d == 0) continue;
        if (a == 255 && b == 255 && c == 255 && d == 255) {
          u[i] = o[i];
          u[i + 1] = o[i + 1];
          u[i + 2] = o[i + 2];
          continue;
        }
        final ob = a + (b - a) * fx;
        final un = c + (d - c) * fx;
        final deckung = ((ob + (un - ob) * fy) / 255).clamp(0.0, 1.0);
        for (var k = 0; k < 3; k++) {
          final lu = lin[u[i + k]];
          u[i + k] = byteAusLinear(lu + (lin[o[i + k]] - lu) * deckung);
        }
      }
    }
  }
}

// --- Zuschnitt ----------------------------------------------------------------

/// Schneidet den Ausschnitt ([ax], [ay], [ab] × [ah]) aus [quelle] und
/// dreht ihn um [drehungen] Vierteldrehungen im Uhrzeigersinn – Punkt für
/// Punkt wie `schneideAufDerGpu` (und `schneideBild` im Kern), nichts
/// wird gemittelt. Je Zeile von [ziel].
class Zuschnittstufe extends Teilaufgabe {
  const Zuschnittstufe(
    this.quelle,
    this.ziel, {
    required this.ax,
    required this.ay,
    required this.ab,
    required this.ah,
    required this.drehungen,
  });

  final Bildpuffer quelle;
  final Bildpuffer ziel;
  final int ax, ay, ab, ah, drehungen;

  @override
  void rechne(int von, int bis) {
    final q = quelle.bytes, z = ziel.bytes;
    final sw = quelle.breite, zw = ziel.breite;
    for (var y = von; y < bis; y++) {
      if (drehungen == 0) {
        final s = ((ay + y) * sw + ax) * 3;
        z.setRange(y * zw * 3, (y + 1) * zw * 3, q, s);
        continue;
      }
      for (var x = 0; x < zw; x++) {
        // Der Punkt (x, y) des Ergebnisses kommt aus (sx, sy) des
        // Ausschnitts: bei 90° ist (x, y) = (ah − 1 − sy, sx).
        final (sx, sy) = switch (drehungen) {
          1 => (y, ah - 1 - x),
          2 => (ab - 1 - x, ah - 1 - y),
          _ => (ab - 1 - y, x),
        };
        final s = ((ay + sy) * sw + ax + sx) * 3;
        final t = (y * zw + x) * 3;
        z[t] = q[s];
        z[t + 1] = q[s + 1];
        z[t + 2] = q[s + 2];
      }
    }
  }
}

// --- Objektivkorrektur (#792) ----------------------------------------------

/// **Die Stelle für den geometrischen Schritt der Objektivkorrektur
/// (#792):** Verzeichnung, Farbquerfehler und Randabdunklung aus einem
/// Objektivprofil.
///
/// Eine Abbildung sagt für jeden Punkt des Ergebnisses, wo er im
/// Ausgangsbild liegt – je Kanal eigens, damit der Farbquerfehler Rot und
/// Blau gegen Grün verschieben kann –, und mit welchem Faktor sein Licht
/// malgenommen wird (Randabdunklung). [Verzerrungsstufe] rechnet damit
/// das ganze Bild um.
///
/// Sie muss sich an die Helfer schicken lassen: nur Zahlen und Listen als
/// Felder, keine Ports, keine Dateien.
abstract class Objektivabbildung {
  const Objektivabbildung();

  /// Für die Mitte ([x], [y]) eines Punktes des Ergebnisses, in Punkten
  /// (0,5 ist die Mitte des ersten): nach [aus] die Stellen im
  /// Ausgangsbild für Rot (`aus[0]`, `aus[1]`), Grün (`aus[2]`, `aus[3]`)
  /// und Blau (`aus[4]`, `aus[5]`), ebenfalls in Punkten, und in `aus[6]`
  /// den Faktor auf das lineare Licht (1 = unverändert).
  void quelle(double x, double y, Float64List aus);
}

/// Rechnet [quelle] mit [abbildung] nach [ziel] um (gleiche Grösse): je
/// Kanal bilinear zwischen den sRGB-Werten abgetastet, am Rand
/// fortgesetzt, dann im linearen Licht aufgehellt.
///
/// Zwischen den sRGB-Werten wie im Shader, dessen Textur so mittelt, und
/// wie `wendeObjektivprofilAn` – nicht im linearen Licht, auch wenn das
/// physikalisch richtiger wäre: Der Server soll dasselbe Bild rechnen wie
/// der Rechner.
class Verzerrungsstufe extends Teilaufgabe {
  const Verzerrungsstufe(this.quelle, this.ziel, this.abbildung);

  final Bildpuffer quelle;
  final Bildpuffer ziel;
  final Objektivabbildung abbildung;

  @override
  void rechne(int von, int bis) {
    final z = ziel.bytes;
    final w = quelle.breite;
    final aus = Float64List(7);
    for (var y = von; y < bis; y++) {
      for (var x = 0; x < w; x++) {
        aus[6] = 1;
        abbildung.quelle(x + 0.5, y + 0.5, aus);
        final i = (y * w + x) * 3;
        for (var k = 0; k < 3; k++) {
          final wert = _abgetastet(quelle, aus[2 * k], aus[2 * k + 1], k);
          z[i + k] = aus[6] == 1
              ? wert.round().clamp(0, 255)
              : byteAusLinear(linearAus(wert / 255) * aus[6]);
        }
      }
    }
  }
}

/// Kanal [k] von [bild] an der Stelle ([x], [y]) in Punkten (die Mitte des
/// ersten liegt bei 0,5): bilinear zwischen den sRGB-Werten, am Rand
/// fortgesetzt – wie die Textur im Shader.
double _abgetastet(Bildpuffer bild, double x, double y, int k) {
  final q = bild.bytes;
  final w = bild.breite, h = bild.hoehe;
  final u = x - 0.5, v = y - 0.5;
  final x0 = u.floor(), y0 = v.floor();
  final fx = u - x0, fy = v - y0;
  final xa = x0.clamp(0, w - 1), xb = (x0 + 1).clamp(0, w - 1);
  final ya = y0.clamp(0, h - 1) * w, yb = (y0 + 1).clamp(0, h - 1) * w;
  final a = q[(ya + xa) * 3 + k], b = q[(ya + xb) * 3 + k];
  final c = q[(yb + xa) * 3 + k], d = q[(yb + xb) * 3 + k];
  final o = a + (b - a) * fx;
  final un = c + (d - c) * fx;
  return o + (un - o) * fy;
}
