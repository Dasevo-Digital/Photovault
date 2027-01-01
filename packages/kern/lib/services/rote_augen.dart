/// Rote Augen entfernen (#616) – bei Blitzfotos, besonders alten Abzügen
/// und Scans aus den 80ern und 90ern.
///
/// **Woher die Stellen kommen.** Automatisch aus der Gesichtserkennung:
/// YuNet liefert je Gesicht beide Augenmitten ([augenstellenAus]). Der
/// Suchkreis um jede Mitte hängt am Augenabstand, denn die Iris misst
/// beim Menschen gut ein Zehntel davon. Wo das Modell fehlt oder ein
/// Gesicht nicht findet (Profil, sehr klein, verdeckt), setzt man die
/// Stelle von Hand.
///
/// **Was als rot gilt.** Eine rote Pupille hat kräftiges Rot bei wenig
/// Grün und Blau. Gemessen wird das Verhältnis von Rot zum Mittel aus Grün
/// und Blau ([rotgrad]): Haut liegt bei 1,3 bis 1,5, Lippen um 2, eine rote
/// Pupille bei 3 bis 5. Ab 1,6 zählt ein Punkt ein wenig, ab 2,4 ganz.
///
/// **Nur die Pupille.** Im Suchkreis wird die rote Fläche genommen, die an
/// der Mitte liegt (zusammenhängend, mit einer zweiten, weicheren Schwelle
/// für den Rand). Füllt sie den Kreis aus oder läuft sie über seinen Rand
/// hinaus, ist es keine Pupille, sondern etwa ein roter Stoff – dann bleibt
/// die Stelle, wie sie ist. Das Glanzlicht in der Pupille ist weiss und
/// bleibt damit stehen.
///
/// **Wie korrigiert wird.** Rot wird durch das Mittel aus Grün und Blau
/// ersetzt – das ist ungefähr die Helligkeit, die die Pupille ohne den
/// Blitz auf dem Augenhintergrund hätte –, und die Pupille etwas
/// abgedunkelt. Am Rand der Fläche geht das weich über.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'face_postprocess.dart' show DetectedFace;

/// Eine Stelle, an der ein rotes Auge gesucht wird: die Mitte und der
/// Suchradius, in Bildpunkten.
class Augenstelle {
  const Augenstelle(this.x, this.y, this.radius);

  final double x, y, radius;

  /// Dieselbe Stelle in einem um [faktor] grösseren Bild.
  Augenstelle mal(double faktor) =>
      Augenstelle(x * faktor, y * faktor, radius * faktor);

  @override
  bool operator ==(Object other) =>
      other is Augenstelle &&
      other.x == x &&
      other.y == y &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(x, y, radius);

  @override
  String toString() => 'Augenstelle($x, $y, $radius)';
}

/// So gross ist der Suchkreis um eine erkannte Augenmitte, gemessen am
/// Abstand der beiden Augen. Die Iris misst etwa 0,19 davon; die Landmarke
/// liegt nicht immer genau in der Pupille, deshalb etwas mehr als ihr
/// Radius.
const augenSuchradius = 0.16;

/// Die Augenstellen aus den Gesichtern der Erkennung, in einem Bild von
/// [breite] × [hoehe]. Die Landmarken stehen als Anteile am Bild in
/// [DetectedFace.landmarks] (rechtes Auge, linkes Auge, …); Gesichter ohne
/// sie zählen nicht.
List<Augenstelle> augenstellenAus(
  List<DetectedFace> gesichter,
  int breite,
  int hoehe,
) {
  final stellen = <Augenstelle>[];
  for (final g in gesichter) {
    final l = g.landmarks;
    if (l == null || l.length < 4) continue;
    final rx = l[0] * breite, ry = l[1] * hoehe;
    final lx = l[2] * breite, ly = l[3] * hoehe;
    final abstand = math.sqrt((rx - lx) * (rx - lx) + (ry - ly) * (ry - ly));
    if (abstand < 4) continue;
    final r = math.max(2.0, abstand * augenSuchradius);
    stellen
      ..add(Augenstelle(rx, ry, r))
      ..add(Augenstelle(lx, ly, r));
  }
  return stellen;
}

/// Wie rot ein Punkt ist, 0 bis 1 (siehe oben). Sehr dunkle Punkte zählen
/// nicht: Dort sagt das Verhältnis nichts, und eine dunkle Pupille ist
/// ohnehin richtig.
double rotgrad(int r, int g, int b) {
  if (r < 50) return 0;
  final q = r / ((g + b) / 2 + 1);
  return ((q - 1.6) / 0.8).clamp(0.0, 1.0);
}

/// Ab diesem [rotgrad] gehört ein Punkt sicher zur Pupille, ab dem zweiten
/// noch zu ihrem Rand, wenn er an ihr hängt.
const _sicher = 0.5;
const _rand = 0.2;

/// So viel der Pupille wird zusätzlich abgedunkelt.
const _abdunkeln = 0.85;

