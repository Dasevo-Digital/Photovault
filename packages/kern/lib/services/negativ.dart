/// Filmnegative in Positive umkehren (#667) – Farb- wie Schwarzweissfilm,
/// gescannt oder mit der Kamera abfotografiert.
///
/// **Warum nicht einfach „Farben umkehren“.** Ein Negativ speichert die
/// Belichtung als *Dichte*, den Logarithmus der Lichtdurchlässigkeit. Wer
/// die Werte des Scans nur spiegelt (255 − Wert), bekommt ein flaues,
/// blaustichiges Bild: Die orange Maske des Farbfilms bleibt als Blau
/// stehen, und die Mitten liegen falsch, weil der Scan weder linear noch
/// logarithmisch ist.
///
/// **Was hier gerechnet wird.**
/// 1. Die *Filmmaske* ist die Farbe des unbelichteten Films (Träger samt
///    Orangemaske) – am Filmrand zu sehen. Sie wird gemessen
///    ([bestimmeFilmmaske]) oder mit der Pipette genommen ([filmmaskeBei]).
/// 2. Je Kanal die Dichte über dieser Maske: `D = −log10(T / T_maske)`, mit
///    `T` der linearen Durchlässigkeit des Scans. Der unbelichtete Film hat
///    damit überall die Dichte 0 – die Orangemaske ist heraus.
/// 3. Schwarz- und Weisspunkt in Dichten ([messeNegativpunkte]): Schwarz
///    für alle Kanäle gemeinsam, damit die Farbe der Schatten von der Maske
///    kommt; Weiss je Kanal, damit die Lichter neutral werden. Beide misst
///    das Bild selbst, die Regler verschieben sie.
/// 4. Dazwischen steht die Belichtung der Szene logarithmisch; sie wird mit
///    dem Belichtungsumfang, den der Film abbildet, wieder linear und dann
///    als sRGB ausgegeben. So landet eine Graukarte bei mittlerem Grau.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Die Farbe des unbelichteten Films im Scan, je Kanal 0..1 (wie
/// gespeichert, also gammakodiert).
class Filmmaske {
  const Filmmaske(this.r, this.g, this.b);

  final double r, g, b;

  /// Ohne merkliche Farbe – vermutlich ein Schwarzweissfilm. Die
  /// Orangemaske des Farbfilms liegt weit darüber (Rot fast doppelt so
  /// hell wie Blau).
  bool get vermutlichSchwarzweiss {
    final hoechster = math.max(r, math.max(g, b));
    final tiefster = math.min(r, math.min(g, b));
    return hoechster - tiefster < 0.08;
  }

  @override
  bool operator ==(Object other) =>
      other is Filmmaske && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'Filmmaske($r, $g, $b)';
}

/// Was beim Umkehren eingestellt ist.
class Negativeinstellungen {
  const Negativeinstellungen({
    required this.maske,
    this.schwarzweiss = false,
    this.schwarz = 0,
    this.weiss = 0,
  });

  final Filmmaske maske;

  /// Ein Schwarzweissfilm: Die drei Kanäle werden zu einer Dichte, das
  /// Ergebnis ist grau.
  final bool schwarzweiss;

  /// −0,5..0,5: Positiv vertieft die Schatten (der Schwarzpunkt rückt in
  /// die Szene), negativ hellt sie auf. Anteil des Dichteumfangs.
  final double schwarz;

  /// −0,5..0,5: Positiv hellt die Lichter auf (der Weisspunkt rückt in die
  /// Szene), negativ dunkelt sie ab. Anteil des Dichteumfangs.
  final double weiss;

  Negativeinstellungen copyWith({
    Filmmaske? maske,
    bool? schwarzweiss,
    double? schwarz,
    double? weiss,
  }) => Negativeinstellungen(
    maske: maske ?? this.maske,
    schwarzweiss: schwarzweiss ?? this.schwarzweiss,
    schwarz: schwarz ?? this.schwarz,
    weiss: weiss ?? this.weiss,
  );
}

/// Schwarz- und Weisspunkt eines Negativs in Dichten über der Maske.
class Negativpunkte {
  const Negativpunkte(this.schwarz, this.weiss);

  /// Für alle Kanäle dieselbe Dichte.
  final double schwarz;

  /// Je Kanal (Rot, Grün, Blau); beim Schwarzweissfilm dreimal dieselbe.
  final List<double> weiss;

  @override
  String toString() => 'Negativpunkte($schwarz, $weiss)';
}

