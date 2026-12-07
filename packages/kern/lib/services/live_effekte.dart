import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// **Was sich aus dem Video eines Live Photos machen lässt (#542).**
///
/// Beides wird eine eigene Aufnahme im Variantenstapel des Live Photos;
/// das Live Photo selbst bleibt, wie es ist. Hier steht nur das Rechnen
/// ohne Oberfläche und ohne Plattform: die Folge der Bilder für den
/// Abpraller und das Mitteln für die Langzeitbelichtung. Die Bilder holt
/// und das Video schreibt die App.
enum LiveEffekt {
  /// Die Bilder des Videos, übereinandergelegt zu einem Foto: Was sich
  /// bewegt – Wasser, Verkehr, Menschen –, verwischt, was steht, bleibt
  /// scharf.
  langzeitbelichtung,

  /// Das Video vorwärts und rückwärts als kurzes, endlos wirkendes Video.
  abpraller,
}

/// Die Folge, in der die [anzahl] Bilder eines Videos im Abpraller
/// stehen: vorwärts, dann rückwärts, [runden]-mal.
///
/// Die Wendepunkte stehen je nur einmal da – ein doppeltes Bild am Ende
/// sähe aus wie ein Hänger. Rückwärts endet die Runde deshalb vor dem
/// ersten Bild; die nächste Runde (oder das Wiederholen des Videos)
/// beginnt mit ihm.
List<int> abprallerFolge(int anzahl, {int runden = 2}) {
  if (anzahl <= 0 || runden <= 0) return const [];
  if (anzahl == 1) return const [0];
  return [
    for (var r = 0; r < runden; r++) ...[
      for (var i = 0; i < anzahl; i++) i,
      for (var i = anzahl - 2; i >= 1; i--) i,
    ],
  ];
}

/// **Mittelt Bilder zu einer Langzeitbelichtung.**
///
/// **In linearem Licht.** Ein Mittel der sRGB-Werte dunkelte alles ab,
/// was sich bewegt: Ein Licht, das in der Hälfte der Bilder an einer Stelle
/// ist, ergäbe dort ein Grau von 128 statt der Helligkeit, die eine echte
/// lange Belichtung dort sammelt (188).
///
/// **Ausgerichtet am Bezugsbild.** Ein Live Photo ist meist aus der Hand
/// aufgenommen; ungerichtet gemittelt verwischte das ganze Bild und nicht
/// nur, was sich bewegt. Jedes Bild wird deshalb um die Verschiebung
/// versetzt, mit der es am besten auf dem Bezug liegt
/// ([schaetzeVerschiebung]); Drehung und Zoom bleiben, sie sind in drei
/// Sekunden aus der Hand klein. Am Ende bleibt nur der Bereich, den alle
/// Bilder decken – an den Rändern stünden sonst weniger Bilder im Mittel.
class Langzeitbelichtung {
  Langzeitbelichtung(img.Image bezug, {this.ausrichten = true})
    : breite = bezug.width,
      hoehe = bezug.height,
      _summe = Float32List(bezug.width * bezug.height * 3),
      _zahl = Uint16List(bezug.width * bezug.height),
      _bezug = ausrichten ? _Stufen(_Grau.aus(bezug)) : null {
    _addiere(bezug, 0, 0);
  }

  final int breite;
  final int hoehe;
  final bool ausrichten;
  final Float32List _summe;
  final Uint16List _zahl;
  final _Stufen? _bezug;
  int _anzahl = 0;
  int _linksMin = 0, _linksMax = 0, _obenMin = 0, _obenMax = 0;

  /// Wie viele Bilder schon drin sind, der Bezug mitgezählt.
  int get anzahl => _anzahl;

  /// Legt [bild] dazu. Ein Bild anderer Grösse wird auf die des Bezugs
  /// gebracht.
  void hinzu(img.Image bild) {
    final passend = bild.width == breite && bild.height == hoehe
        ? bild
        : img.copyResize(bild, width: breite, height: hoehe);
    final bezug = _bezug;
    final (dx, dy) = bezug == null
        ? (0, 0)
        : bezug.verschiebung(_Stufen(_Grau.aus(passend)));
    _addiere(passend, dx, dy);
  }

