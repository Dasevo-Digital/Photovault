import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/zusammenfuegen/ablage.dart';
import 'package:kern/services/zusammenfuegen/raster.dart';
import 'package:kern/services/zusammenfuegen/stapel.dart';
import 'package:kern/services/zusammenfuegen/zusammenfuegen.dart';
import 'package:path/path.dart' as p;

import 'hilfen/synthetische_bilder.dart';

/// Fokus-Stapeln und Mittelwert-Stapel (#616), an künstlichen Reihen: je
/// eine Hälfte scharf, die andere weichgezeichnet, bzw. dieselbe Szene
/// mit verschiedenem Rauschen.
void main() {
  const breite = 320, hoehe = 240;

  /// [b] weichgezeichnet, wo [weich] für die Spalte gilt.
  Farbbild teilweiseWeich(Farbbild b, bool Function(double anteil) weich) {
    final unscharf = Farbbild.aus(img.gaussianBlur(b.bild.clone(), radius: 4));
    final aus = Farbbild.aus(b.bild.clone());
    for (var y = 0; y < b.hoehe; y++) {
      for (var x = 0; x < b.breite; x++) {
        if (!weich(x / b.breite)) continue;
        final o = (y * b.breite + x) * 3;
        for (var k = 0; k < 3; k++) {
          aus.rgb[o + k] = unscharf.rgb[o + k];
        }
      }
    }
    return aus;
  }

  /// Dieselbe Szene mit festem Rauschen aus [saat].
  Farbbild verrauscht(Farbbild b, int saat, {double staerke = 24}) {
    final z = math.Random(saat);
    final aus = Farbbild.aus(b.bild.clone());
    for (var k = 0; k < aus.rgb.length; k++) {
      // Summe dreier Gleichverteilungen: annähernd eine Glocke.
      final r = (z.nextDouble() + z.nextDouble() + z.nextDouble() - 1.5) / 1.5;
      aus.rgb[k] = (aus.rgb[k] + r * staerke).round().clamp(0, 255);
    }
    return aus;
  }

  double mittlererFehler(Farbbild a, Farbbild soll) {
    var s = 0.0;
    for (var k = 0; k < a.rgb.length; k++) {
      s += (a.rgb[k] - soll.rgb[k]).abs();
    }
    return s / a.rgb.length;
  }

  group('Fokus-Stapeln', () {
    final scharf = belichtungsaufnahme(breite, hoehe, 0);
    final links = teilweiseWeich(scharf, (a) => a >= 0.5);
    final rechts = teilweiseWeich(scharf, (a) => a < 0.5);

    test('jede Hälfte kommt aus der Aufnahme, die dort scharf ist', () {
      final e = stapele(
        Stapelart.fokus,
        2,
        (i) => [links, rechts][i],
        ausrichten: false,
      );
      expect((e.bild.breite, e.bild.hoehe), (breite, hoehe));
      final weich = zeichnung(rechts, 0.05, 0.4);
      for (final (von, bis) in [(0.05, 0.4), (0.6, 0.95)]) {
        final soll = zeichnung(scharf, von, bis);
        final ist = zeichnung(e.bild, von, bis);
        expect(ist, greaterThan(soll * 0.9), reason: '$von–$bis');
        expect(ist, greaterThan(weich * 1.5), reason: '$von–$bis');
      }
      // Auch nah am Original, nicht nur ebenso körnig.
      expect(mittlererFehler(e.bild, scharf), lessThan(4));
    });

    test('Gegenprobe: das Mittel derselben Reihe bleibt halb weich', () {
      final e = stapele(
        Stapelart.mittelwert,
        2,
        (i) => [links, rechts][i],
        ausrichten: false,
      );
      final soll = zeichnung(scharf, 0.05, 0.4);
      expect(zeichnung(e.bild, 0.05, 0.4), lessThan(soll * 0.85));
    });

    test('aus der Hand: verschoben und leicht gedreht, drei Aufnahmen', () {
      // Scharf links, in der Mitte, rechts – jede ein wenig anders gehalten.
      final l = teilweiseWeich(
        belichtungsaufnahme(breite, hoehe, 0, dx: -4, dy: 1, winkelGrad: 0.4),
        (a) => a >= 0.3,
      );
      final mitte = teilweiseWeich(
        belichtungsaufnahme(breite, hoehe, 0, dx: 3, dy: -2),
        (a) => a < 0.3 || a >= 0.6,
      );
      final r = teilweiseWeich(
        belichtungsaufnahme(breite, hoehe, 0),
        (a) => a < 0.6,
      );
      var letzter = 0;
      final e = stapele(
        Stapelart.fokus,
        3,
        (i) => [l, mitte, r][i],
        fortschritt: (erledigt, gesamt) {
          expect(erledigt, greaterThan(letzter));
          expect(gesamt, 12);
          letzter = erledigt;
        },
      );
      expect(letzter, 12);
      expect(e.bezug, 1, reason: 'die mittlere der Reihe');
      expect(e.lagen[1].dx, 0);
      expect((e.lagen[0].dx + 7).abs(), lessThan(0.5));
      expect((e.lagen[2].dy - 2).abs(), lessThan(0.5));
      expect(e.bild.breite, inInclusiveRange(breite - 16, breite));
      // Überall so viel Zeichnung wie eine scharfe Aufnahme, weit mehr als
      // eine weiche.
      final weich = teilweiseWeich(scharf, (_) => true);
      for (final (von, bis) in [(0.05, 0.25), (0.35, 0.55), (0.65, 0.78)]) {
        final ist = zeichnung(e.bild, von, bis);
        expect(
          ist,
          greaterThan(zeichnung(scharf, von, bis) * 0.8),
          reason: '$von–$bis',
        );
        expect(
          ist,
          greaterThan(zeichnung(weich, von, bis) * 1.3),
          reason: '$von–$bis',
        );
      }
    });
  });

  group('Mittelwert', () {
    final szene = belichtungsaufnahme(breite, hoehe, 0);

    test('vier verrauschte Aufnahmen: das Rauschen halbiert sich etwa', () {
      final reihe = [for (var s = 0; s < 4; s++) verrauscht(szene, s + 1)];
      final e = stapele(
        Stapelart.mittelwert,
        4,
        (i) => reihe[i],
        ausrichten: false,
      );
      final einzeln = mittlererFehler(reihe[0], szene);
      final gemittelt = mittlererFehler(e.bild, szene);
      expect(gemittelt, lessThan(einzeln * 0.62));
      expect(gemittelt, greaterThan(einzeln * 0.3));
    });

    test('in linearem Licht: Schwarz und Weiss ergeben kein Mittelgrau', () {
      Farbbild flaeche(int v) {
        final b = Farbbild.leer(64, 48);
        b.rgb.fillRange(0, b.rgb.length, v);
        return b;
      }

      final e = stapele(
        Stapelart.mittelwert,
        2,
        (i) => flaeche(i == 0 ? 0 : 255),
        ausrichten: false,
      );
      // Halbes Licht ist in sRGB 188, nicht 128.
      expect(e.bild.rgb[0], inInclusiveRange(186, 190));
    });

    test('Anzahl: einer ist zu wenig', () {
      expect(
        () => stapele(Stapelart.mittelwert, 1, (_) => szene),
        throwsA(
          isA<Zusammenfuegefehler>().having(
            (f) => f.grund,
            'grund',
            Fuegegrund.anzahl,
          ),
        ),
      );
    });
  });

  test('als Auftrag im Isolat: Fokus-Stapel als JPEG, mit Namen', () async {
    final temp = Directory.systemTemp.createTempSync('pv_stapel_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final scharf = belichtungsaufnahme(breite, hoehe, 0);
    final dateien = [
      for (final (i, weich) in [
        (0, (double a) => a >= 0.5),
        (1, (double a) => a < 0.5),
      ])
        (File(p.join(temp.path, 'q$i.jpg'))..writeAsBytesSync(
              teilweiseWeich(scharf, weich).alsJpeg(qualitaet: 95),
            ))
            .path,
    ];
    final ziel = p.join(temp.path, 'fokus.jpg');
    final staende = await fuegeZusammen(
      Fuegeauftrag(
        art: Fuegeart.fokus,
        dateien: dateien,
        ziel: ziel,
        ausrichten: false,
      ),
    ).toList();
    final ergebnis = staende.last.ergebnis!;
    expect(ergebnis.verwendet, [0, 1]);
    final bild = Farbbild.aus(img.decodeJpg(File(ziel).readAsBytesSync())!);
    expect(
      zeichnung(bild, 0.6, 0.95),
      greaterThan(zeichnung(scharf, 0.6, 0.95) * 0.85),
    );
    expect((Fuegeart.fokus.mindestens, Fuegeart.fokus.hoechstens), (2, 20));

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: 'x',
            originalFileName: 'IMG_0100.CR3',
            relativePath: 'o/x',
            checksum: 'c',
            type: 'IMAGE',
            fileCreatedAt: DateTime(2026),
            importedAt: DateTime(2026),
          ),
        );
    final leit = (await db.assetById('x'))!;
    expect(fuegeDateiname(leit, Fuegeart.fokus), 'IMG_0100-Fokusstapel.jpg');
    expect(
      fuegeDateiname(leit, Fuegeart.mittelwert),
      'IMG_0100-Mittelwert.jpg',
    );
  });
}