/// Unter dieser Durchlässigkeit (Dichte 4,5) misst kein Scanner mehr
/// etwas; tiefer wird nicht gerechnet.
const _kleinsteDurchlaessigkeit = 3.2e-5;

/// Anteil der Bildpunkte am hellen und dunklen Ende, die für Schwarz und
/// Weiss nicht zählen: Staub, Kratzer und Korn.
const _ausreisser = 0.002;

/// Die Kurve des Films: eine Blende Szene ergibt etwa 0,6 × 0,3 Dichte.
const _filmgamma = 0.6;

double _linear(double v) =>
    v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _kodiert(double l) => l <= 0.0031308
    ? l * 12.92
    : 1.055 * math.pow(l, 1 / 2.4).toDouble() - 0.055;

double _dichte(double durchlaessigkeit) =>
    -math.log(math.max(durchlaessigkeit, _kleinsteDurchlaessigkeit)) /
    math.ln10;

/// Das Bild in einer Form, die sich schnell lesen lässt: 8 oder 16 Bit je
/// Kanal, mindestens drei Kanäle.
img.Image _lesbar(img.Image bild) {
  var b = bild;
  if (b.hasPalette || b.numChannels < 3) b = b.convert(numChannels: 3);
  if (b.format != img.Format.uint8 && b.format != img.Format.uint16) {
    b = b.convert(format: img.Format.uint8);
  }
  return b;
}

/// Die Rohwerte und wie viele Stufen ein Kanal hat.
({List<int> werte, int kanaele, int stufen}) _roh(img.Image bild) {
  final bytes = bild.toUint8List();
  if (bild.format == img.Format.uint16) {
    return (
      werte: Uint16List.view(
        bytes.buffer,
        bytes.offsetInBytes,
        bytes.lengthInBytes ~/ 2,
      ),
      kanaele: bild.numChannels,
      stufen: 65536,
    );
  }
  return (werte: bytes, kanaele: bild.numChannels, stufen: 256);
}

/// Jeder wievielte Punkt für Messungen genügt: etwa 250 000 Stück.
int _schritt(int breite, int hoehe) =>
    math.max(1, math.sqrt(breite * hoehe / 250000).floor());

/// Misst die Filmmaske: die hellsten Stellen des Negativs, also die am
/// wenigsten belichteten – am Filmrand der unbelichtete Film selbst, ohne
/// Rand die tiefsten Schatten der Szene, die kaum dichter sind.
///
/// Was in allen Kanälen fast weiss ist, zählt nicht: Das ist Licht, das
/// am Film vorbei oder durch die Perforation fällt.
Filmmaske bestimmeFilmmaske(img.Image bild) {
  final b = _lesbar(bild);
  final (:werte, :kanaele, :stufen) = _roh(b);
  final hoechst = (stufen - 1).toDouble();
  final schritt = _schritt(b.width, b.height);
  const faecher = 3000;
  final verteilung = Int32List(faecher + 1);
  var gezaehlt = 0;
  final blendung = 0.97 * hoechst;
  for (var y = 0; y < b.height; y += schritt) {
    for (var x = 0; x < b.width; x += schritt) {
      final i = (y * b.width + x) * kanaele;
      final r = werte[i], g = werte[i + 1], bl = werte[i + 2];
      if (math.min(r, math.min(g, bl)) > blendung) continue;
      verteilung[((r + g + bl) / (3 * hoechst) * faecher).round()]++;
      gezaehlt++;
    }
  }
  if (gezaehlt == 0) return const Filmmaske(1, 1, 1);
  // Die hellsten 0,5 %, mindestens ein Punkt.
  final gesucht = math.max(1, (gezaehlt * 0.005).round());
  var schwelle = faecher, summe = 0;
  while (schwelle > 0 && summe + verteilung[schwelle] < gesucht) {
    summe += verteilung[schwelle];
    schwelle--;
  }
  var sr = 0.0, sg = 0.0, sb = 0.0;
  var n = 0;
  for (var y = 0; y < b.height; y += schritt) {
    for (var x = 0; x < b.width; x += schritt) {
      final i = (y * b.width + x) * kanaele;
      final r = werte[i], g = werte[i + 1], bl = werte[i + 2];
      if (math.min(r, math.min(g, bl)) > blendung) continue;
      if (((r + g + bl) / (3 * hoechst) * faecher).round() < schwelle) {
        continue;
      }
      sr += r;
      sg += g;
      sb += bl;
      n++;
    }
  }
  return Filmmaske(sr / n / hoechst, sg / n / hoechst, sb / n / hoechst);
}

