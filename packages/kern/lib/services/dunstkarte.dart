import 'dart:math' as math;
import 'dart:typed_data';

/// **Dunst entfernen (#663): die Karte, aus der jeder Renderweg rechnet.**
///
/// Das Verfahren ist die Dunkelkanal-Schätzung von He, Sun und Tang
/// (2009): In einem dunstfreien Bild hat fast jede Stelle in ihrer
/// Umgebung einen Kanal nahe Schwarz – Schatten, satte Farben, dunkle
/// Flächen. Wo das nicht so ist, liegt Dunst darüber, und zwar umso mehr,
/// je heller dieser „Dunkelkanal“ ist. Daraus folgen das Dunstlicht `A`
/// (die Farbe des Dunstes) und je Stelle die Durchlässigkeit `t`; das
/// dunstfreie Bild ist dann `J = (I − A) / t + A`.
///
/// **Auf kleiner Fassung, kantentreu hochgerechnet.** Gerechnet wird auf
/// höchstens [dunstKartenKante] Punkten langer Kante. Die Durchlässigkeit
/// ist dort blockig (das Minimum über ein Fenster), und bilinear
/// hochgerechnet läge an jeder Kante zwischen Berg und Himmel ein Saum. Die
/// Karte trägt deshalb nicht `t` selbst, sondern die Beiwerte des schnellen
/// Führungsfilters (He und Sun, 2015): `t = a · G + b` mit der Helligkeit
/// `G` des Bildes **in voller Auflösung**. `a` und `b` sind glatt und
/// vertragen das Hochrechnen; die Kante kommt aus `G`.
///
/// Dieselbe Rechnung steht in `macos/Runner/Entwicklungseffekte.swift`
/// (Core Image) und `packages/server/web/entwickeln.js` (Browser); hier ist
/// die Fassung für den Shader-Weg (Linux, Windows, Handy) und die Tests.
/// Die Eingabe ist auf allen Wegen das Bild an derselben Stelle der Kette,
/// auf die Kartengrösse verkleinert, als sRGB mit 8 Bit.
class Dunstkarte {
  const Dunstkarte({
    required this.breite,
    required this.hoehe,
    required this.licht,
    required this.a,
    required this.b,
  });

  final int breite;
  final int hoehe;

  /// Das Dunstlicht `A`, linear, je Kanal in 0,05..1.
  final (double, double, double) licht;

  /// Die Beiwerte als RGBA-Bild in [breite] × [hoehe]: R das obere, G das
  /// untere Byte des 16-Bit-Werts ([kodiereDunstwert]), B 0, A deckend.
  ///
  /// Zwei Bytes statt eines: Der Wert reicht von −8 bis 8, und auf 8 Bit
  /// gerundet wiche `t` um bis zu drei Hundertstel ab – bei dichtem Dunst
  /// ein Zehntel der Helligkeit. Bilinear gefiltert bleibt die Summe
  /// `oben · 256 + unten` richtig, weil das Mitteln linear ist.
  final Uint8List a;
  final Uint8List b;
}

/// Lange Kante der Karte in Punkten.
const dunstKartenKante = 256;

/// Anteil des Dunkelkanals, den das Verfahren als Dunst deutet (ω bei He):
/// ein Rest bleibt, sonst wirkte die Ferne flach wie ausgeschnitten.
const dunstAnteil = 0.95;

/// Kleinste Helligkeit des Dunstlichts (linear), siehe [dunstkarte].
const dunstMindestLicht = 0.6;

/// Kleinste Durchlässigkeit beim Entfernen. Darunter verstärkte die
/// Rechnung vor allem Rauschen und Stufen im Himmel.
const dunstMindestDurchlass = 0.1;

/// Die Grösse der Karte für ein Bild von [breite] × [hoehe]: die lange
/// Kante höchstens [dunstKartenKante], das Seitenverhältnis gerundet wie
/// beim Verkleinern sonst. Alle Renderwege rechnen mit derselben Grösse.
(int, int) dunstKartenGroesse(int breite, int hoehe) {
  final lang = math.max(breite, hoehe);
  if (lang <= dunstKartenKante) return (breite, hoehe);
  final f = dunstKartenKante / lang;
  return (math.max(1, (breite * f).round()), math.max(1, (hoehe * f).round()));
}

/// Bildet einen Beiwert auf 16 Bit ab (−8..8 auf 0..65535).
int kodiereDunstwert(double v) =>
    ((v + 8) / 16 * 65535).round().clamp(0, 65535);

/// Die Umkehrung von [kodiereDunstwert] – wie der Shader sie rechnet.
double dekodiereDunstwert(int oben, int unten) =>
    (oben * 256 + unten) / 65535 * 16 - 8;

