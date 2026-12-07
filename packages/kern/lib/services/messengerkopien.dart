import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../db/database.dart' show kopieMassePassen;

/// Woran Photo Vault eine Messenger-Kopie erkennt (#513) – ohne Datenbank,
/// damit es sich im eigenen Isolate rechnen und für sich prüfen lässt.
///
/// Zwei Stufen, beide an einer echten Bibliothek eingestellt (7847 Bilder
/// mit Einbettung, 981 ohne Kamera und Ort, darunter 20 echte Kopien):
///
/// 1. **Vorauswahl über die Bildeinbettung** ([kopieClipSchwelle]). Allein
///    trennt sie nicht: Die schwächste echte Kopie kam auf 0,94, zwei
///    verschiedene Fotos derselben alten Kamera auf 0,93.
/// 2. **Pixelabdruck** ([pixelabdruck], [kopiePixelSchwelle]): 32 × 32
///    Graustufen, auf Mittelwert 0 und Streuung 1 gebracht, verglichen als
///    Korrelation. Alle 20 echten Kopien lagen bei 0,997 oder mehr, das
///    ähnlichste andere Bild bei 0,72. Helligkeit und Kontrast spielen
///    keine Rolle, etwa wenn der Messenger ein HDR-Foto abflacht.

/// Ab dieser Ähnlichkeit der Bildeinbettungen kommt ein Paar in die
/// zweite Stufe.
const kopieClipSchwelle = 0.90;

/// Ab dieser Korrelation der Pixelabdrücke gilt eine Datei als Kopie.
const kopiePixelSchwelle = 0.98;

/// So viele Originale je Kopie gehen in die zweite Stufe – die ähnlichsten
/// nach der Einbettung. Bei einer Serie liegen mehrere nah beieinander,
/// und erst der Pixelabdruck sagt, welches es ist.
const kopieKandidatenJeKopie = 3;

/// Seitenlänge des Pixelabdrucks.
const pixelabdruckSeite = 32;

/// Ein Bild für [kopiepaare]: Kennung, Masse und Einbettung.
typedef Kopiebild = ({String id, int breite, int hoehe, Float32List vektor});

/// Eingabe für [kopiepaare] – eine Klasse, weil `berechne` genau ein
/// Argument an das Isolate gibt.
class Kopiesuche {
  const Kopiesuche(this.kopien, this.originale);

  final List<Kopiebild> kopien;
  final List<Kopiebild> originale;
}

