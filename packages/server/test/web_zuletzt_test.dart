import 'dart:io';

import 'package:kern/services/zuletzt.dart';
import 'package:test/test.dart';

/// „Zuletzt angesehen“, „Zuletzt bearbeitet“ und „Zuletzt geteilt“ in der
/// Weboberfläche (#764) – wie web_ablaeufe_test.dart am Quelltext geprüft,
/// ohne Browser.
void main() {
  late String app, index, texte, css;
  setUpAll(() {
    app = File('web/app.js').readAsStringSync();
    index = File('web/index.html').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
    css = File('web/app.css').readAsStringSync();
  });

  /// Der Körper der Funktion [name] bis zur nächsten Funktion auf oberster
  /// Ebene.
  String funktion(String name) {
    final beginn = app.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = app.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return app.substring(beginn, ende < 0 ? app.length : ende);
  }

  test('ein Eintrag der Bibliothek mit Weg, Symbol und Farbe', () {
    expect(
      app,
      contains(
        "{ bereich: 'zuletzt', weg: '#/zuletzt', text: 'Zuletzt', "
        "symbol: 'zuletzt', farbe: '#ab4aba' }",
      ),
    );
    expect(index, contains('<symbol id="i-zuletzt"'));
    expect(app, contains("case 'zuletzt': await zeigeZuletzt(teile[1]);"));
    expect(css, contains('.zuletzt-kopf'));
  });

  test('dieselbe Grenze und Wartezeit wie am Rechner und Telefon', () {
    expect(app, contains('const ZULETZT_GRENZE = $zuletztGrenze;'));
    expect(
      app,
      contains('const ZULETZT_AB_MS = ${zuletztAngesehenAb.inMilliseconds};'),
    );
    expect(funktion('zuletztVorn'), contains('.slice(0, ZULETZT_GRENZE)'));
    expect(funktion('zuletztMische'), contains('.slice(0, ZULETZT_GRENZE)'));
    expect(funktion('zuletztStand'), contains('.slice(0, ZULETZT_GRENZE)'));
  });

  test('gemerkt je Konto, erst nach zwei Sekunden, nie fremd oder im '
      'Papierkorb', () {
    expect(
      app,
      contains(
        'const zuletztSchluessel = () => `\${ZULETZT_MERKER}|'
        "\${sitzung ? sitzung.name : ''}`;",
      ),
    );
    final plane = funktion('zuletztPlane');
    expect(plane, contains('if (!a || fremd || korb) return;'));
    expect(plane, contains('setTimeout('));
    expect(plane, contains('ZULETZT_AB_MS'));
    // Nur, wenn noch dasselbe Foto offen ist.
    expect(plane, contains('jetzt.id === a.id'));
    expect(funktion('oeffne'), contains('zuletztPlane(a, fremd, korb);'));
    // Schliessen hält die Uhr an: ein kurz geöffnetes Foto zählt nicht.
    expect(funktion('schliesse'), contains('clearTimeout(zuletztUhr);'));
    // Ausgeschaltet merkt sich nichts.
    expect(
      funktion('zuletztMerke'),
      contains('if (!stand.an || !ids.length) return;'),
    );
  });

  test('ausschalten und leeren löschen den Verlauf; leeren gilt auch für '
      'ältere Links', () {
    final schalten = funktion('zuletztSchalten');
    expect(schalten, contains('angesehen: [], geteilt: []'));
    final leeren = funktion('zuletztLeeren');
    expect(leeren, contains('geleert: new Date().toISOString()'));
    expect(leeren, contains('angesehen: [], geteilt: []'));
    final zeige = funktion('zeigeZuletzt');
    expect(zeige, contains("api('/api/v1/zuletzt/bearbeitet')"));
    expect(zeige, contains("api('/api/v1/zuletzt/geteilt')"));
    expect(zeige, contains('Date.parse(a.wann) > seit'));
    expect(zeige, contains('zuletztMische(stand.geteilt, vomServer)'));
    // Die Zeilen holt der Server – er lässt Gesperrtes und den Papierkorb weg.
    expect(
      funktion('zuletztAufnahmen'),
      contains("api('/api/v1/aufnahmen/liste'"),
    );
  });

  test('Teilen aus dem Browser kommt in den Verlauf', () {
    final teile = funktion('teile');
    expect(
      "zuletztMerke('geteilt'".allMatches(teile),
      hasLength(2),
      reason: 'beide Wege, die teilen: sofort und nach dem zweiten Tipp',
    );
  });

  test('alle neuen Texte auch auf Englisch', () {
    final deutsch = <String>{
      for (final m in RegExp(r"\bt\('((?:[^'\\]|\\.)*)'").allMatches(
        [funktion('zuletztKopf'), funktion('zeigeZuletzt')].join('\n'),
      ))
        m[1]!,
      for (final m in RegExp(
        r"\{ art: '\w+', text: '([^']+)', leer: '([^']+)' \}",
      ).allMatches(app)) ...[m[1]!, m[2]!],
    };
    expect(deutsch.length, greaterThanOrEqualTo(10));
    for (final d in deutsch) {
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });
}
