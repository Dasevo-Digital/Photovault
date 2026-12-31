/// **Szenenwechsel in einem Videoband finden (#762)** – für Bänder ohne
/// Aufnahmezeit je Bild: VHS, Video8 und Hi8, auch über einen DV-Wandler
/// eingespielt.
///
/// Gerechnet wird auf winzigen Proben (32 × 24 Bildpunkte), wie sie ffmpeg
/// für jedes Bild liefert und AVFoundation für einzelne Stellen. So klein
/// ist das Bandrauschen weggemittelt, und was bleibt, ist der Bildaufbau.
/// Zwei Zeichen trennen Aufnahmen:
///
///   * **Schwarzbild** – viele Kameras blenden beim Anhalten ab oder
///     nehmen ein paar dunkle Bilder auf; die Szene danach beginnt mit
///     dem ersten Bild, das nicht mehr schwarz ist (wie `blackdetect`).
///   * **Harter Schnitt** – zwei aufeinanderfolgende Proben unterscheiden
///     sich viel stärker als ihre Nachbarn untereinander (wie `scdet`,
///     aber am Umfeld gemessen statt an einer festen Schwelle): Ein
///     Schwenk ändert jedes Bild ein wenig, ein Schnitt eins sehr.
///
/// Daneben steht hier, was die Datumseinblendung eines Camcorders lesbar
/// macht ([datumAusEinblendung]).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Grösse einer Probe in Bildpunkten.
const probeBreite = 32;
const probeHoehe = 24;

/// Bytes einer Probe (RGB).
const probeBytes = probeBreite * probeHoehe * 3;

/// Eine Probe aus einem Standbild (JPEG o. ä.), oder `null`.
Uint8List? probeAusBild(Uint8List bytes) {
  final bild = img.decodeImage(bytes);
  if (bild == null) return null;
  final klein = img.copyResize(
    bild,
    width: probeBreite,
    height: probeHoehe,
    interpolation: img.Interpolation.average,
  );
  final rgb = Uint8List(probeBytes);
  var i = 0;
  for (var y = 0; y < probeHoehe; y++) {
    for (var x = 0; x < probeBreite; x++) {
      final p = klein.getPixel(x, y);
      rgb[i++] = p.r.toInt();
      rgb[i++] = p.g.toInt();
      rgb[i++] = p.b.toInt();
    }
  }
  return rgb;
}

/// Ob eine Probe schwarz ist: fast alle Bildpunkte dunkel (wie
/// `blackdetect` mit `pix_th` 0,1 und `pic_th` 0,96).
bool istSchwarzbild(Uint8List rgb) {
  var dunkel = 0;
  final n = rgb.length ~/ 3;
  for (var i = 0; i < rgb.length; i += 3) {
    final y = 0.299 * rgb[i] + 0.587 * rgb[i + 1] + 0.114 * rgb[i + 2];
    if (y < 32) dunkel++;
  }
  return dunkel >= n * 0.96;
}

/// Wie verschieden zwei Proben sind, 0 bis 1: der Mittelwert aus dem
/// Unterschied Bildpunkt für Bildpunkt und dem der Farbverteilung. Das
/// eine schlägt bei Bewegung an, das andere bei einem Lichtwechsel – erst
/// zusammen unterscheiden sie einen Schnitt von einem Schwenk.
double bildunterschied(Uint8List a, Uint8List b) {
  assert(a.length == b.length);
  var summe = 0;
  for (var i = 0; i < a.length; i++) {
    summe += (a[i] - b[i]).abs();
  }
  final punkte = summe / (a.length * 255);
  const faecher = 16;
  final ha = List<int>.filled(faecher * 3, 0);
  final hb = List<int>.filled(faecher * 3, 0);
  for (var i = 0; i < a.length; i++) {
    final kanal = i % 3;
    ha[kanal * faecher + (a[i] * faecher >> 8)]++;
    hb[kanal * faecher + (b[i] * faecher >> 8)]++;
  }
  var verteilung = 0;
  for (var i = 0; i < ha.length; i++) {
    verteilung += (ha[i] - hb[i]).abs();
  }
  final farben = verteilung / (2 * a.length);
  return (math.min(1, punkte * 2) + farben) / 2;
}