/// Die Filmmaske an einer Stelle (Pipette): der Mittelwert eines kleinen
/// Quadrats, damit ein einzelnes Korn nicht den Ausschlag gibt.
Filmmaske filmmaskeBei(img.Image bild, int x, int y, {int radius = 3}) {
  final b = _lesbar(bild);
  final (:werte, :kanaele, :stufen) = _roh(b);
  final hoechst = (stufen - 1).toDouble();
  var sr = 0.0, sg = 0.0, sb = 0.0;
  var n = 0;
  for (var yy = y - radius; yy <= y + radius; yy++) {
    if (yy < 0 || yy >= b.height) continue;
    for (var xx = x - radius; xx <= x + radius; xx++) {
      if (xx < 0 || xx >= b.width) continue;
      final i = (yy * b.width + xx) * kanaele;
      sr += werte[i];
      sg += werte[i + 1];
      sb += werte[i + 2];
      n++;
    }
  }
  if (n == 0) return bestimmeFilmmaske(b);
  return Filmmaske(sr / n / hoechst, sg / n / hoechst, sb / n / hoechst);
}

/// Je Kanal: Wert des Scans → Dichte über der Maske.
List<Float64List> _dichtetafeln(int stufen, Filmmaske m) {
  final masken = [m.r, m.g, m.b];
  return [
    for (final maske in masken)
      () {
        final bezug = math.max(_linear(maske.clamp(0.0, 1.0)), 1e-6);
        final tafel = Float64List(stufen);
        for (var v = 0; v < stufen; v++) {
          final t = _linear(v / (stufen - 1)) / bezug;
          tafel[v] = t >= 1 ? 0 : _dichte(t);
        }
        return tafel;
      }(),
  ];
}

/// Rot, Grün und Blau zu einer Helligkeit (Rec. 709, linear).
const _anteile = [0.2126, 0.7152, 0.0722];

/// Je Kanal: Wert des Scans → linearer Anteil an der Helligkeit, schon
/// geteilt durch die Helligkeit der Maske.
List<Float64List> _helligkeitstafeln(int stufen, Filmmaske m) {
  final bezug = math.max(
    _anteile[0] * _linear(m.r.clamp(0.0, 1.0)) +
        _anteile[1] * _linear(m.g.clamp(0.0, 1.0)) +
        _anteile[2] * _linear(m.b.clamp(0.0, 1.0)),
    1e-6,
  );
  return [
    for (final anteil in _anteile)
      () {
        final tafel = Float64List(stufen);
        for (var v = 0; v < stufen; v++) {
          tafel[v] = anteil * _linear(v / (stufen - 1)) / bezug;
        }
        return tafel;
      }(),
  ];
}

/// Misst Schwarz- und Weisspunkt im Bild – ohne die äusseren 5 % jeder
/// Seite, dort liegen Filmrand, Perforation und Halter.
Negativpunkte messeNegativpunkte(
  img.Image bild,
  Filmmaske maske, {
  required bool schwarzweiss,
}) {
  final b = _lesbar(bild);
  final (:werte, :kanaele, :stufen) = _roh(b);
  const faecher = 4500; // Dichte 0..4,5 in Tausendsteln
  final verteilungen = [
    for (var k = 0; k < (schwarzweiss ? 1 : 3); k++) Int32List(faecher + 1),
  ];
  final randX = b.width >= 40 ? (b.width * 0.05).floor() : 0;
  final randY = b.height >= 40 ? (b.height * 0.05).floor() : 0;
  final schritt = _schritt(b.width - 2 * randX, b.height - 2 * randY);
  final dichten = schwarzweiss ? null : _dichtetafeln(stufen, maske);
  final hell = schwarzweiss ? _helligkeitstafeln(stufen, maske) : null;
  var n = 0;
  int fach(double d) => (d * 1000).round().clamp(0, faecher);
  for (var y = randY; y < b.height - randY; y += schritt) {
    for (var x = randX; x < b.width - randX; x += schritt) {
      final i = (y * b.width + x) * kanaele;
      if (hell != null) {
        final t =
            hell[0][werte[i]] + hell[1][werte[i + 1]] + hell[2][werte[i + 2]];
        verteilungen[0][fach(t >= 1 ? 0 : _dichte(t))]++;
      } else {
        for (var k = 0; k < 3; k++) {
          verteilungen[k][fach(dichten![k][werte[i + k]])]++;
        }
      }
      n++;
    }
  }
  if (n == 0) return const Negativpunkte(0, [1, 1, 1]);
  double anteil(Int32List v, double p) {
    final ziel = math.max(1, (n * p).round());
    var summe = 0;
    for (var f = 0; f <= faecher; f++) {
      summe += v[f];
      if (summe >= ziel) return f / 1000;
    }
    return faecher / 1000;
  }

  final tief = [for (final v in verteilungen) anteil(v, _ausreisser)];
  final hoch = [for (final v in verteilungen) anteil(v, 1 - _ausreisser)];
  final schwarz = tief.reduce((a, c) => a + c) / tief.length;
  return Negativpunkte(schwarz, [
    for (var k = 0; k < 3; k++)
      math.max(hoch[schwarzweiss ? 0 : k], schwarz + 0.05),
  ]);
}

