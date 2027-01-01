/// Fokus-Stapeln und Mittelwert-Stapel (#616): aus einer Reihe gleicher
/// Aufnahmen ein Bild – durchgehend scharf bzw. mit weniger Rauschen.
///
/// Beide richten die Aufnahmen vorher aus wie das HDR (Ward, Verschiebung
/// und leichte Drehung, siehe [richteReiheAus]); Bezug ist die mittlere
/// Aufnahme der Reihe.
///
/// **Fokus-Stapeln.** Eine Reihe mit wanderndem Fokus (Makro, Produkt,
/// Landschaft mit nahem Vordergrund) wird so verschmolzen, dass jede
/// Stelle aus der Aufnahme kommt, die dort am schärfsten ist. Das Mass der
/// Schärfe ist die örtliche Energie des Laplacefilters (Betrag auf leicht
/// geglätteter Helligkeit, über ein kleines Fenster gemittelt). Daraus
/// wird ein Gewicht, das die schärfste Aufnahme fast allein nimmt
/// (Verhältnis zur schärfsten hoch [_schaerfeExponent]); wo alle gleich
/// unscharf sind – eine glatte Fläche –, mischen sie sich, was dort das
/// Rauschen mindert statt das stärkste auszuwählen. Verschmolzen wird wie
/// beim HDR über Laplacepyramiden, damit an den Übergängen keine Säume
/// entstehen. Dafür wird jede Aufnahme einmal mehr gelesen: einmal für das
/// grösste Mass je Stelle, einmal zum Verschmelzen.
///
/// **Grenze: Fokusatmung.** Viele Objektive ändern beim Fokussieren den
/// Abbildungsmassstab um ein paar Prozent. Das Ausrichten gleicht nur
/// Verschiebung und Drehung aus; bei einer langen Reihe mit stark
/// atmendem Objektiv bleiben am Rand Doppelkanten.
///
/// **Mittelwert.** Jede Stelle ist das Mittel aller Aufnahmen, in linearem
/// Licht (ein Mittel der sRGB-Werte dunkelte helle Bewegung ab). Vom
/// Stativ oder ausgerichtet mindert das Rauschen um die Wurzel der Anzahl;
/// was sich bewegt – Wasser, Wolken, Menschen –, verwischt wie bei einer
/// langen Belichtung.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'ausrichtung.dart' show Lage;
import 'belichtungsfusion.dart';
import 'fehler.dart';
import 'raster.dart';

/// So viele Aufnahmen nimmt ein Stapel.
const stapelMindestens = 2;
const stapelHoechstens = 20;

/// So gross wird das Ergebnis höchstens.
const stapelHoechstensPixel = 24 * 1000 * 1000;

/// Mit dieser Potenz des Verhältnisses zur schärfsten Aufnahme geht eine
/// Aufnahme in das Fokus-Stapeln ein. Halb so scharf heisst damit ein
/// Gewicht von 1/64; gleich scharf zu gleichen Teilen.
const _schaerfeExponent = 6;

/// So viel wiegt jede Aufnahme mindestens. Wo keine Zeichnung zeigt (eine
/// ausgefressene Fläche), mischen sich alle zu gleichen Teilen. Nicht
/// kleiner: Das Verschmelzen teilt durch die Summe der Gewichte plus
/// 1e-12, und bei Gewichten in dieser Grösse käme eine weisse Fläche aus
/// zwei Aufnahmen nur mit zwei Dritteln ihrer Helligkeit heraus.
const _gewichtMindestens = 1e-6;

/// Was ein Stapel tut.
enum Stapelart { fokus, mittelwert }

/// Das Ergebnis und welchen Ausschnitt der ausgerichteten Aufnahmen es
/// zeigt.
class Stapelergebnis {
  const Stapelergebnis(this.bild, this.lagen, this.bezug, this.ausschnitt);

  final Farbbild bild;
  final List<Lage> lagen;
  final int bezug;
  final (int, int, int, int) ausschnitt;
}

/// Stapelt [anzahl] Aufnahmen, die [lade] der Reihe nach liefert, nach
/// [art]. [lade] darf jedes Mal neu dekodieren und wird je Aufnahme zwei-
/// (Mittelwert) bzw. dreimal (Fokus) gerufen; [ladeKlein] wie bei
/// [fuegeBelichtungen]. [fortschritt] meldet erledigte Schritte.
Stapelergebnis stapele(
  Stapelart art,
  int anzahl,
  Farbbild Function(int i) lade, {
  Kleinfassung Function(int i)? ladeKlein,
  bool ausrichten = true,
  bool drehung = true,
  int hoechstensPixel = stapelHoechstensPixel,
  void Function(int erledigt, int gesamt)? fortschritt,
}) {
  if (anzahl < stapelMindestens || anzahl > stapelHoechstens) {
    throw const Zusammenfuegefehler(Fuegegrund.anzahl);
  }
  final gesamt = (art == Stapelart.fokus ? 4 : 3) * anzahl;
  var erledigt = 0;
  void schritt() => fortschritt?.call(++erledigt, gesamt);

  final reihe = richteReiheAus(
    anzahl,
    lade,
    ladeKlein: ladeKlein,
    ausrichten: ausrichten,
    drehung: drehung,
    hoechstensPixel: hoechstensPixel,
    // Die mittlere der Reihe: Ihr sind die übrigen am ähnlichsten.
    waehleBezug: (hell) => (hell.length - 1) ~/ 2,
    schritt: schritt,
  );
  final Farbbild bild;
  switch (art) {
    case Stapelart.fokus:
      final (_, _, w, h) = reihe.ausschnitt;
      final fenster = _schaerfefenster(w, h);
      // Erster Durchgang über die gelegten Aufnahmen: das grösste Mass je
      // Stelle.
      final groesste = Float32List(w * h);
      for (var i = 0; i < anzahl; i++) {
        final s = schaerfe(reihe.gelegt(i), fenster).werte;
        for (var k = 0; k < s.length; k++) {
          if (s[k] > groesste[k]) groesste[k] = s[k];
        }
        schritt();
      }
      bild = verschmelzeReihe(reihe, (a, _) {
        final s = schaerfe(a, fenster);
        final z = s.werte;
        for (var k = 0; k < z.length; k++) {
          final v = z[k] / (groesste[k] + 1e-9);
          var p = v;
          for (var e = 1; e < _schaerfeExponent; e++) {
            p *= v;
          }
          z[k] = p + _gewichtMindestens;
        }
        return s;
      }, schritt: schritt);
    case Stapelart.mittelwert:
      bild = _mittle(reihe, schritt);
  }
  schritt();
  return Stapelergebnis(bild, reihe.lagen, reihe.bezug, reihe.ausschnitt);
}

