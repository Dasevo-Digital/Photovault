import 'dart:math' as math;

import 'package:kern/services/kartengruppen.dart';
import 'package:test/test.dart';

typedef _Ort = ({String id, double breite, double laenge});

/// Der Ausschnitt der Karte im Browser (#644): Er reicht bis an die Ränder
/// jeder Zelle, die er berührt – so ist jede Gruppe darin dieselbe wie in
/// der ganzen Welt, auch über die Datumsgrenze hinweg.
void main() {
  List<List<_Ort>> gruppen(Iterable<_Ort> orte, double zoom) =>
      kartengruppenVon(
        orte,
        zoom,
        breite: (o) => o.breite,
        laenge: (o) => o.laenge,
      );

  bool imAusschnitt(_Ort o, Kartenausschnitt a) {
    if (o.breite < a.sued || o.breite > a.nord) return false;
    final l = a.laengen;
    return l == null || l.any((r) => o.laenge >= r.$1 && o.laenge <= r.$2);
  }

  test('jede Gruppe im Ausschnitt ist so vollständig wie in der Welt', () {
    final z = math.Random(644);
    final orte = <_Ort>[
      for (var i = 0; i < 4000; i++)
        (
          id: 'w$i',
          breite: z.nextDouble() * 170 - 85,
          laenge: z.nextDouble() * 360 - 180,
        ),
      // Dichte Häufchen, auch beiderseits der Datumsgrenze.
      for (final (b, l) in [(52.52, 13.40), (-17.7, 179.9), (-17.7, -179.9)])
        for (var i = 0; i < 400; i++)
          (
            id: 'h$b$l$i',
            breite: b + (z.nextDouble() - 0.5) * 0.4,
            laenge: ((l + (z.nextDouble() - 0.5) * 0.4) + 540) % 360 - 180,
          ),
    ];
    for (var runde = 0; runde < 150; runde++) {
      final zoom = (z.nextInt(12) + 4).toDouble();
      final spanne = 40 / math.pow(2, zoom - 4);
      final mitteB = z.nextDouble() * 150 - 75;
      // Leaflet zählt jenseits der Datumsgrenze weiter: bis ±200.
      final mitteL = z.nextBool()
          ? z.nextDouble() * 400 - 200
          : (z.nextBool() ? 180.0 : -180.0);
      final sued = mitteB - spanne / 2, nord = mitteB + spanne / 2;
      final west = mitteL - spanne, ost = mitteL + spanne;
      final a = Kartenausschnitt.um(
        zoom,
        sued: sued,
        west: west,
        nord: nord,
        ost: ost,
      );
      expect(a.sued, lessThanOrEqualTo(sued));
      expect(a.nord, greaterThanOrEqualTo(math.min(nord, 85.05)));
      expect(a.west, lessThanOrEqualTo(west));
      expect(a.ost, greaterThanOrEqualTo(ost));

      final welt = {
        for (final g in gruppen(orte, zoom))
          kartenzelle(g.first.breite, g.first.laenge, zoom): {
            for (final o in g) o.id,
          },
      };
      final teil = gruppen(orte.where((o) => imAusschnitt(o, a)), zoom);
      for (final g in teil) {
        expect(
          {for (final o in g) o.id},
          welt[kartenzelle(g.first.breite, g.first.laenge, zoom)],
          reason: 'Zoom $zoom, $sued…$nord, $west…$ost',
        );
      }
      // Was im angefragten Ausschnitt liegt, ist dabei.
      final dabei = {
        for (final g in teil)
          for (final o in g) o.id,
      };
      for (final o in orte) {
        final imAngefragten =
            o.breite >= sued &&
            o.breite <= nord &&
            (o.laenge - west) % 360 <= ost - west;
        if (imAngefragten) expect(dabei, contains(o.id));
      }
    }
  });

  test('über die Datumsgrenze in zwei Stücken, rundum ohne Grenze', () {
    final ueber = Kartenausschnitt.um(
      8,
      sued: -20,
      west: 170,
      nord: -10,
      ost: 190,
    );
    final l = ueber.laengen!;
    expect(l, hasLength(2));
    expect(l.first.$2, 180);
    expect(l.last.$1, -180);
    expect(l.last.$2, inInclusiveRange(-170, -169.6));
    // Wie die Grenzen sonst geschrieben werden: Ost kleiner als West.
    expect(
      Kartenausschnitt.um(8, sued: -20, west: 170, nord: -10, ost: -170).ost,
      ueber.ost,
    );
    expect(
      Kartenausschnitt.um(2, sued: -60, west: -250, nord: 60, ost: 250).laengen,
      isNull,
    );
  });

  test('eine Zelle umfasst genau ihre Orte', () {
    const zoom = 9.0;
    final (zx, zy) = kartenzelle(52.5163, 13.3777, zoom);
    final a = Kartenausschnitt.zelle(zoom, zx, zy);
    expect(a.sued, lessThan(52.5163));
    expect(a.nord, greaterThan(52.5163));
    expect(a.laengen!.single.$1, lessThan(13.3777));
    expect(a.laengen!.single.$2, greaterThan(13.3777));
    expect(kartenzelle(a.sued + 1e-9, a.west + 1e-9, zoom), (zx, zy));
    expect(kartenzelle(a.nord - 1e-9, a.ost - 1e-9, zoom), (zx, zy));
  });
}
