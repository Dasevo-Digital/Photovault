import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/cube_lut.dart';
import 'package:photo_vault/services/native_image_converter.dart';
import 'package:photo_vault/widgets/develop_preview.dart';

/// **Eine importierte Farbtabelle in der Live-Vorschau (#654).**
///
/// Die Vorschau baute den Farbwürfel nur bei gesetztem Farbmischer und
/// ohne die Tabelle. Am Mac verschwand der Look dadurch, solange ein Regler
/// gezogen wurde; unter Linux, Windows und am Handy war er nie zu sehen.
/// Und eine geänderte Stärke baute den Würfel nicht neu.
void main() {
  /// Kehrt jede Farbe um, Rot läuft am schnellsten.
  final umkehr = parseCubeLut(
    'LUT_3D_SIZE 2\n'
    '1 1 1\n0 1 1\n1 0 1\n0 0 1\n1 1 0\n0 1 0\n1 0 0\n0 0 0',
  );

  testWidgets('die Vorschau zeigt den Look, auch nach geänderter Stärke', (
    tester,
  ) async {
    final (shader, foto) = (await tester.runAsync(() async {
      final shader = await ladeDevelopShader();
      final pixel = Uint8List(32 * 32 * 4);
      for (var i = 0; i < pixel.length; i += 4) {
        pixel
          ..[i] = 200
          ..[i + 1] = 60
          ..[i + 2] = 30
          ..[i + 3] = 255;
      }
      return (shader, await texturVonBytes(pixel, 32, 32));
    }))!;
    expect(shader, isNotNull);
    final rahmen = GlobalKey();

    Future<void> zeige(double staerke) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: rahmen,
            child: SizedBox(
              width: 32,
              height: 32,
              child: DevelopShaderPreview(
                shader: shader,
                image: foto,
                adjustments: DevelopAdjustments(
                  lut: umkehr,
                  lutStrength: staerke,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Future<(int, int, int)> mitte() async {
      final grenze =
          rahmen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final bild = await grenze.toImage();
        final daten = (await bild.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final i = (16 * bild.width + 16) * 4;
        final farbe = (
          daten.getUint8(i),
          daten.getUint8(i + 1),
          daten.getUint8(i + 2),
        );
        bild.dispose();
        return farbe;
      }))!;
    }

    /// Wartet, bis die Mitte [soll] zeigt – der Würfel entsteht als
    /// Textur nebenher.
    Future<(int, int, int)> warteAuf((int, int, int) soll) async {
      var ist = await mitte();
      for (var i = 0; i < 200; i++) {
        if ((ist.$1 - soll.$1).abs() <= 4 &&
            (ist.$2 - soll.$2).abs() <= 4 &&
            (ist.$3 - soll.$3).abs() <= 4) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        ist = await mitte();
      }
      return ist;
    }

    // Erst ohne Wirkung: Stärke 0 lässt die Farbe, wie sie ist.
    await zeige(0);
    var ist = await warteAuf((200, 60, 30));
    expect(ist.$1, closeTo(200, 4));
    expect(ist.$2, closeTo(60, 4));
    expect(ist.$3, closeTo(30, 4));

    // Dann voll: Die Vorschau muss den Würfel mit der Tabelle neu bauen.
    await zeige(1);
    ist = await warteAuf((55, 195, 225));
    expect(ist.$1, closeTo(55, 4), reason: 'rot nicht umgekehrt');
    expect(ist.$2, closeTo(195, 4), reason: 'grün nicht umgekehrt');
    expect(ist.$3, closeTo(225, 4), reason: 'blau nicht umgekehrt');

    await tester.pumpWidget(const SizedBox());
    shader!.dispose();
    foto.dispose();
  });
}