/// Der Halbmesser des Fensters, über das die Schärfe gemittelt wird: 2
/// bei kleinen Bildern, 6 bei 24 MP.
int _schaerfefenster(int breite, int hoehe) =>
    2 + math.min(breite, hoehe) ~/ 1000;

/// Die örtliche Schärfe von [a]: der Betrag des Laplacefilters auf der mit
/// 1-2-1 geglätteten Helligkeit (die Glättung nimmt dem Rauschen einzelner
/// Punkte das Gewicht), gemittelt über ein Quadrat mit dem Halbmesser
/// [fenster].
Ebene schaerfe(Farbbild a, int fenster) {
  final w = a.breite, h = a.hoehe;
  final g = _glaette(helligkeit(a));
  final l = Ebene(w, h);
  final z = l.werte, q = g.werte;
  final wl = w - 1, hl = h - 1;
  for (var y = 0; y < h; y++) {
    final oben = (y == 0 ? 0 : y - 1) * w;
    final unten = (y == hl ? hl : y + 1) * w;
    final zeile = y * w;
    for (var x = 0; x < w; x++) {
      final i = zeile + x;
      final links = x == 0 ? i : i - 1;
      final rechts = x == wl ? i : i + 1;
      z[i] = (4 * q[i] - q[links] - q[rechts] - q[oben + x] - q[unten + x])
          .abs();
    }
  }
  return _kasten(l, fenster);
}

/// 1-2-1 in beiden Richtungen, am Rand wiederholt.
Ebene _glaette(Ebene e) {
  final w = e.breite, h = e.hoehe;
  final q = e.werte;
  final zw = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    final z = y * w;
    for (var x = 0; x < w; x++) {
      final l = q[z + (x == 0 ? 0 : x - 1)];
      final r = q[z + (x == w - 1 ? x : x + 1)];
      zw[z + x] = (l + 2 * q[z + x] + r) / 4;
    }
  }
  final aus = Ebene(w, h);
  final a = aus.werte;
  for (var y = 0; y < h; y++) {
    final o = (y == 0 ? 0 : y - 1) * w;
    final u = (y == h - 1 ? y : y + 1) * w;
    final z = y * w;
    for (var x = 0; x < w; x++) {
      a[z + x] = (zw[o + x] + 2 * zw[z + x] + zw[u + x]) / 4;
    }
  }
  return aus;
}

/// Das Mittel über ein Quadrat mit dem Halbmesser [r], über laufende
/// Summen (unabhängig von [r] zwei Durchgänge); am Rand über das, was im
/// Bild liegt.
Ebene _kasten(Ebene e, int r) {
  final w = e.breite, h = e.hoehe;
  final q = e.werte;
  final zw = Float32List(w * h);
  final zeile = Float64List(w + 1);
  for (var y = 0; y < h; y++) {
    final z = y * w;
    for (var x = 0; x < w; x++) {
      zeile[x + 1] = zeile[x] + q[z + x];
    }
    for (var x = 0; x < w; x++) {
      final a = math.max(0, x - r), b = math.min(w, x + r + 1);
      zw[z + x] = (zeile[b] - zeile[a]) / (b - a);
    }
  }
  final aus = Ebene(w, h);
  final o = aus.werte;
  final spalte = Float64List(h + 1);
  for (var x = 0; x < w; x++) {
    for (var y = 0; y < h; y++) {
      spalte[y + 1] = spalte[y] + zw[y * w + x];
    }
    for (var y = 0; y < h; y++) {
      final a = math.max(0, y - r), b = math.min(h, y + r + 1);
      o[y * w + x] = (spalte[b] - spalte[a]) / (b - a);
    }
  }
  return aus;
}

/// Das Mittel der gelegten Aufnahmen in linearem Licht.
Farbbild _mittle(Reihenausrichtung reihe, void Function() schritt) {
  final (_, _, w, h) = reihe.ausschnitt;
  final summe = Float32List(w * h * 3);
  for (var i = 0; i < reihe.anzahl; i++) {
    final q = reihe.gelegt(i).rgb;
    for (var k = 0; k < summe.length; k++) {
      summe[k] += _linear[q[k]];
    }
    schritt();
  }
  final aus = Farbbild.leer(w, h);
  final z = aus.rgb;
  final n = reihe.anzahl;
  for (var k = 0; k < summe.length; k++) {
    z[k] = _srgb(summe[k] / n);
  }
  return aus;
}

/// sRGB (8 Bit) nach linear.
final Float32List _linear = Float32List.fromList([
  for (var i = 0; i < 256; i++) _zuLinear(i / 255),
]);

double _zuLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// Linear nach sRGB (8 Bit), über eine Tafel.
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
