import 'dart:io';

import 'package:test/test.dart';

/// Bewerten und weiter in der Fotokammer des Browsers (#790), am Quelltext
/// von `web/kammer.js` geprüft – wie web_test.dart: Ein Browser läuft in
/// diesen Tests nicht.
void main() {
  late String kammer;
  setUpAll(() => kammer = File('web/kammer.js').readAsStringSync());

  /// Der Körper der Funktion [name] bis zur nächsten Funktion auf oberster
  /// Ebene.
  String funktion(String name) {
    final beginn = kammer.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = kammer.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return kammer.substring(beginn, ende < 0 ? kammer.length : ende);
  }

  String tastenRumpf() {
    final beginn = kammer.indexOf("document.addEventListener('keydown'");
    expect(beginn, isNonNegative);
    return kammer.substring(beginn, kammer.indexOf('\n});', beginn));
  }

  test('mit Umschalt zählt die Lage der Ziffer, nicht das Zeichen', () {
    // Umschalt + 3 meldet als e.key „§“ oder „#“, je nach Tastatur.
    final taste = funktion('kammerTaste');
    final umschalt = taste.indexOf('if (e.shiftKey)');
    expect(umschalt, isNonNegative);
    final zweig = taste.substring(umschalt);
    expect(zweig, contains('(?:Digit|Numpad)([0-5])'));
    expect(zweig, contains('e.code'));
    expect(
      zweig.indexOf('e.code'),
      lessThan(zweig.indexOf(r'/^[0-5]$/.test(e.key)')),
      reason: 'ohne Umschalt weiter die Ziffer selbst',
    );
  });

  test('Umschalt oder der Schalter: setzen und weiterblättern', () {
    final tasten = tastenRumpf();
    expect(tasten, contains('kammerTaste(e)'));
    expect(tasten, contains('if (e.shiftKey || kammerWeiter)'));
    final weiter = funktion('bewerteUndWeiter');
    expect(weiter, contains('urteile(e, urteil)'));
    expect(weiter, contains('blaettereKammer(1)'));
    // Gesetzt, nicht umgeschaltet.
    expect(tasten, contains('{ sterne: taste, abgelehnt: false }'));
    expect(tasten, contains('{ abgelehnt: true, sterne: 0 }'));
  });

  test('gehalten springt es nicht durch die ganze Liste', () {
    final tasten = tastenRumpf();
    final sperre = tasten.indexOf('if (e.repeat) return;');
    expect(sperre, isNonNegative);
    expect(sperre, lessThan(tasten.indexOf('bewerteUndWeiter(')));
    expect(sperre, lessThan(tasten.indexOf('lehneAb()')));
  });

  test('der Schalter steht im grossen Bild, gemerkt und übersetzt', () {
    final html = File('web/index.html').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    final knopf = RegExp(
      r'<button id="kammer-gross-weiter"[^>]*title="([^"]+)"[^>]*>([^<]+)<',
    ).firstMatch(html);
    expect(knopf, isNotNull);
    for (final text in [knopf![1]!, knopf[2]!]) {
      expect(texte, contains("'$text':"), reason: 'Englisch für „$text“');
    }
    expect(kammer, contains('localStorage.setItem(KAMMER_WEITER_MERKER'));
    expect(funktion('zeigeKammerWeiter'), contains("'aria-pressed'"));
  });
}