/// Die Proben eines Bandes in der Reihenfolge der Zeit – je Probe ihr
/// Zeitpunkt, ob sie schwarz ist, und wie sehr sie sich von der vorigen
/// unterscheidet. Die Proben selbst werden nicht aufgehoben: Bei drei
/// Stunden Band in voller Bildrate wären es 600 MB.
class Bildverlauf {
  final zeiten = <double>[];
  final unterschiede = <double>[];
  final schwarz = <bool>[];
  Uint8List? _vorige;

  int get laenge => zeiten.length;

  void fuegeHinzu(double zeit, Uint8List probe) {
    final vorige = _vorige;
    zeiten.add(zeit);
    unterschiede.add(vorige == null ? 0 : bildunterschied(vorige, probe));
    schwarz.add(istSchwarzbild(probe));
    _vorige = probe;
  }
}

/// Wie leicht ein Schnitt erkannt wird.
enum Empfindlichkeit { gering, mittel, hoch }

/// Eine gefundene Grenze zwischen zwei Szenen.
class Szenengrenze {
  const Szenengrenze(this.zeit, this.probe, {required this.nachSchwarz});

  /// Wo die neue Szene beginnt: der Zeitpunkt der ersten Probe, die zu ihr
  /// gehört.
  final double zeit;

  /// Die Nummer dieser Probe im [Bildverlauf].
  final int probe;

  /// Ob die Grenze das Ende eines Schwarzbildes ist (sonst ein Schnitt).
  final bool nachSchwarz;
}

/// Die Grenzen zwischen den Szenen in [v].
///
/// Ein Schnitt muss zugleich deutlich sein (mindestens `boden`) und sich
/// abheben: das `faktor`-fache des mittleren Unterschieds in einem Fenster
/// um ihn herum. Von zwei Grenzen, die näher als [mindestlaenge] Sekunden
/// beieinanderliegen, bleibt die erste; Schwarzbilder am Anfang und am Ende
/// trennen nichts ab.
List<Szenengrenze> szenengrenzenIm(
  Bildverlauf v, {
  Empfindlichkeit empfindlichkeit = Empfindlichkeit.mittel,
  double mindestlaenge = 1.5,
  double? dauer,
}) {
  final (boden, faktor) = switch (empfindlichkeit) {
    Empfindlichkeit.gering => (0.30, 4.0),
    Empfindlichkeit.mittel => (0.18, 3.0),
    Empfindlichkeit.hoch => (0.10, 2.2),
  };
  final n = v.laenge;
  final kandidaten = <Szenengrenze>[];
  // Schwarzbilder: Die neue Szene beginnt mit der ersten hellen Probe.
  final amSchwarz = List<bool>.filled(n, false);
  var i = 0;
  while (i < n) {
    if (!v.schwarz[i]) {
      i++;
      continue;
    }
    final anfang = i;
    while (i < n && v.schwarz[i]) {
      i++;
    }
    // Die Übergänge in und aus dem Schwarz sind keine Schnitte mehr.
    amSchwarz[anfang] = true;
    if (i < n) amSchwarz[i] = true;
    if (anfang > 0 && i < n) {
      kandidaten.add(Szenengrenze(v.zeiten[i], i, nachSchwarz: true));
    }
  }
  const fenster = 12;
  for (var k = 1; k < n; k++) {
    if (amSchwarz[k] || v.schwarz[k]) continue;
    final d = v.unterschiede[k];
    if (d < boden) continue;
    // Nur der höchste Punkt eines Übergangs, der sich über zwei Proben
    // zieht (Halbbilder, Überblendung).
    if (k > 1 && v.unterschiede[k - 1] > d) continue;
    if (k + 1 < n && v.unterschiede[k + 1] >= d) continue;
    var summe = 0.0, zahl = 0;
    for (
      var j = math.max(1, k - fenster);
      j <= math.min(n - 1, k + fenster);
      j++
    ) {
      if ((j - k).abs() <= 1) continue;
      summe += v.unterschiede[j];
      zahl++;
    }
    final umfeld = zahl == 0 ? 0.0 : summe / zahl;
    if (d >= faktor * (umfeld + 0.01)) {
      kandidaten.add(Szenengrenze(v.zeiten[k], k, nachSchwarz: false));
    }
  }
  kandidaten.sort((a, b) => a.zeit.compareTo(b.zeit));
  final ende = dauer ?? (n == 0 ? 0.0 : v.zeiten.last);
  final grenzen = <Szenengrenze>[];
  for (final g in kandidaten) {
    final vorher = grenzen.isEmpty ? 0.0 : grenzen.last.zeit;
    if (g.zeit - vorher < mindestlaenge) continue;
    grenzen.add(g);
  }
  while (grenzen.isNotEmpty && ende - grenzen.last.zeit < mindestlaenge) {
    grenzen.removeLast();
  }
  return grenzen;
}

