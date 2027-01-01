import 'dart:io';

import 'package:test/test.dart';

/// HDR-Fotos mit Gain Map im Betrachter der Weboberfläche (#669) – wie
/// web_ablaeufe_test.dart am Quelltext geprüft, ohne Browser.
void main() {
  late String app, texte;
  setUpAll(() {
    app = File('web/app.js').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
  });

  String funktion(String name) {
    final beginn = app.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = app.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return app.substring(beginn, ende < 0 ? app.length : ende);
  }

  test('das Original nur auf einem HDR-Bildschirm, mit Schalter, nie ohne '
      'Ortsfreigabe, HEIC nur, wo der Browser es liest', () {
    final url = funktion('hdrUrl');
    expect(url, contains('!hdrAn || !a.hdr'));
    expect(url, contains('a.ohneOrt'));
    expect(url, contains('hdrBildschirm.matches'));
    expect(url, contains("a.format === 'HEIC' && !liestHeic"));
    expect(url, contains("aufnahmeUrl(a.id, 'hdr', a.stand)"));
    expect(app, contains("matchMedia('(dynamic-range: high)')"));
    expect(app, contains("probe.src = 'data:image/heic;base64,"));
  });

  test('nach kurzem Verweilen, auch wenn die Ansicht gross genug ist; '
      'scheitert es, die volle Auflösung', () {
    final hole = funktion('holeVoll');
    expect(hole, contains('const hdr = hdrUrl(a);'));
    expect(hole, contains('if (!hdr && Math.max(bild.naturalWidth'));
    expect(hole, contains('vollUhr = setTimeout('));
    final lade = funktion('ladeVoll');
    expect(lade, contains('voll.src = hdr ||'));
    expect(lade, contains('voll.onerror = () =>'));
  });

  test('ausgeschaltet begrenzt der Betrachter auf SDR', () {
    expect(funktion('hdrGrenze'), contains("'dynamic-range-limit'"));
    expect(funktion('oeffne'), contains('hdrGrenze();'));
  });

  test('der Schalter hat eine englische Fassung', () {
    expect(app, contains("zeile('HDR anzeigen', '"));
    expect(texte, contains("  'HDR anzeigen': 'Show HDR',"));
    final text = RegExp(
      r"zeile\('HDR anzeigen', '([^']+)'",
    ).firstMatch(app)![1]!;
    expect(texte, contains("  '$text': '"));
  });
}
