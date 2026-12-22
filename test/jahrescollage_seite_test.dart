import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/services/collage.dart';
import 'package:teilen_ui/collage.dart';

/// Die Collage-Seite mit der Jahrescollage (#687): Sie beginnt mit der
/// Monatsvorlage und dem Jahr, bietet keine andere Vorlage und keine
/// Reihenfolge an, und das Jahr geht mit zum Server.
void main() {
  test('das Jahr steht im Auftrag an den Server, sonst nicht', () {
    const wahl = Collagewahl(
      ids: ['a', 'b'],
      vorlage: jahrescollageVorlageId,
      format: jahrescollageFormat,
      jahr: 2026,
    );
    expect(wahl.json()['jahr'], 2026);
    expect(wahl.json()['vorlage'], 'monate');
    expect(wahl.json()['format'], 'quer');
    expect(wahl.mit(abstand: 0.02).jahr, 2026);
    expect(
      const Collagewahl(ids: ['a', 'b']).json().containsKey('jahr'),
      isFalse,
    );
  });

  testWidgets('die Seite bleibt bei den Monaten', (tester) async {
    final bild = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 30, height: 20)),
    );
    final gezeichnet = <Collagewahl>[];
    final ids = [for (var m = 1; m <= 12; m++) 'm$m'];
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Collageseite(
          ids: ids,
          anfang: Collagewahl(
            ids: ids,
            vorlage: jahrescollageVorlageId,
            format: jahrescollageFormat,
            jahr: 2026,
          ),
          zeichne: (w, {required vorschau}) async {
            gezeichnet.add(w);
            return bild;
          },
          speichere: (_) async {},
          miniatur: (_) => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(gezeichnet.single.vorlage, 'monate');
    expect(gezeichnet.single.jahr, 2026);
    expect(gezeichnet.single.ids, ids);
    // Keine Reihenfolge zum Umstellen: Die Felder sind die Monate.
    expect(find.byKey(const ValueKey('collage-m1')), findsNothing);
  });
}