/// Ein Datum aus der Einblendung eines Camcorders, wie die Texterkennung
/// sie liest – oder `null`.
///
/// Gängige Formen: `15.7.1994`, `15. 7. 94`, `1994. 7. 15` (japanische
/// Geräte), `JUL 15 1994`, `15 JUL 1994`, `7/15/1994` (Schrägstrich:
/// Monat zuerst, ausser der erste Wert passt nicht als Monat). Eine
/// zweistellige Jahreszahl ab 70 gilt als 19xx, sonst 20xx. Ein Datum in
/// der Zukunft oder vor 1950 ist ein Lesefehler.
DateTime? datumAusEinblendung(String text, {DateTime? heute}) {
  final jetzt = heute ?? DateTime.now();
  final t = text.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
  int jahr(String s) {
    final j = int.parse(s);
    if (s.length == 2) return j >= 70 ? 1900 + j : 2000 + j;
    return j;
  }

  DateTime? gueltig(int j, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31 || j < 1950) return null;
    final datum = DateTime(j, m, d);
    if (datum.month != m || datum.day != d) return null;
    if (datum.isAfter(jetzt)) return null;
    return datum;
  }

  const monate = {
    'JAN': 1, 'FEB': 2, 'MAR': 3, 'MÄR': 3, 'MRZ': 3, 'APR': 4, //
    'MAY': 5, 'MAI': 5, 'JUN': 6, 'JUL': 7, 'AUG': 8, 'SEP': 9,
    'OCT': 10, 'OKT': 10, 'NOV': 11, 'DEC': 12, 'DEZ': 12,
  };
  final monat = monate.keys.join('|');
  for (final m in RegExp(
    // `(?!\d)`: In „15 JUL 1994“ ist „JUL 1994“ nicht der 19. Juli 94.
    '\\b($monat)[A-Z\u00C4]*\\.? ?(\\d{1,2})(?!\\d)(?:ST|ND|RD|TH)?[ ,.]* ?'
    '(\\d{4}|\\d{2})\\b',
  ).allMatches(t)) {
    final d = gueltig(
      jahr(m.group(3)!),
      monate[m.group(1)!]!,
      int.parse(m.group(2)!),
    );
    if (d != null) return d;
  }
  for (final m in RegExp(
    '\\b(\\d{1,2})\\.? ?($monat)[A-Z\u00C4]*\\.? ?(\\d{4}|\\d{2})\\b',
  ).allMatches(t)) {
    final d = gueltig(
      jahr(m.group(3)!),
      monate[m.group(2)!]!,
      int.parse(m.group(1)!),
    );
    if (d != null) return d;
  }
  // Jahr zuerst: 1994. 7. 15 oder 1994-07-15.
  for (final m in RegExp(
    r'\b(\d{4}) ?[./-] ?(\d{1,2}) ?[./-] ?(\d{1,2})\b',
  ).allMatches(t)) {
    final d = gueltig(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
    );
    if (d != null) return d;
  }
  for (final m in RegExp(
    r'\b(\d{1,2}) ?([./-]) ?(\d{1,2}) ?[./-] ?(\d{4}|\d{2})\b',
  ).allMatches(t)) {
    final a = int.parse(m.group(1)!);
    final b = int.parse(m.group(3)!);
    final j = jahr(m.group(4)!);
    // Mit Punkt Tag zuerst, mit Schrägstrich Monat zuerst – ausser es
    // geht nur andersherum.
    final monatZuerst = m.group(2) == '/' ? a <= 12 : a <= 12 && b > 12;
    final d = monatZuerst ? gueltig(j, a, b) : gueltig(j, b, a);
    if (d != null) return d;
  }
  return null;
}
