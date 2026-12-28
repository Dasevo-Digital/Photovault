import 'dart:io';

import 'package:test/test.dart';

/// Heikle Fotos vor dem Teilen im Browser (#727) – am Quelltext geprüft wie
/// in web_uebernehmen_test.dart.
void main() {
  late String app;
  late String seite;
  late String texte;
  setUpAll(() {
    app = File('web/app.js').readAsStringSync();
    seite = File('web/index.html').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
  });

  test(
    'vor dem Anlegen fragt die Seite, und „Weglassen“ geht als ohne mit',
    () {
      final anlegen = app.indexOf('async function linkAnlegen(');
      final senden = app.indexOf("api('/api/v1/freigaben', { methode: 'POST'");
      final fragen = app.indexOf('await heikleFotos(linkFall)', anlegen);
      expect(fragen, greaterThan(anlegen));
      expect(fragen, lessThan(senden), reason: 'erst fragen, dann anlegen');
      expect(app, contains('koerper.ohne = heikel.map((a) => a.id);'));
      expect(app, contains("befehl('trotzdemTeilen', { ids:"));
    },
  );

  test('„Trotzdem teilen“ geht erst hinaus, wenn der Link steht', () {
    final anlegen = app.indexOf('async function linkAnlegen(');
    final ende = app.indexOf('\n}\n', anlegen);
    final rumpf = app.substring(anlegen, ende);
    final senden = rumpf.indexOf("api('/api/v1/freigaben', { methode: 'POST'");
    final merken = rumpf.indexOf('trotzdemTeilen(trotzdem)');
    expect(senden, greaterThan(0));
    expect(merken, greaterThan(senden), reason: 'erst anlegen, dann merken');
    // Abgebrochen oder gescheitert: nichts gemerkt.
    expect(rumpf.indexOf('trotzdemTeilen('), merken);
  });

  test('kann der Server nicht prüfen, wird ohne Frage geteilt', () {
    expect(
      app,
      contains(
        'return d && d.geprueft && Array.isArray(d.aufnahmen) '
        '? d.aufnahmen : [];',
      ),
    );
  });

  test('die Liste der Links nennt, was später dazukam, und lässt es weg', () {
    expect(app, contains('heikleFotos({ freigabe: x.id })'));
    expect(app, contains('/weglassen`'));
  });

  test('der Dialog zeigt die Fotos als Liste mit beiden Wahlen', () {
    for (final id in [
      'heikel-dialog',
      'heikel-liste',
      'heikel-trotzdem',
      'heikel-weglassen',
      'heikel-abbrechen',
    ]) {
      expect(seite, contains('id="$id"'), reason: id);
    }
  });

  test('die neuen Texte gibt es auch auf Englisch', () {
    for (final d in [
      'Vor dem Teilen ansehen',
      '1 Foto könnte heikel sein – etwa ohne Kleidung oder ein Kind in '
          'Badekleidung. Wer den Link hat, sieht es.',
      '{n} Fotos könnten heikel sein – etwa ohne Kleidung oder Kinder in '
          'Badekleidung. Wer den Link hat, sieht sie.',
      'Die Prüfung ist nur ein Hinweis und kann sich irren. Gemerkt wird '
          'nur „Trotzdem teilen“ – bei diesen Fotos wird danach nicht mehr '
          'gefragt.',
      'Weglassen',
      'Trotzdem teilen',
      '1 Foto möglicherweise heikel',
      '{n} Fotos möglicherweise heikel',
      'Fotos ansehen',
    ]) {
      expect(app.contains("t('$d'") || seite.contains(d), isTrue, reason: d);
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });
}
