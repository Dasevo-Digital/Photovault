import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/entwicklungsauftrag.dart'
    show entwicklungSpeicherkante;

// Die Speicherkante steht seit #793 im Kern (der Server braucht sie auch).
export 'package:kern/services/entwicklungsauftrag.dart'
    show entwicklungSpeicherkante;

/// Wie gross der Entwickeln-Bildschirm das Bild zeigt (#662).
///
/// **Bezug ist das gespeicherte Bild, nicht der Sensor.** Gespeichert wird
/// mit höchstens [entwicklungSpeicherkante] Punkten an der langen Seite.
/// Schärfe, Rauschminderung und Klarheit rechnen in Bildpunkten; wie sie
/// wirken, sieht man nur in der Grösse, in der sie gerechnet werden. Bei
/// 100 % zeigt ein Punkt des Bildschirms einen Punkt dieses Bildes, bei
/// 200 % zwei mal zwei.
enum Ansichtsmass {
  einpassen(0),
  hundert(1),
  zweihundert(2);

  const Ansichtsmass(this.faktor);

  /// Bildschirmpunkte (physisch) je Bildpunkt; 0 beim Einpassen.
  final int faktor;
}

/// Was die Ansicht in echter Pixelgrösse rechnen lässt: ein Ausschnitt des
/// Bildes, wie es gespeichert würde.
class Pixelausschnitt {
  const Pixelausschnitt({
    required this.zuschnitt,
    required this.kante,
    required this.mitte,
    required this.breite,
    required this.hoehe,
    required this.bildBreite,
    required this.bildHoehe,
  });

  /// Für den Renderaufruf: der Ausschnitt im unbeschnittenen Original,
  /// mit der Drehung des Zuschnitts.
  final Bildzuschnitt zuschnitt;

  /// Die Zielkante des Renderaufrufs – die lange Seite des Ausschnitts in
  /// gespeicherten Punkten.
  final int kante;

  /// Die Mitte des Ausschnitts in der Anzeige (0..1), nach dem Einrasten
  /// auf ganze Punkte.
  final Offset mitte;

  /// Grösse des Ausschnitts in gespeicherten Punkten.
  final int breite, hoehe;

  /// Grösse des ganzen gespeicherten Bildes in Punkten, ungerundet.
  final double bildBreite, bildHoehe;
}

/// Wie gross das gespeicherte Bild in der Anzeige ist – nach Zuschnitt,
/// Drehung und dem Verkleinern auf [speicherkante], ungerundet.
///
/// Dieselbe Rechnung wie in den Renderwegen ([kanteVorZuschnitt]):
/// verkleinert wird das ganze Bild so, dass der Ausschnitt an seiner langen
/// Seite [speicherkante] Punkte bekommt, vergrössert nie.
({double breite, double hoehe, double massstab}) gespeichertesBild(
  Bildzuschnitt z, {
  required int breite,
  required int hoehe,
  int speicherkante = entwicklungSpeicherkante,
}) {
  final ausschnitt = math.max(z.breite * breite, z.hoehe * hoehe);
  final massstab = ausschnitt <= speicherkante
      ? 1.0
      : speicherkante / ausschnitt;
  final (b, h) = z.masseDerAnzeige(breite * massstab, hoehe * massstab);
  return (breite: b, hoehe: h, massstab: massstab);
}

/// Der Ausschnitt um [mitte] (0..1 in der Anzeige), der ein Sichtfeld von
/// [sichtfeld] gespeicherten Punkten füllt – höchstens das ganze Bild.
///
/// Die Mitte rückt so weit nach innen, dass der Ausschnitt im Bild bleibt,
/// und die Ränder rasten auf ganze Punkte ein: Dann trifft der Renderweg
/// beim Zuschneiden dieselben Punkte wie beim Speichern.
///
/// `null` ohne bekannte Bildgrösse.
Pixelausschnitt? pixelausschnitt({
  required Bildzuschnitt zuschnitt,
  required int? breite,
  required int? hoehe,
  required Size sichtfeld,
  required Offset mitte,
  int speicherkante = entwicklungSpeicherkante,
}) {
  if (breite == null || hoehe == null || breite <= 0 || hoehe <= 0) {
    return null;
  }
  if (!(sichtfeld.width > 0 && sichtfeld.height > 0)) return null;
  final bild = gespeichertesBild(
    zuschnitt,
    breite: breite,
    hoehe: hoehe,
    speicherkante: speicherkante,
  );
  final ganzB = math.max(1, bild.breite.floor());
  final ganzH = math.max(1, bild.hoehe.floor());
  final b = math.min(ganzB, math.max(1, sichtfeld.width.floor()));
  final h = math.min(ganzH, math.max(1, sichtfeld.height.floor()));
  final links = (mitte.dx * bild.breite - b / 2).round().clamp(0, ganzB - b);
  final oben = (mitte.dy * bild.hoehe - h / 2).round().clamp(0, ganzH - h);

  // In der Anzeige anteilig, dann über Zuschnitt und Drehung ins Original.
  final (x0, y0) = zuschnitt.insOriginal(
    links / bild.breite,
    oben / bild.hoehe,
  );
  final (x1, y1) = zuschnitt.insOriginal(
    (links + b) / bild.breite,
    (oben + h) / bild.hoehe,
  );
  final l = math.min(x0, x1).clamp(0.0, 1.0);
  final o = math.min(y0, y1).clamp(0.0, 1.0);
  final r = math.max(x0, x1).clamp(0.0, 1.0);
  final u = math.max(y0, y1).clamp(0.0, 1.0);
  return Pixelausschnitt(
    zuschnitt: Bildzuschnitt(
      links: l,
      oben: o,
      breite: math.max(r - l, 1e-6),
      hoehe: math.max(u - o, 1e-6),
      drehungen: zuschnitt.drehungen,
    ),
    kante: math.max(b, h),
    mitte: Offset((links + b / 2) / bild.breite, (oben + h / 2) / bild.hoehe),
    breite: b,
    hoehe: h,
    bildBreite: bild.breite,
    bildHoehe: bild.hoehe,
  );
}
