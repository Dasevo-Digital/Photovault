import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/ausrichtung.dart';
import 'package:kern/services/face_engine_service.dart';

/// Gedrehte Fotos an den Gesichtern erkennen (#511).
void main() {
  /// Ein Gesicht mit Augen bei [augeY] und Mund bei [mundY] (Anteile).
  DetectedFace gesicht({
    double augeY = 0.4,
    double mundY = 0.6,
    double augeX = 0.5,
    double mundX = 0.5,
    double sicherheit = 0.9,
  }) => DetectedFace(
    0.4,
    0.3,
    0.2,
    0.4,
    sicherheit,
    landmarks: [
      augeX - 0.03, augeY, augeX + 0.03, augeY, // Augen
      0.5, (augeY + mundY) / 2, // Nase
      mundX - 0.03, mundY, mundX + 0.03, mundY, // Mund
    ],
  );

  test('aufrecht zählt, auf dem Kopf und seitlich nicht', () {
    expect(aufrechtPunkte([gesicht()], 100, 100), closeTo(0.9, 1e-9));
    expect(aufrechtPunkte([gesicht(augeY: 0.6, mundY: 0.4)], 100, 100), 0);
    // Liegend: Augen links vom Mund, kaum Höhenunterschied.
    expect(
      aufrechtPunkte(
        [gesicht(augeX: 0.3, mundX: 0.7, augeY: 0.5, mundY: 0.52)],
        100,
        100,
      ),
      0,
    );
    // Leicht schräg bleibt aufrecht.
    expect(
      aufrechtPunkte([gesicht(augeX: 0.45, mundX: 0.55)], 100, 100),
      closeTo(0.9, 1e-9),
    );
    expect(
      aufrechtPunkte([DetectedFace(0, 0, 1, 1, 0.9)], 100, 100),
      0,
      reason: 'ohne Punkte keine Aussage',
    );
  });

  test('der Winkel gilt in Bildpunkten, nicht in Anteilen', () {
    // In Anteilen 45° daneben, in einem 4:1-Bild aber fast liegend.
    final f = gesicht(augeX: 0.4, mundX: 0.6, augeY: 0.4, mundY: 0.6);
    expect(aufrechtPunkte([f], 100, 100), closeTo(0.9, 1e-9));
    expect(aufrechtPunkte([f], 400, 100), 0);
  });

  test('die Entscheidung braucht einen klaren Sieger', () {
    expect(entscheideAusrichtung([0, 0.9, 0, 0]), 1);
    expect(entscheideAusrichtung([0, 0, 0.8, 0.1]), 2);
    expect(
      entscheideAusrichtung([0.9, 0, 0, 0]),
      isNull,
      reason: 'steht schon',
    );
    expect(
      entscheideAusrichtung([0, 0.5, 0, 0]),
      isNull,
      reason: 'zu unsicher',
    );
    expect(
      entscheideAusrichtung([0.5, 0.9, 0, 0]),
      isNull,
      reason: 'jetzt auch aufrecht',
    );
    expect(entscheideAusrichtung([0.2, 1.8, 0, 0]), 1);
  });

  test(
    'Drehrichtung: der Vorschlag dreht im Uhrzeigersinn, wie der Zuschnitt',
    () async {
      // Ein Bild, dessen „oben“ links liegt: rote Marke links, also um 90°
      // gegen den Uhrzeigersinn gekippt. Aufrecht wird es durch eine
      // Vierteldrehung im Uhrzeigersinn.
      final bild = img.Image(width: 40, height: 20);
      img.fill(bild, color: img.ColorRgb8(0, 0, 0));
      img.fillRect(
        bild,
        x1: 0,
        y1: 0,
        x2: 4,
        y2: 19,
        color: img.ColorRgb8(255, 0, 0),
      );
      // Die Attrappe findet ein aufrechtes Gesicht genau dann, wenn die rote
      // Marke oben liegt.
      Future<List<DetectedFace>> suche(img.Image b) async {
        final oben = b.getPixel(b.width ~/ 2, 1);
        return oben.r > 200 && b.height > b.width ? [gesicht()] : const [];
      }

      final befund = await erkenneAusrichtungMit(bild, suche);
      expect(befund!.vierteldrehungen, 1);
    },
  );

  test('ein schon aufrechtes Foto braucht nur einen Durchlauf', () async {
    var laeufe = 0;
    final befund = await erkenneAusrichtungMit(
      img.Image(width: 30, height: 20),
      (_) async {
        laeufe++;
        return [gesicht()];
      },
    );
    expect(befund, isNull);
    expect(laeufe, 1);
  });
}