  void _addiere(img.Image bild, int dx, int dy) {
    final roh = _rgb(bild);
    for (var y = 0; y < hoehe; y++) {
      final sy = y + dy;
      if (sy < 0 || sy >= hoehe) continue;
      for (var x = 0; x < breite; x++) {
        final sx = x + dx;
        if (sx < 0 || sx >= breite) continue;
        final q = (sy * breite + sx) * 3;
        final z = y * breite + x;
        _summe[z * 3] += _linear[roh[q]];
        _summe[z * 3 + 1] += _linear[roh[q + 1]];
        _summe[z * 3 + 2] += _linear[roh[q + 2]];
        _zahl[z]++;
      }
    }
    _linksMin = math.min(_linksMin, dx);
    _linksMax = math.max(_linksMax, dx);
    _obenMin = math.min(_obenMin, dy);
    _obenMax = math.max(_obenMax, dy);
    _anzahl++;
  }

  /// Das Mittel, zurück in sRGB, auf den Bereich beschnitten, den alle
  /// Bilder decken. Wäre der kleiner als die Hälfte je Kante – dann lag
  /// die Ausrichtung daneben –, bleibt das ganze Bild.
  img.Image ergebnis() {
    var x0 = -_linksMin, x1 = breite - _linksMax;
    var y0 = -_obenMin, y1 = hoehe - _obenMax;
    if (x1 - x0 < breite / 2 || y1 - y0 < hoehe / 2) {
      (x0, x1, y0, y1) = (0, breite, 0, hoehe);
    }
    final aus = img.Image(width: x1 - x0, height: y1 - y0);
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final z = y * breite + x;
        final n = math.max(1, _zahl[z]);
        aus.setPixelRgb(
          x - x0,
          y - y0,
          _srgb(_summe[z * 3] / n),
          _srgb(_summe[z * 3 + 1] / n),
          _srgb(_summe[z * 3 + 2] / n),
        );
      }
    }
    return aus;
  }
}

/// Mittelt die JPEG-Bilder [bilder] zu einer Langzeitbelichtung und gibt
/// sie als JPEG zurück – für `Isolate.run`. Bezug ist das mittlere Bild:
/// Dort liegt beim Live Photo das Foto selbst. Bilder, die sich nicht
/// lesen lassen, fallen weg; `null`, wenn keines bleibt.
Uint8List? langzeitbelichtungAusJpegs(
  List<Uint8List> bilder, {
  bool ausrichten = true,
  int qualitaet = 92,
}) {
  if (bilder.isEmpty) return null;
  final mitte = bilder.length ~/ 2;
  final bezug = img.decodeJpg(bilder[mitte]);
  if (bezug == null) return null;
  final mittler = Langzeitbelichtung(bezug, ausrichten: ausrichten);
  for (var i = 0; i < bilder.length; i++) {
    if (i == mitte) continue;
    final bild = img.decodeJpg(bilder[i]);
    if (bild != null) mittler.hinzu(bild);
  }
  return img.encodeJpg(mittler.ergebnis(), quality: qualitaet);
}

/// Um wie viele Bildpunkte [bild] gegenüber [bezug] verschoben ist:
/// `bild(x + dx, y + dy)` zeigt, was `bezug(x, y)` zeigt.
///
/// Grob nach fein: auf der kleinsten Stufe (um 64 Punkte an der kurzen
/// Seite) bis zu [suchanteil] der Breite in jede Richtung, auf jeder
/// feineren Stufe nur noch einen Punkt um das verdoppelte Ergebnis.
(int, int) schaetzeVerschiebung(
  img.Image bezug,
  img.Image bild, {
  double suchanteil = 0.08,
}) => _Stufen(
  _Grau.aus(bezug),
).verschiebung(_Stufen(_Grau.aus(bild)), suchanteil: suchanteil);

Uint8List _rgb(img.Image bild) {
  final acht = bild.format == img.Format.uint8 && bild.numChannels == 3
      ? bild
      : bild.convert(format: img.Format.uint8, numChannels: 3);
  return acht.getBytes(order: img.ChannelOrder.rgb);
}

/// sRGB (8 Bit) nach linear.
final Float32List _linear = Float32List.fromList([
  for (var i = 0; i < 256; i++) _zuLinear(i / 255),
]);

double _zuLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// Linear nach sRGB (8 Bit), über eine Tafel: Ein `pow` je Kanal und
/// Bildpunkt kostete bei 3 MP gut eine Sekunde.
const _tafelGroesse = 16384;
final Uint8List _srgbTafel = Uint8List.fromList([
  for (var i = 0; i <= _tafelGroesse; i++) _ausLinear(i / _tafelGroesse),
]);