/// Zu jeder Kopie die bis zu [kopieKandidatenJeKopie] ähnlichsten
/// Originale ab [kopieClipSchwelle], deren Masse passen
/// ([kopieMassePassen]), die ähnlichsten zuerst.
///
/// Die Originale liegen nach Seitenverhältnis sortiert: Für eine Kopie
/// zählen nur die im Spielraum ihres Verhältnisses, und die findet eine
/// Binärsuche. Die Einbettungen sind L2-normiert, die Ähnlichkeit ist also
/// das Skalarprodukt.
///
/// **Schnell, mit demselben Ergebnis (#536).** Über die ganze Bibliothek
/// sind das zig Millionen Skalarprodukte. Bisher rechnete jedes Wert für
/// Wert in `double` ([skalarprodukt]), an 6000 Kopien gegen 40 000
/// Originale 25 s lang. Jetzt überschlägt es eine Rechnung mit vier Werten
/// auf einmal (`Float32x4`): Vier Kopien mit demselben Spielraum gehen
/// zusammen durch die Originale, und die Originale kommen in Kacheln, die
/// im Zwischenspeicher des Prozessors bleiben, solange alle Kopien sie
/// durchgehen. In `float` summiert liegt der Überschlag bei normierten
/// Vektoren höchstens etwa 1e-5 neben dem genauen Wert, und
/// [_ueberschlagSpielraum] lässt das Hundertfache: Was darunter bleibt,
/// erreicht die Schwelle nicht. Jedes andere Paar rechnet [skalarprodukt]
/// wie bisher nach, und nur dessen Wert entscheidet und steht im Ergebnis.
/// Vektoren, für die die Abschätzung nicht gilt (nicht normiert, verdorben,
/// andere Länge), rechnen gleich genau.
///
/// Ein Nachbarschaftsverfahren (LSH) wäre schneller, verlöre aber Paare,
/// die knapp über der Schwelle liegen; deshalb keines.
List<({String kopie, String original, double aehnlichkeit})> kopiepaare(
  Kopiesuche suche,
) {
  double verhaeltnis(Kopiebild b) => b.breite / b.hoehe;
  final originale = [...suche.originale]
    ..sort((a, b) => verhaeltnis(a).compareTo(verhaeltnis(b)));
  final n = originale.length;
  final verhaeltnisse = Float64List(n);
  for (var i = 0; i < n; i++) {
    verhaeltnisse[i] = verhaeltnis(originale[i]);
  }
  int ersterAb(double wert) {
    var lo = 0, hi = n;
    while (lo < hi) {
      final mitte = (lo + hi) >> 1;
      if (verhaeltnisse[mitte] < wert) {
        lo = mitte + 1;
      } else {
        hi = mitte;
      }
    }
    return lo;
  }

  // Ein Verhältnis aus 0/0 sortiert `compareTo` ans Ende. Dort bricht die
  // Schleife über den Spielraum nie ab, sie läuft bis zum letzten Original.
  var zahlenBis = n;
  while (zahlenBis > 0 && verhaeltnisse[zahlenBis - 1].isNaN) {
    zahlenBis--;
  }
  int ersterUeber(double wert, int ab) {
    var lo = ab, hi = zahlenBis;
    while (lo < hi) {
      final mitte = (lo + hi) >> 1;
      if (verhaeltnisse[mitte] > wert) {
        hi = mitte;
      } else {
        lo = mitte + 1;
      }
    }
    return lo < zahlenBis ? lo : n;
  }

  final kopien = suche.kopien;
  final m = kopien.length;
  // Je Kopie die Originale im Spielraum ihres Verhältnisses: [von, bis).
  final von = Int32List(m);
  final bis = Int32List(m);
  for (var k = 0; k < m; k++) {
    final r = verhaeltnis(kopien[k]);
    // Etwas weiter als der Spielraum; genau prüft kopieMassePassen.
    von[k] = ersterAb(r * 0.98);
    bis[k] = ersterUeber(r * 1.02, von[k]);
  }

  // Die Länge der Einbettungen; was davon abweicht, rechnet genau.
  final laengen = <int, int>{};
  for (final o in originale) {
    laengen.update(o.vektor.length, (z) => z + 1, ifAbsent: () => 1);
  }
  var dim = 0, haeufigste = 0;
  for (final MapEntry(key: laenge, value: zahl) in laengen.entries) {
    if (zahl > haeufigste) {
      dim = laenge;
      haeufigste = zahl;
    }
  }
  final vierer = (dim + 3) >> 2;

  final treffer = List<List<({String original, double aehnlichkeit})>?>.filled(
    m,
    null,
  );
  void genau(int k, int i) {
    final s = skalarprodukt(kopien[k].vektor, originale[i].vektor);
    if (s >= kopieClipSchwelle) {
      (treffer[k] ??= []).add((original: originale[i].id, aehnlichkeit: s));
    }
  }

  // Die Kopien für den Überschlag umgeschrieben; die übrigen gleich genau.
  final reihe = <int>[];
  final kopien4 = List<Float32x4List?>.filled(m, null);
  for (var k = 0; k < m; k++) {
    if (von[k] >= bis[k]) continue;
    final v = Float32x4List(vierer);
    if (_fuelle(v, kopien[k].vektor, dim)) {
      kopien4[k] = v;
      reihe.add(k);
      continue;
    }
    for (var i = von[k]; i < bis[k]; i++) {
      if (_passt(kopien[k], originale[i])) genau(k, i);
    }
  }
  // Kopien mit demselben Spielraum nebeneinander, in Vierergruppen.
  reihe.sort((a, b) => von[a] != von[b] ? von[a] - von[b] : bis[a] - bis[b]);
  final leer = Float32x4List(vierer);
  final gruppen = [
    for (var a = 0; a < reihe.length; a += 4)
      _Vierergruppe([
        for (var j = a; j < a + 4; j++)
          if (j < reihe.length)
            (
              kopie: reihe[j],
              von: von[reihe[j]],
              bis: bis[reihe[j]],
              vektor: kopien4[reihe[j]]!,
            )
          else
            (kopie: -1, von: 0, bis: 0, vektor: leer),
      ]),
  ];

  // Jedes Original wird beim ersten Gebrauch in seine Kachel geschrieben:
  // 0 noch nicht, 1 bereit, 2 nur genau zu rechnen.
  const unten = kopieClipSchwelle - _ueberschlagSpielraum;
  final stand = Uint8List(n);
  final kachel = [
    for (var t = 0; t < math.min(_kachel, n); t++) Float32x4List(vierer),
  ];
  for (var anfang = 0; anfang < n; anfang += _kachel) {
    final ende = math.min(anfang + _kachel, n);
    for (final g in gruppen) {
      if (g.lo >= ende || g.hi <= anfang) continue;
      final k0 = g.k0, k1 = g.k1, k2 = g.k2, k3 = g.k3;
      final bisHier = math.min(g.hi, ende);
      for (var i = math.max(g.lo, anfang); i < bisHier; i++) {
        final o = originale[i];
        final p0 = i >= g.v0 && i < g.b0 && _passt(kopien[g.g0], o);
        final p1 = i >= g.v1 && i < g.b1 && _passt(kopien[g.g1], o);
        final p2 = i >= g.v2 && i < g.b2 && _passt(kopien[g.g2], o);
        final p3 = i >= g.v3 && i < g.b3 && _passt(kopien[g.g3], o);
        if (!(p0 || p1 || p2 || p3)) continue;
        final o4 = kachel[i - anfang];
        if (stand[i] == 0) stand[i] = _fuelle(o4, o.vektor, dim) ? 1 : 2;
        if (stand[i] == 2) {
          if (p0) genau(g.g0, i);
          if (p1) genau(g.g1, i);
          if (p2) genau(g.g2, i);
          if (p3) genau(g.g3, i);
          continue;
        }
        var s0 = Float32x4.zero();
        var s1 = Float32x4.zero();
        var s2 = Float32x4.zero();
        var s3 = Float32x4.zero();
        for (var j = 0; j < vierer; j++) {
          final x = o4[j];
          s0 += k0[j] * x;
          s1 += k1[j] * x;
          s2 += k2[j] * x;
          s3 += k3[j] * x;
        }
        if (p0 && !(s0.x + s0.y + s0.z + s0.w < unten)) genau(g.g0, i);
        if (p1 && !(s1.x + s1.y + s1.z + s1.w < unten)) genau(g.g1, i);
        if (p2 && !(s2.x + s2.y + s2.z + s2.w < unten)) genau(g.g2, i);
        if (p3 && !(s3.x + s3.y + s3.z + s3.w < unten)) genau(g.g3, i);
      }
    }
  }

  final ergebnis = <({String kopie, String original, double aehnlichkeit})>[];
  for (var k = 0; k < m; k++) {
    final liste = treffer[k];
    if (liste == null) continue;
    liste.sort((a, b) => b.aehnlichkeit.compareTo(a.aehnlichkeit));
    for (final t in liste.take(kopieKandidatenJeKopie)) {
      ergebnis.add((
        kopie: kopien[k].id,
        original: t.original,
        aehnlichkeit: t.aehnlichkeit,
      ));
    }
  }
  return ergebnis;
}