/// Kehrt ein Negativ um. Ohne [punkte] misst das Bild sie selbst; die
/// Vorschau gibt die ihren mit, damit das volle Bild genauso wird.
img.Image kehreNegativUm(
  img.Image bild,
  Negativeinstellungen e, {
  Negativpunkte? punkte,
}) {
  final b = _lesbar(bild);
  final p =
      punkte ?? messeNegativpunkte(b, e.maske, schwarzweiss: e.schwarzweiss);
  final (:werte, :kanaele, :stufen) = _roh(b);

  // Die Regler verschieben die gemessenen Punkte um einen Anteil des
  // Umfangs.
  final umfang = p.weiss.map((w) => w - p.schwarz).reduce((a, c) => a + c) / 3;
  final schwarz = p.schwarz + e.schwarz.clamp(-0.5, 0.5) * umfang;
  final weiss = [
    for (final w in p.weiss)
      math.max(w - e.weiss.clamp(-0.5, 0.5) * (w - p.schwarz), schwarz + 0.05),
  ];
  // Der Belichtungsumfang der Szene in Blenden, wie der Film ihn abbildet.
  final mittel =
      weiss.map((w) => w - schwarz).reduce((a, c) => a + c) / weiss.length;
  final blenden = (mittel / (_filmgamma * math.log(2) / math.ln10)).clamp(
    4.0,
    10.0,
  );
  final boden = math.pow(2, -blenden).toDouble();
  int ausgabe(double dichte, double weisspunkt) {
    final t = ((dichte - schwarz) / (weisspunkt - schwarz)).clamp(0.0, 1.0);
    final linear = (math.pow(2, blenden * (t - 1)) - boden) / (1 - boden);
    return (_kodiert(linear.clamp(0.0, 1.0)) * 255).round();
  }

  final ziel = img.Image(width: b.width, height: b.height);
  final aus = ziel.toUint8List();
  final punkteZahl = b.width * b.height;
  if (e.schwarzweiss) {
    final hell = _helligkeitstafeln(stufen, e.maske);
    // Die Helligkeit fein gestuft auf das Ergebnis: 65 536 Stufen reichen
    // bis zur Dichte 4,8 ohne sichtbare Treppen.
    const stufenT = 65536;
    final tafel = Uint8List(stufenT);
    for (var s = 0; s < stufenT; s++) {
      final t = s / (stufenT - 1);
      tafel[s] = ausgabe(t >= 1 ? 0 : _dichte(t), weiss[0]);
    }
    for (var i = 0, j = 0; i < punkteZahl; i++, j += 3) {
      final q = i * kanaele;
      final t =
          hell[0][werte[q]] + hell[1][werte[q + 1]] + hell[2][werte[q + 2]];
      final grau = tafel[(t.clamp(0.0, 1.0) * (stufenT - 1)).round()];
      aus[j] = grau;
      aus[j + 1] = grau;
      aus[j + 2] = grau;
    }
  } else {
    final dichten = _dichtetafeln(stufen, e.maske);
    final tafeln = [
      for (var k = 0; k < 3; k++)
        Uint8List.fromList([
          for (var v = 0; v < stufen; v++) ausgabe(dichten[k][v], weiss[k]),
        ]),
    ];
    final r = tafeln[0], g = tafeln[1], bl = tafeln[2];
    for (var i = 0, j = 0; i < punkteZahl; i++, j += 3) {
      final q = i * kanaele;
      aus[j] = r[werte[q]];
      aus[j + 1] = g[werte[q + 1]];
      aus[j + 2] = bl[werte[q + 2]];
    }
  }
  return ziel;
}