/// Entfernt die roten Augen an [stellen] aus [bild] und gibt das Ergebnis
/// zurück, dazu je Stelle, wie viele Punkte korrigiert wurden (0 heisst:
/// dort war kein rotes Auge).
///
/// Mit [kopie] bleibt [bild] unverändert – für die Vorschau, die mit
/// derselben Arbeitskopie immer wieder neu rechnet; sonst wird [bild]
/// selbst geändert (das volle Bild beim Anwenden).
({img.Image bild, List<int> korrigiert}) entferneRoteAugen(
  img.Image bild,
  List<Augenstelle> stellen, {
  bool kopie = true,
}) {
  var aus = bild;
  if (aus.format != img.Format.uint8 || aus.hasPalette) {
    aus = aus.convert(
      format: img.Format.uint8,
      numChannels: math.max(3, aus.numChannels),
    );
  } else if (kopie) {
    aus = aus.clone();
  }
  final korrigiert = [for (final s in stellen) _korrigiere(aus, s)];
  return (bild: aus, korrigiert: korrigiert);
}

int _korrigiere(img.Image bild, Augenstelle s) {
  final r = s.radius;
  if (r < 1) return 0;
  final x0 = math.max(0, (s.x - r).floor());
  final y0 = math.max(0, (s.y - r).floor());
  final x1 = math.min(bild.width - 1, (s.x + r).ceil());
  final y1 = math.min(bild.height - 1, (s.y + r).ceil());
  if (x1 < x0 || y1 < y0) return 0;
  final b = x1 - x0 + 1, h = y1 - y0 + 1;

  // Rotgrad und Abstand zur Mitte je Punkt im Fenster; ausserhalb des
  // Kreises -1.
  final grad = Float32List(b * h);
  final abstand = Float32List(b * h);
  var innen = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      final i = y * b + x;
      final dx = x0 + x + 0.5 - s.x, dy = y0 + y + 0.5 - s.y;
      final d = math.sqrt(dx * dx + dy * dy);
      abstand[i] = d;
      if (d > r) {
        grad[i] = -1;
        continue;
      }
      innen++;
      final p = bild.getPixel(x0 + x, y0 + y);
      grad[i] = rotgrad(p.r.toInt(), p.g.toInt(), p.b.toInt());
    }
  }

  // Der Anfang: der sicher rote Punkt, der der Mitte am nächsten liegt –
  // höchstens 60 % des Radius weg.
  var start = -1;
  var naechst = 0.6 * r;
  for (var i = 0; i < grad.length; i++) {
    if (grad[i] >= _sicher && abstand[i] <= naechst) {
      naechst = abstand[i];
      start = i;
    }
  }
  if (start < 0) return 0;

  // Die zusammenhängende Fläche daran, mit der weicheren Schwelle.
  final flaeche = Uint8List(b * h);
  final offen = <int>[start];
  flaeche[start] = 1;
  var anzahl = 0, amRand = 0;
  while (offen.isNotEmpty) {
    final i = offen.removeLast();
    anzahl++;
    if (abstand[i] > 0.9 * r) amRand++;
    final x = i % b, y = i ~/ b;
    for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
      if (nx < 0 || ny < 0 || nx >= b || ny >= h) continue;
      final j = ny * b + nx;
      if (flaeche[j] == 0 && grad[j] >= _rand) {
        flaeche[j] = 1;
        offen.add(j);
      }
    }
  }
  // Keine Pupille: füllt den Kreis fast ganz oder hängt an seinem Rand.
  if (anzahl > 0.7 * innen || amRand > 0.2 * anzahl) return 0;

  // Dazu ein Saum von einem Punkt, nur soweit er rötlich ist – dort
  // geht es weich über.
  var korrigiert = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      final i = y * b + x;
      final g = grad[i];
      if (g <= 0) continue;
      double w;
      if (flaeche[i] == 1) {
        w = g >= _sicher ? 1 : g / _sicher;
      } else {
        final nachbar =
            (x > 0 && flaeche[i - 1] == 1) ||
            (x < b - 1 && flaeche[i + 1] == 1) ||
            (y > 0 && flaeche[i - b] == 1) ||
            (y < h - 1 && flaeche[i + b] == 1);
        if (!nachbar) continue;
        w = g;
      }
      final p = bild.getPixel(x0 + x, y0 + y);
      final rr = p.r.toDouble(), gg = p.g.toDouble(), bb = p.b.toDouble();
      final neuR = (gg + bb) / 2 * _abdunkeln;
      final neuG = gg * _abdunkeln, neuB = bb * _abdunkeln;
      p
        ..r = (rr + (neuR - rr) * w).round().clamp(0, 255)
        ..g = (gg + (neuG - gg) * w).round().clamp(0, 255)
        ..b = (bb + (neuB - bb) * w).round().clamp(0, 255);
      korrigiert++;
    }
  }
  return korrigiert;
}