/// sRGB (0..1) nach linear, wie `srgbToLinear` in den Shadern.
double srgbNachLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

final _linear = Float64List.fromList([
  for (var i = 0; i < 256; i++) srgbNachLinear(i / 255),
]);

/// Rechnet die Karte aus [rgba] (sRGB, 8 Bit, [breite] × [hoehe], Zeile 0
/// oben). Das Bild soll schon die Grösse aus [dunstKartenGroesse] haben.
Dunstkarte dunstkarte(Uint8List rgba, int breite, int hoehe) {
  final n = breite * hoehe;
  final r = Float64List(n), g = Float64List(n), bl = Float64List(n);
  final fuehrung = Float64List(n);
  final dunkel = Float64List(n);
  for (var i = 0; i < n; i++) {
    final r8 = rgba[4 * i], g8 = rgba[4 * i + 1], b8 = rgba[4 * i + 2];
    r[i] = _linear[r8];
    g[i] = _linear[g8];
    bl[i] = _linear[b8];
    // Die Führung ist die Helligkeit der sRGB-Werte, nicht des linearen
    // Lichts: Dort hätten die Schatten kaum Streuung, und der Filter
    // fände ihre Kanten nicht.
    fuehrung[i] = (0.2126 * r8 + 0.7152 * g8 + 0.0722 * b8) / 255;
    dunkel[i] = math.min(r[i], math.min(g[i], bl[i]));
  }
  final lang = math.max(breite, hoehe);
  final fenster = math.max(1, (lang * 0.02).round());
  final dk = _minimum(dunkel, breite, hoehe, fenster);

  // Das Dunstlicht: der Mittelwert der Farben an den hellsten 0,1 % des
  // Dunkelkanals – dort ist der Dunst am dichtesten. Der Mittelwert statt
  // des einen hellsten Punkts, damit ein einzelnes Glanzlicht nicht den
  // Ausschlag gibt.
  final anzahl = math.max(1, (n * 0.001).ceil());
  final sortiert = Float64List.fromList(dk)..sort();
  final schwelle = sortiert[n - anzahl];
  var sr = 0.0, sg = 0.0, sb = 0.0, k = 0;
  for (var i = 0; i < n; i++) {
    if (dk[i] >= schwelle) {
      sr += r[i];
      sg += g[i];
      sb += bl[i];
      k++;
    }
  }
  // Dunst ist hell. Hat das Bild keine helle Stelle (kein Himmel, kein
  // Nebel), wäre das Dunstlicht die Farbe einer dunklen Fläche, und jede
  // Farbe daneben gälte als Dunst: Die Rechnung teilte durch fast nichts.
  // Darum wird es bis zur Helligkeit [dunstMindestLicht] angehoben, im
  // selben Farbton – ein Abendrot bleibt rot.
  var ar = sr / k, ag = sg / k, ab = sb / k;
  final hell = 0.2126 * ar + 0.7152 * ag + 0.0722 * ab;
  if (hell < dunstMindestLicht) {
    final f = dunstMindestLicht / math.max(hell, 1e-6);
    ar *= f;
    ag *= f;
    ab *= f;
  }
  double begrenzt(double v) => v.clamp(0.05, 1.0).toDouble();
  ar = begrenzt(ar);
  ag = begrenzt(ag);
  ab = begrenzt(ab);

  final normiert = Float64List(n);
  for (var i = 0; i < n; i++) {
    normiert[i] = math.min(r[i] / ar, math.min(g[i] / ag, bl[i] / ab));
  }
  // Minimum, danach Maximum über dasselbe Fenster (eine Öffnung): Das
  // Minimum allein trüge den dunklen Vordergrund um das Fenster in die
  // Ferne hinein, und über jeder Kante stünde ein heller Saum mit
  // stehengebliebenem Dunst. Das Maximum schiebt die Kante zurück; kleine
  // helle Dinge (ein weisses Haus) bleiben entfernt.
  final dn = _minimum(
    _minimum(normiert, breite, hoehe, fenster),
    breite,
    hoehe,
    fenster,
    groesstes: true,
  );
  final t = Float64List(n);
  for (var i = 0; i < n; i++) {
    t[i] = (1 - dunstAnteil * dn[i]).clamp(0.0, 1.0).toDouble();
  }

  // Der Führungsfilter, auf der kleinen Fassung. Das Fenster ist gross,
  // damit a und b glatt genug zum Hochrechnen sind; eps hält a in
  // gleichmässigen Flächen klein.
  final radius = math.max(1, (lang * 0.06).round());
  const eps = 1e-3;
  final gt = Float64List(n), gg = Float64List(n);
  for (var i = 0; i < n; i++) {
    gt[i] = fuehrung[i] * t[i];
    gg[i] = fuehrung[i] * fuehrung[i];
  }
  final mg = _kasten(fuehrung, breite, hoehe, radius);
  final mt = _kasten(t, breite, hoehe, radius);
  final mgt = _kasten(gt, breite, hoehe, radius);
  final mgg = _kasten(gg, breite, hoehe, radius);
  final ka = Float64List(n), kb = Float64List(n);
  for (var i = 0; i < n; i++) {
    final varianz = mgg[i] - mg[i] * mg[i];
    final kovarianz = mgt[i] - mg[i] * mt[i];
    ka[i] = kovarianz / (varianz + eps);
    kb[i] = mt[i] - ka[i] * mg[i];
  }
  final ma = _kasten(ka, breite, hoehe, radius);
  final mb = _kasten(kb, breite, hoehe, radius);

  Uint8List bild(Float64List werte) {
    final aus = Uint8List(4 * n);
    for (var i = 0; i < n; i++) {
      final v = kodiereDunstwert(werte[i]);
      aus[4 * i] = v >> 8;
      aus[4 * i + 1] = v & 0xff;
      aus[4 * i + 3] = 255;
    }
    return aus;
  }

  return Dunstkarte(
    breite: breite,
    hoehe: hoehe,
    licht: (ar, ag, ab),
    a: bild(ma),
    b: bild(mb),
  );
}

