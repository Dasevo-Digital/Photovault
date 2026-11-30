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
List<({String kopie, String original, double aehnlichkeit})> kopiepaare(
  Kopiesuche suche,
) {
  double verhaeltnis(Kopiebild b) => b.breite / b.hoehe;
  final originale = [...suche.originale]
    ..sort((a, b) => verhaeltnis(a).compareTo(verhaeltnis(b)));
  final verhaeltnisse = [for (final o in originale) verhaeltnis(o)];
  int ersterAb(double wert) {
    var lo = 0, hi = verhaeltnisse.length;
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

  final ergebnis = <({String kopie, String original, double aehnlichkeit})>[];
  for (final k in suche.kopien) {
    final r = verhaeltnis(k);
    final treffer = <({String original, double aehnlichkeit})>[];
    // Etwas weiter als der Spielraum; genau prüft kopieMassePassen.
    for (var i = ersterAb(r * 0.98); i < originale.length; i++) {
      if (verhaeltnisse[i] > r * 1.02) break;
      final o = originale[i];
      if (o.id == k.id ||
          !kopieMassePassen(k.breite, k.hoehe, o.breite, o.hoehe)) {
        continue;
      }
      final s = skalarprodukt(k.vektor, o.vektor);
      if (s >= kopieClipSchwelle) {
        treffer.add((original: o.id, aehnlichkeit: s));
      }
    }
    treffer.sort((a, b) => b.aehnlichkeit.compareTo(a.aehnlichkeit));
    for (final t in treffer.take(kopieKandidatenJeKopie)) {
      ergebnis.add((
        kopie: k.id,
        original: t.original,
        aehnlichkeit: t.aehnlichkeit,
      ));
    }
  }
  return ergebnis;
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
