import 'dart:io';

import 'package:test/test.dart';

/// „In meine Bibliothek übernehmen“ im Browser (#700) – am Quelltext
/// geprüft wie in web_ablaeufe_test.dart.
void main() {
  late String app;
  late String seite;
  late String texte;
  setUpAll(() {
    app = File('web/app.js').readAsStringSync();
    seite = File('web/index.html').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
  });

  test('der Knopf im Betrachter: nur bei fremden Fotos, an die Freigabe', () {
    expect(seite, contains('id="uebernehmen"'));
    expect(app, contains(r"$('uebernehmen').hidden = !fremd || korb;"));
    expect(
      app,
      contains(
        r"await api(`${basis.slice(0, -'/aufnahmen'.length)}/uebernehmen`, "
        "{ methode: 'POST', json: { aufnahmen: [a.id] } });",
      ),
    );
    // In der Reihe der Knöpfe, sonst läge er über einem anderen.
    expect(app, contains("'laden', 'uebernehmen', 'teilen'"));
  });

  test('die Herkunft steht in den Angaben', () {
    expect(app, contains('if (d.herkunft) {'));
  });

  test('die neuen Texte gibt es auch auf Englisch', () {
    for (final d in [
      'In meine Bibliothek übernehmen',
      'In deine Bibliothek übernommen',
      'Liegt schon in deiner Bibliothek',
      'Liegt schon in deiner Bibliothek – im Papierkorb oder gesperrt',
      'Das Video wird noch vorbereitet – bitte gleich noch einmal',
      'Übernehmen ging nicht.',
      'Aus dem Album „{album}“ von {name}',
      'Übernommen am {tag}',
    ]) {
      expect(app.contains("t('$d'") || seite.contains(d), isTrue, reason: d);
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });
}