/// So weit darf der Überschlag in [kopiepaare] unter der Schwelle liegen,
/// und das Paar wird trotzdem genau nachgerechnet – das Hundertfache des
/// Rundungsfehlers bei 512 normierten Werten.
const _ueberschlagSpielraum = 1e-3;

/// So viele Originale gehen in [kopiepaare] auf einmal durch alle Kopien:
/// bei 512 Werten 1 MB.
const _kachel = 512;

/// Vier Kopien, die in [kopiepaare] zusammen durch die Originale gehen.
/// Eine leere Stelle hat die Kopie -1 und einen leeren Spielraum.
class _Vierergruppe {
  _Vierergruppe(
    List<({int kopie, int von, int bis, Float32x4List vektor})> glieder,
  ) : g0 = glieder[0].kopie,
      g1 = glieder[1].kopie,
      g2 = glieder[2].kopie,
      g3 = glieder[3].kopie,
      v0 = glieder[0].von,
      v1 = glieder[1].von,
      v2 = glieder[2].von,
      v3 = glieder[3].von,
      b0 = glieder[0].bis,
      b1 = glieder[1].bis,
      b2 = glieder[2].bis,
      b3 = glieder[3].bis,
      k0 = glieder[0].vektor,
      k1 = glieder[1].vektor,
      k2 = glieder[2].vektor,
      k3 = glieder[3].vektor,
      lo = glieder
          .where((g) => g.kopie >= 0)
          .map((g) => g.von)
          .reduce(math.min),
      hi = glieder
          .where((g) => g.kopie >= 0)
          .map((g) => g.bis)
          .reduce(math.max);

  final int g0, g1, g2, g3;
  final int v0, v1, v2, v3;
  final int b0, b1, b2, b3;
  final Float32x4List k0, k1, k2, k3;

  /// Alle Originale, die eine der vier braucht: [lo, hi).
  final int lo, hi;
}