/// Die Durchlässigkeit an einer Stelle: die Karte, ausgewertet mit der
/// Helligkeit [fuehrung] (sRGB, 0..1) – wie im Shader, hier für die Tests.
double dunstDurchlass(Dunstkarte k, int x, int y, double fuehrung) {
  final i = 4 * (y * k.breite + x);
  final a = dekodiereDunstwert(k.a[i], k.a[i + 1]);
  final b = dekodiereDunstwert(k.b[i], k.b[i + 1]);
  return (a * fuehrung + b).clamp(0.0, 1.0).toDouble();
}

/// Das Minimum (mit [groesstes] das Maximum) über ein Quadrat mit
/// Halbmesser [r], getrennt nach Zeilen und Spalten (für ein Quadrat ist
/// das dasselbe). Am Rand wird das Fenster kürzer, nicht mit erfundenen
/// Werten aufgefüllt.
Float64List _minimum(
  Float64List quelle,
  int breite,
  int hoehe,
  int r, {
  bool groesstes = false,
}) {
  final start = groesstes ? double.negativeInfinity : double.infinity;
  final zeilen = Float64List(quelle.length);
  for (var y = 0; y < hoehe; y++) {
    final o = y * breite;
    for (var x = 0; x < breite; x++) {
      var m = start;
      final von = math.max(0, x - r), bis = math.min(breite - 1, x + r);
      for (var i = von; i <= bis; i++) {
        final v = quelle[o + i];
        if (groesstes ? v > m : v < m) m = v;
      }
      zeilen[o + x] = m;
    }
  }
  final aus = Float64List(quelle.length);
  for (var x = 0; x < breite; x++) {
    for (var y = 0; y < hoehe; y++) {
      var m = start;
      final von = math.max(0, y - r), bis = math.min(hoehe - 1, y + r);
      for (var i = von; i <= bis; i++) {
        final v = zeilen[i * breite + x];
        if (groesstes ? v > m : v < m) m = v;
      }
      aus[y * breite + x] = m;
    }
  }
  return aus;
}

/// Der Mittelwert über ein Quadrat mit Halbmesser [r], am Rand über den
/// Teil, der im Bild liegt – über laufende Summen, getrennt nach Zeilen
/// und Spalten.
Float64List _kasten(Float64List quelle, int breite, int hoehe, int r) {
  final zeilen = Float64List(quelle.length);
  final summe = Float64List(math.max(breite, hoehe) + 1);
  for (var y = 0; y < hoehe; y++) {
    final o = y * breite;
    for (var x = 0; x < breite; x++) {
      summe[x + 1] = summe[x] + quelle[o + x];
    }
    for (var x = 0; x < breite; x++) {
      final von = math.max(0, x - r), bis = math.min(breite - 1, x + r);
      zeilen[o + x] = (summe[bis + 1] - summe[von]) / (bis - von + 1);
    }
  }
  final aus = Float64List(quelle.length);
  for (var x = 0; x < breite; x++) {
    for (var y = 0; y < hoehe; y++) {
      summe[y + 1] = summe[y] + zeilen[y * breite + x];
    }
    for (var y = 0; y < hoehe; y++) {
      final von = math.max(0, y - r), bis = math.min(hoehe - 1, y + r);
      aus[y * breite + x] = (summe[bis + 1] - summe[von]) / (bis - von + 1);
    }
  }
  return aus;
}