int _ausLinear(double l) {
  final c = l <= 0.0031308
      ? l * 12.92
      : 1.055 * math.pow(l, 1 / 2.4).toDouble() - 0.055;
  return (c * 255).round().clamp(0, 255);
}

int _srgb(double linear) =>
    _srgbTafel[(linear.clamp(0.0, 1.0) * _tafelGroesse).round()];

/// Ein Graubild für die Ausrichtung.
class _Grau {
  _Grau(this.breite, this.hoehe, this.werte);

  factory _Grau.aus(img.Image bild) {
    final roh = _rgb(bild);
    final n = bild.width * bild.height;
    final werte = Float32List(n);
    for (var i = 0; i < n; i++) {
      werte[i] =
          0.299 * roh[i * 3] + 0.587 * roh[i * 3 + 1] + 0.114 * roh[i * 3 + 2];
    }
    return _Grau(bild.width, bild.height, werte);
  }

  final int breite;
  final int hoehe;
  final Float32List werte;

  /// Halb so gross, je vier Punkte gemittelt.
  _Grau halb() {
    final b = breite ~/ 2, h = hoehe ~/ 2;
    final aus = Float32List(b * h);
    for (var y = 0; y < h; y++) {
      final o = 2 * y * breite, u = o + breite;
      for (var x = 0; x < b; x++) {
        aus[y * b + x] =
            (werte[o + 2 * x] +
                werte[o + 2 * x + 1] +
                werte[u + 2 * x] +
                werte[u + 2 * x + 1]) /
            4;
      }
    }
    return _Grau(b, h, aus);
  }

  /// Die mittlere Abweichung zu [bild], um ([dx], [dy]) versetzt, über
  /// die Fläche, die beide decken; jeder [schritt]-te Punkt. Unendlich,
  /// wenn sie weniger als die Hälfte deckt.
  double abweichung(_Grau bild, int dx, int dy, int schritt) {
    final x0 = math.max(0, -dx), x1 = math.min(breite, breite - dx);
    final y0 = math.max(0, -dy), y1 = math.min(hoehe, hoehe - dy);
    if ((x1 - x0) * (y1 - y0) * 2 < breite * hoehe) return double.infinity;
    var summe = 0.0;
    var n = 0;
    for (var y = y0; y < y1; y += schritt) {
      final z = y * breite, q = (y + dy) * breite + dx;
      for (var x = x0; x < x1; x += schritt) {
        summe += (werte[z + x] - bild.werte[q + x]).abs();
        n++;
      }
    }
    return n == 0 ? double.infinity : summe / n;
  }
}

/// Die Stufen eines Graubildes, vom vollen bis zu dem mit etwa 64 Punkten
/// an der kurzen Seite.
class _Stufen {
  _Stufen(_Grau voll) : stufen = [voll] {
    while (math.min(stufen.last.breite, stufen.last.hoehe) >= 128) {
      stufen.add(stufen.last.halb());
    }
  }

  final List<_Grau> stufen;

  (int, int) verschiebung(_Stufen bild, {double suchanteil = 0.08}) {
    if (bild.stufen.length != stufen.length ||
        bild.stufen.first.breite != stufen.first.breite ||
        bild.stufen.first.hoehe != stufen.first.hoehe) {
      return (0, 0);
    }
    var dx = 0, dy = 0;
    for (var s = stufen.length - 1; s >= 0; s--) {
      final a = stufen[s], b = bild.stufen[s];
      final grob = s == stufen.length - 1;
      if (!grob) {
        dx *= 2;
        dy *= 2;
      }
      final weite = grob ? math.max(2, (a.breite * suchanteil).ceil()) : 1;
      // Auf den grossen Stufen genügt jeder zweite Punkt: Dort geht es nur
      // noch um einen Punkt mehr oder weniger.
      final schritt = a.breite * a.hoehe > 400000 ? 2 : 1;
      var beste = double.infinity;
      var bx = dx, by = dy;
      for (var j = dy - weite; j <= dy + weite; j++) {
        for (var i = dx - weite; i <= dx + weite; i++) {
          final w = a.abweichung(b, i, j, schritt);
          // Bei Gleichstand die kleinere Verschiebung: Eine gleichförmige
          // Fläche passt überall, und dann ist „nicht verschoben“ richtig.
          if (w < beste ||
              (w == beste && i.abs() + j.abs() < bx.abs() + by.abs())) {
            beste = w;
            bx = i;
            by = j;
          }
        }
      }
      dx = bx;
      dy = by;
    }
    return (dx, dy);
  }
}
