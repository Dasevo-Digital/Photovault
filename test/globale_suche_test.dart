import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/services/globale_suche.dart';

/// Die globale Suche der Befehlspalette (#728): Treffer nach Art
/// gruppiert, Präfixe für eine Art, zuletzt die Satzsuche.
void main() {
  const kandidaten = [
    Fund(Fundart.befehl, 'Fotos', wert: 0),
    Fund(Fundart.befehl, 'Alben', wert: 2),
    Fund(Fundart.befehl, 'Personen', wert: 4),
    Fund(Fundart.befehl, 'Orte', wert: 6),
    Fund(Fundart.person, 'Oma Anni'),
    Fund(Fundart.person, 'Anna'),
    Fund(Fundart.person, 'Johanna'),
    Fund(Fundart.album, 'Urlaub Italien'),
    Fund(Fundart.album, 'Hochzeit'),
    Fund(Fundart.ort, 'Italien'),
    Fund(Fundart.ort, 'Zürich'),
    Fund(Fundart.reise, 'Italien 2019'),
    Fund(Fundart.schlagwort, 'Urlaub'),
    Fund(Fundart.schlagwort, 'Anlass'),
  ];

  List<String> titel(List<Fund> f) => [for (final x in f) x.titel];
  List<Fundart> arten(List<Fund> f) => [for (final x in f) x.art];

  test('ohne Eingabe nur die Befehle, wie bisher', () {
    expect(titel(paletteTreffer('', kandidaten)), [
      'Fotos',
      'Alben',
      'Personen',
      'Orte',
    ]);
    expect(titel(paletteTreffer('   ', kandidaten)), hasLength(4));
  });

  test('nach Art gruppiert, die Satzsuche zuletzt', () {
    final t = paletteTreffer('ital', kandidaten);
    expect(titel(t), ['Urlaub Italien', 'Italien', 'Italien 2019', 'ital']);
    expect(arten(t), [Fundart.album, Fundart.ort, Fundart.reise, Fundart.satz]);
    expect(t.last.wert, 'ital');
  });

  test('Anfang vor Wortanfang vor irgendwo', () {
    expect(titel(paletteTreffer('@an', kandidaten)), [
      'Anna',
      'Oma Anni',
      'Johanna',
    ]);
  });

  test('Präfixe beschränken auf eine Art, ohne Satzsuche', () {
    expect(arten(paletteTreffer('@an', kandidaten)).toSet(), {Fundart.person});
    expect(titel(paletteTreffer('#url', kandidaten)), ['Urlaub']);
    expect(titel(paletteTreffer('/url', kandidaten)), ['Urlaub Italien']);
    expect(titel(paletteTreffer('>al', kandidaten)), ['Alben']);
    // Ein Präfix allein listet alles dieser Art.
    expect(titel(paletteTreffer('#', kandidaten)), ['Urlaub', 'Anlass']);
    expect(paletteTreffer('@niemand', kandidaten), isEmpty);
  });

  test('ohne Präfix auch Befehle, Groß- und Kleinschreibung und Akzente '
      'egal', () {
    expect(titel(paletteTreffer('ALB', kandidaten)), ['Alben', 'ALB']);
    expect(titel(paletteTreffer('zur', kandidaten)), ['Zürich', 'zur']);
    expect(titel(paletteTreffer('zür', kandidaten)), ['Zürich', 'zür']);
  });

  test('je Art höchstens fünf, mit Präfix mehr', () {
    final viele = [
      for (var i = 0; i < 20; i++) Fund(Fundart.person, 'Person $i'),
    ];
    expect(
      paletteTreffer('person', viele).where((f) => f.art == Fundart.person),
      hasLength(5),
    );
    expect(paletteTreffer('@person', viele), hasLength(20));
  });

  test('zerlegePaletteneingabe', () {
    expect(zerlegePaletteneingabe(' @ Oma '), (
      nur: Fundart.person,
      text: 'Oma',
    ));
    expect(zerlegePaletteneingabe('Oma @'), (nur: null, text: 'Oma @'));
    expect(zerlegePaletteneingabe('>'), (nur: Fundart.befehl, text: ''));
  });
}
