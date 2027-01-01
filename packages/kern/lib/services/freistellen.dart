/// Motiv freistellen (#616): das Foto ohne seinen Hintergrund, als PNG –
/// durchsichtig oder vor Weiss bzw. Schwarz.
///
/// Die Maske des Motivs kommt von der automatischen Maske „Motiv“ des
/// Entwickelns (SAM, siehe `automasken.dart`). Das Modell rechnet auf
/// gut tausend Punkten; hier wird die Maske auf das volle Bild gezogen
/// (bilinear, das gibt eine weiche Kante von wenigen Punkten statt einer
/// Treppe) und als Deckkraft genommen. Vor Weiss oder Schwarz wird mit
/// derselben Deckkraft gemischt, sodass die Kante genauso weich bleibt.
///
/// **Das volle Bild, nicht zugeschnitten.** Das Ergebnis behält die Grösse
/// der Vorlage: So liegt es im Stapel deckungsgleich über dem Foto, und
/// wer nur das Motiv braucht, schneidet es danach zu.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Wohinter das Motiv steht.
enum Freistellhintergrund { durchsichtig, weiss, schwarz }

/// So viele Bildpunkte hat das Ergebnis höchstens; grössere Vorlagen
/// werden verkleinert. Ein PNG mit 24 MP und Deckkraft belegt beim
/// Schreiben gut 100 MB, und grösser braucht ein freigestelltes Motiv
/// kaum je zu sein.
const freistellenHoechstensPixel = 24 * 1000 * 1000;

/// [bild] mit der Maske [maske] (Graustufen, beliebige Grösse, hell heisst
/// Motiv) vor [hintergrund]. Durchsichtig mit vier Kanälen, sonst mit
/// drei.
img.Image stelleFrei(
  img.Image bild,
  img.Image maske,
  Freistellhintergrund hintergrund,
) {
  final w = bild.width, h = bild.height;
  final deckkraft = _maskeAuf(maske, w, h);
  final durchsichtig = hintergrund == Freistellhintergrund.durchsichtig;
  final aus = img.Image(width: w, height: h, numChannels: durchsichtig ? 4 : 3);
  final grund = hintergrund == Freistellhintergrund.weiss ? 255.0 : 0.0;
  var i = 0;
  for (final p in bild) {
    final a = deckkraft[i++];
    final r = p.rNormalized * 255,
        g = p.gNormalized * 255,
        b = p.bNormalized * 255;
    // Was die Vorlage selbst schon an Durchsicht hat, bleibt.
    final eigen = p.aNormalized.toDouble();
    if (durchsichtig) {
      aus.setPixelRgba(
        p.x,
        p.y,
        r.round(),
        g.round(),
        b.round(),
        (a * eigen * 255).round(),
      );
    } else {
      final d = a * eigen;
      aus.setPixelRgb(
        p.x,
        p.y,
        (r * d + grund * (1 - d)).round(),
        (g * d + grund * (1 - d)).round(),
        (b * d + grund * (1 - d)).round(),
      );
    }
  }
  return aus;
}

/// Wie [stelleFrei], aus den Bytes eines JPEG oder PNG, und gleich als
/// PNG. Die Vorlage wird aufrecht gedreht und auf
/// [freistellenHoechstensPixel] begrenzt. `null`, wenn sie sich nicht
/// lesen lässt.
Uint8List? stelleFreiAlsPng(
  Uint8List vorlage,
  img.Image maske,
  Freistellhintergrund hintergrund,
) {
  final bild = leseVorlage(vorlage);
  if (bild == null) return null;
  return img.encodePng(stelleFrei(bild, maske, hintergrund));
}

/// Die Vorlage aufrecht und höchstens [freistellenHoechstensPixel] gross –
/// `null`, wenn sie sich nicht lesen lässt.
img.Image? leseVorlage(Uint8List bytes) {
  img.Image? bild;
  try {
    bild = img.decodeImage(bytes);
  } catch (_) {
    bild = null;
  }
  if (bild == null) return null;
  final ifd = bild.exif.imageIfd;
  if (ifd.hasOrientation && ifd.orientation != 1) {
    bild = img.bakeOrientation(bild);
  }
  if (bild.width * bild.height > freistellenHoechstensPixel) {
    final f = math.sqrt(
      freistellenHoechstensPixel / (bild.width * bild.height),
    );
    bild = img.copyResize(
      bild,
      width: math.max(1, (bild.width * f).floor()),
      height: math.max(1, (bild.height * f).floor()),
      interpolation: img.Interpolation.average,
    );
  }
  return bild;
}

/// Eine verkleinerte Fassung von [bild] mit höchstens [kante] Punkten an
/// der langen Seite – das, worauf die Maske gesucht wird.
img.Image verkleinertAuf(img.Image bild, int kante) {
  if (math.max(bild.width, bild.height) <= kante) return bild;
  return img.copyResize(
    bild,
    width: bild.width >= bild.height ? kante : null,
    height: bild.width >= bild.height ? null : kante,
    interpolation: img.Interpolation.average,
  );
}

/// Der Dateiname des Ergebnisses, etwa „IMG_1234-freigestellt.png“.
String freistellName(String originalName, String zusatz) {
  final punkt = originalName.lastIndexOf('.');
  final stamm = (punkt > 0 ? originalName.substring(0, punkt) : originalName)
      .replaceAll(RegExp(r'[/\\]'), '_');
  return '${stamm.isEmpty ? 'Foto' : stamm}-$zusatz.png';
}

/// Die Maske als Deckkraft 0..1 in [w] × [h], bilinear gezogen.
Float32List _maskeAuf(img.Image maske, int w, int h) {
  final mw = maske.width, mh = maske.height;
  final werte = Float32List(mw * mh);
  var i = 0;
  for (final p in maske) {
    werte[i++] = p.luminanceNormalized.toDouble();
  }
  final aus = Float32List(w * h);
  final sx = mw / w, sy = mh / h;
  for (var y = 0; y < h; y++) {
    final fy = ((y + 0.5) * sy - 0.5).clamp(0.0, mh - 1.0);
    final y0 = fy.floor();
    final y1 = math.min(y0 + 1, mh - 1);
    final ty = fy - y0;
    for (var x = 0; x < w; x++) {
      final fx = ((x + 0.5) * sx - 0.5).clamp(0.0, mw - 1.0);
      final x0 = fx.floor();
      final x1 = math.min(x0 + 1, mw - 1);
      final tx = fx - x0;
      final oben = werte[y0 * mw + x0] * (1 - tx) + werte[y0 * mw + x1] * tx;
      final unten = werte[y1 * mw + x0] * (1 - tx) + werte[y1 * mw + x1] * tx;
      aus[y * w + x] = oben * (1 - ty) + unten * ty;
    }
  }
  return aus;
}
