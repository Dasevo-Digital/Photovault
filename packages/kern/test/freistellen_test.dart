import 'package:image/image.dart' as img;
import 'package:kern/services/freistellen.dart';
import 'package:test/test.dart';

/// Motiv freistellen (#616): ein rotes Motiv auf grünem Grund, die Maske in
/// halber Grösse wie vom Modell.
void main() {
  img.Image foto() {
    final b = img.Image(width: 120, height: 80);
    img.fill(b, color: img.ColorRgb8(40, 160, 60));
    img.fillRect(
      b,
      x1: 40,
      y1: 20,
      x2: 79,
      y2: 59,
      color: img.ColorRgb8(200, 30, 30),
    );
    return b;
  }

  img.Image maske() {
    final m = img.Image(width: 60, height: 40);
    img.fillRect(
      m,
      x1: 20,
      y1: 10,
      x2: 39,
      y2: 29,
      color: img.ColorRgb8(255, 255, 255),
    );
    return m;
  }

  test('durchsichtig: Motiv deckend, Hintergrund weg, volle Grösse', () {
    final e = stelleFrei(foto(), maske(), Freistellhintergrund.durchsichtig);
    expect((e.width, e.height, e.numChannels), (120, 80, 4));
    final innen = e.getPixel(60, 40);
    expect((innen.r, innen.g, innen.b, innen.a), (200, 30, 30, 255));
    expect(e.getPixel(5, 5).a, 0);
    expect(e.getPixel(110, 70).a, 0);
    // Die Kante ist weich, nicht gestuft.
    final kante = e.getPixel(40, 40).a;
    expect(kante, inExclusiveRange(0, 255));
  });

  test('vor Weiss und vor Schwarz', () {
    final weiss = stelleFrei(foto(), maske(), Freistellhintergrund.weiss);
    expect(weiss.numChannels, 3);
    final aussen = weiss.getPixel(5, 5);
    expect((aussen.r, aussen.g, aussen.b), (255, 255, 255));
    final innen = weiss.getPixel(60, 40);
    expect((innen.r, innen.g, innen.b), (200, 30, 30));

    final schwarz = stelleFrei(foto(), maske(), Freistellhintergrund.schwarz);
    final s = schwarz.getPixel(5, 5);
    expect((s.r, s.g, s.b), (0, 0, 0));
  });

  test('als PNG aus einem JPEG, aufrecht gedreht', () {
    final quelle = foto();
    quelle.exif.imageIfd.orientation = 6;
    final jpeg = img.encodeJpg(quelle, quality: 95);
    // Hochkant: Die Maske passt zum aufrecht gedrehten Bild.
    final m = img.Image(width: 40, height: 60);
    img.fill(m, color: img.ColorRgb8(255, 255, 255));
    final png = stelleFreiAlsPng(jpeg, m, Freistellhintergrund.durchsichtig)!;
    final e = img.decodePng(png)!;
    expect((e.width, e.height), (80, 120));
    expect(e.getPixel(40, 60).a, 255);
    expect(stelleFreiAlsPng(jpeg.sublist(0, 10), m, .weiss), isNull);
  });

  test('Dateiname', () {
    expect(
      freistellName('IMG_1.CR3', 'freigestellt'),
      'IMG_1-freigestellt.png',
    );
    expect(freistellName('a/b.jpg', 'x'), 'a_b-x.png');
    expect(freistellName('.jpg', 'x'), '.jpg-x.png');
  });

  test('Verkleinern für die Maskensuche', () {
    final k = verkleinertAuf(img.Image(width: 3000, height: 1500), 1024);
    expect((k.width, k.height), (1024, 512));
    final gleich = img.Image(width: 500, height: 400);
    expect(identical(verkleinertAuf(gleich, 1024), gleich), isTrue);
  });
}