/// Ob die Kopie [k] zu [o] passen kann – dieselbe Prüfung wie bisher in
/// der Schleife von [kopiepaare].
bool _passt(Kopiebild k, Kopiebild o) =>
    o.id != k.id && kopieMassePassen(k.breite, k.hoehe, o.breite, o.hoehe);

/// Schreibt [v] für den Überschlag in [kopiepaare] nach [ziel] – immer als
/// Abschrift: Eine Sicht in einen fremden Puffer kann schief liegen, und
/// gemischt mit eigenen Listen rechnet die Schleife deutlich langsamer.
/// `false`, wenn der Überschlag für [v] nicht gilt: andere Länge als
/// [dim], nicht normiert oder verdorben.
bool _fuelle(Float32x4List ziel, Float32List v, int dim) {
  if (dim == 0 || v.length != dim) return false;
  var quadrate = 0.0;
  for (var i = 0; i < dim; i++) {
    quadrate += v[i] * v[i];
  }
  // Auch NaN und Unendlich fallen hier heraus.
  if (!(quadrate >= 0.98 && quadrate <= 1.02)) return false;
  Float32List.view(ziel.buffer, ziel.offsetInBytes).setRange(0, dim, v);
  return true;
}

/// Das Skalarprodukt zweier Einbettungen; `NaN`, wenn eine verdorben ist
/// (dann scheitert jeder Vergleich mit einer Schwelle).
double skalarprodukt(Float32List a, Float32List b) {
  if (a.length != b.length || a.isEmpty) return double.nan;
  var summe = 0.0;
  for (var i = 0; i < a.length; i++) {
    summe += a[i] * b[i];
  }
  return summe;
}

/// Der Pixelabdruck eines Bildes: [pixelabdruckSeite]² Graustufen, auf
/// Mittelwert 0 und Streuung 1 gebracht. `null` für ein einfarbiges Bild –
/// daran lässt sich nichts unterscheiden.
///
/// Verkleinert wird über den Mittelwert der Fläche, damit eine grosse und
/// eine kleine Fassung desselben Bildes denselben Abdruck geben.
Float64List? pixelabdruck(img.Image bild) {
  const n = pixelabdruckSeite;
  final klein = img.copyResize(
    bild,
    width: n,
    height: n,
    interpolation: img.Interpolation.average,
  );
  final werte = Float64List(n * n);
  var i = 0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final p = klein.getPixel(x, y);
      werte[i++] =
          0.299 * p.rNormalized + 0.587 * p.gNormalized + 0.114 * p.bNormalized;
    }
  }
  var mittel = 0.0;
  for (final w in werte) {
    mittel += w;
  }
  mittel /= werte.length;
  var streuung = 0.0;
  for (var j = 0; j < werte.length; j++) {
    werte[j] -= mittel;
    streuung += werte[j] * werte[j];
  }
  streuung = math.sqrt(streuung / werte.length);
  if (streuung < 1e-6) return null;
  for (var j = 0; j < werte.length; j++) {
    werte[j] /= streuung;
  }
  return werte;
}

/// Wie farbig ein Bild ist: die mittlere Abweichung der Farbkanäle
/// voneinander auf [pixelabdruckSeite]² Punkten, 0 für Graustufen.
///
/// Der Pixelabdruck sieht nur Helligkeit. Eine Schwarzweiss-Fassung ohne
/// Kameradaten gälte ihm deshalb als Kopie und verschwände hinter dem
/// Farbfoto – dabei ist sie eine Bearbeitung, und Messenger entfärben nie
/// ([kopieFarbeErhalten]).
double farbigkeit(img.Image bild) {
  const n = pixelabdruckSeite;
  final klein = img.copyResize(
    bild,
    width: n,
    height: n,
    interpolation: img.Interpolation.average,
  );
  var summe = 0.0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final p = klein.getPixel(x, y);
      final r = p.rNormalized, g = p.gNormalized, b = p.bNormalized;
      summe += ((r - g).abs() + (g - b).abs() + (b - r).abs()) / 3;
    }
  }
  return summe / (n * n);
}

/// Ob eine Kopie die Farbe ihres Originals behalten hat: Ist das Original
/// farbig, darf die Kopie nicht viel blasser sein.
bool kopieFarbeErhalten(double kopie, double original) =>
    original < 0.02 || kopie >= 0.5 * original;

/// Die Korrelation zweier Pixelabdrücke, von −1 bis 1.
double pixelaehnlichkeit(Float64List a, Float64List b) {
  var summe = 0.0;
  for (var i = 0; i < a.length; i++) {
    summe += a[i] * b[i];
  }
  return summe / a.length;
}
