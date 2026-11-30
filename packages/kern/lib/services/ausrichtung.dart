/// Gedrehte Fotos am Inhalt erkennen (#511, angeregt von digiKam 8.7).
///
/// Typisch sind Scans von Papierbildern, die quer auf dem Scanner lagen,
/// und Kameras, die keine Lage in die Datei schreiben. digiKam nimmt dafür
/// ein eigenes Netz. Photo Vault kommt mit der Gesichtserkennung aus, die
/// es ohnehin hat: YuNet liefert zu jedem Gesicht fünf Punkte – beide
/// Augen, Nase, beide Mundwinkel. In einem aufrechten Bild liegen die Augen
/// über dem Mund. Das Bild wird in vier Lagen untersucht; gewinnt eine
/// andere als die jetzige deutlich, ist das der Vorschlag.
///
/// **Bewusst nur mit Gesichtern.** Für Landschaften und Dinge müsste ein
/// Modell raten; Photo Vault schlägt dort nichts vor, statt falsch zu
/// drehen. Und es schlägt nur vor: Gedreht wird erst nach Bestätigung.
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'face_engine_service.dart';

/// Der Befund für ein Foto.
class Ausrichtung {
  const Ausrichtung(this.vierteldrehungen, this.punkte);

  /// Vierteldrehungen im Uhrzeigersinn, die das Foto aufrecht stellen:
  /// 1, 2 oder 3.
  final int vierteldrehungen;

  /// Die Punkte der vier Lagen (0°, 90°, 180°, 270° im Uhrzeigersinn).
  final List<double> punkte;
}

/// Wie viele aufrechte Gesichter [gesichter] zeigen, gewichtet mit ihrer
/// Sicherheit. Aufrecht heisst: Der Weg vom Mund zu den Augen zeigt nach
/// oben, höchstens 45° daneben. [breite] und [hoehe] sind die Masse des
/// Bildes, in dem gesucht wurde – die Punkte kommen als Anteile, und ein
/// Winkel stimmt nur in Bildpunkten.
double aufrechtPunkte(List<DetectedFace> gesichter, int breite, int hoehe) {
  var punkte = 0.0;
  for (final g in gesichter) {
    final p = g.landmarks;
    if (p == null || p.length < 10) continue;
    final augeX = (p[0] + p[2]) / 2 * breite;
    final augeY = (p[1] + p[3]) / 2 * hoehe;
    final mundX = (p[6] + p[8]) / 2 * breite;
    final mundY = (p[7] + p[9]) / 2 * hoehe;
    final dx = augeX - mundX, dy = augeY - mundY;
    if (dy < 0 && dx.abs() <= -dy) punkte += g.score;
  }
  return punkte;
}

/// Mindestens so viele Punkte braucht die gewinnende Lage – etwa ein
/// sicher erkanntes Gesicht.
const double ausrichtungMindestens = 0.75;

/// Die jetzige Lage darf höchstens diesen Anteil der gewinnenden haben.
/// Ein Gruppenbild, in dem auch gedreht ein Gesicht „aufrecht“ erscheint,
/// wird so nicht gedreht.
const double ausrichtungAbstand = 0.35;

/// Aus den Punkten der vier Lagen: die Vierteldrehung, die aufrecht
/// stellt, oder `null`, wenn das Foto schon steht oder es nicht sicher
/// ist.
int? entscheideAusrichtung(List<double> punkte) {
  var beste = 0;
  for (var r = 1; r < 4; r++) {
    if (punkte[r] > punkte[beste]) beste = r;
  }
  if (beste == 0) return null;
  if (punkte[beste] < ausrichtungMindestens) return null;
  if (punkte[0] > ausrichtungAbstand * punkte[beste]) return null;
  return beste;
}

/// Untersucht [bild] (so, wie es gezeigt wird) in vier Lagen mit der
/// Gesichtserkennung [engine].
///
/// Verkleinert auf 960 Punkte an der langen Seite: Für Augen und Mund
/// reicht das, und es sind vier Durchläufe. Steht das Foto schon aufrecht,
/// endet die Suche nach dem ersten.
Future<Ausrichtung?> erkenneAusrichtung(
  img.Image bild,
  FaceEngineService engine,
) => erkenneAusrichtungMit(
  bild,
  (b) => engine.detectFaces(b, scoreThreshold: 0.6),
);

/// Wie [erkenneAusrichtung], mit einer beliebigen Gesichtssuche – für die
/// Prüfung ohne Modell.
Future<Ausrichtung?> erkenneAusrichtungMit(
  img.Image bild,
  Future<List<DetectedFace>> Function(img.Image bild) sucheGesichter,
) async {
  final lang = math.max(bild.width, bild.height);
  final klein = lang <= 960
      ? bild
      : img.copyResize(
          bild,
          width: bild.width >= bild.height ? 960 : null,
          height: bild.height > bild.width ? 960 : null,
        );
  final punkte = <double>[];
  for (var r = 0; r < 4; r++) {
    final gedreht = r == 0 ? klein : img.copyRotate(klein, angle: 90 * r);
    final gesichter = await sucheGesichter(gedreht);
    punkte.add(aufrechtPunkte(gesichter, gedreht.width, gedreht.height));
    if (r == 0 && punkte[0] >= ausrichtungMindestens) return null;
  }
  final drehung = entscheideAusrichtung(punkte);
  return drehung == null ? null : Ausrichtung(drehung, punkte);
}
