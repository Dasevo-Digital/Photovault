import 'dart:convert';
import 'dart:io';

import 'package:kern/services/collage.dart';
import 'package:kern/services/jahresende.dart';
import 'package:kern/services/jahresrueckblick.dart' show Jahreszahl;
import 'package:test/test.dart';

/// Der Jahresrückblick zum Jahresende in der Weboberfläche (#684–#687) –
/// wie web_ablaeufe_test.dart am Quelltext geprüft, ohne Browser: die
/// Karte „Dein Jahr“ auf der Startansicht, die Höhepunkte, der Jahresfilm
/// mit Kapiteln und die Jahrescollage „12 Monate“.
void main() {
  late String app, rueckblick, index, texte, css;
  setUpAll(() {
    app = File('web/app.js').readAsStringSync();
    rueckblick = File('web/rueckblick.js').readAsStringSync();
    index = File('web/index.html').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
    css = File('web/app.css').readAsStringSync();
  });

  /// Der Körper der Funktion [name] in [quelle] bis zur nächsten Funktion
  /// auf oberster Ebene.
  String funktion(String quelle, String name) {
    final beginn = quelle.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = quelle.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return quelle.substring(beginn, ende < 0 ? quelle.length : ende);
  }

  /// Die deutschen Schlüssel aller t('…') in [quelle].
  Set<String> texteIn(String quelle) => {
    for (final m in RegExp(r"\bt\('((?:[^'\\]|\\.)*)'").allMatches(quelle))
      m[1]!,
  };

  /// Jeder Text in [deutsch] hat eine englische Fassung in texte.js.
  void allesUebersetzt(Set<String> deutsch) {
    expect(deutsch, isNotEmpty);
    for (final d in deutsch) {
      expect(texte, contains("  '$d': '"), reason: d);
    }
  }

  group('Karte „Dein Jahr“ auf der Startansicht (#684)', () {
    test('steht über den Erinnerungen und nur über der Zeitleiste', () {
      final karte = index.indexOf(
        '<div id="jahresende" role="region" '
        'aria-labelledby="jahresende-titel" hidden></div>',
      );
      expect(karte, isNonNegative);
      expect(index.indexOf('<div id="erinnerungen"'), greaterThan(karte));
      // Jede andere Liste im Raster blendet sie aus, die Zeitleiste holt
      // sie zurück.
      expect(
        funktion(app, 'zeigeListe'),
        contains(r"$('jahresende').hidden = true;"),
      );
      expect(
        funktion(app, 'zeigeFotos'),
        contains('zeigeJahresende().catch(() => {});'),
      );
      final zeige = funktion(app, 'zeigeJahresende');
      expect(
        zeige,
        contains(r"if (!liste || !liste.zeitleiste || $('bereich-raster')"),
      );
    });

    test('fragt den Server nach dem Datum des Browsers, einmal je Tag und '
        'Konto', () {
      final zeige = funktion(app, 'zeigeJahresende');
      expect(
        zeige,
        contains(r'api(`/api/v1/jahresende?heute=${heuteText()}`)'),
      );
      expect(
        zeige,
        contains(
          r"const fuer = `${heuteText()}|${sitzung ? sitzung.name : ''}`;",
        ),
      );
      expect(zeige, contains('if (jahresende.fuer !== fuer) {'));
      // Der Tag des Browsers steht in app.js – rueckblick.js wird erst
      // später geladen und darf ihn nicht noch einmal anlegen (ein
      // zweites `const` hielte das Skript an).
      expect(app, contains('const heuteText = () => {'));
      for (final f in Directory('web').listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (!name.endsWith('.js') || name == 'app.js') continue;
        expect(
          f.readAsStringSync(),
          isNot(contains(RegExp(r'(const|let|var|function)\s+heuteText\b'))),
          reason: name,
        );
      }
      // Der Rückblick fragt weiter nach demselben Tag.
      expect(rueckblick, contains(r'/api/v1/rueckblick?heute=${heuteText()}'));
    });

    test('merkt Weggeklicktes wie Rechner und Telefon (JahresendeMerker)', () {
      expect(app, contains("const JAHRESENDE_MERKER = 'pv-jahresende';"));
      final jahre = int.parse(
        RegExp(r'const JAHRESENDE_JAHRE = (\d+);').firstMatch(app)![1]!,
      );
      // So viele Jahre behält auch der Kern.
      final kern =
          jsonDecode(jahresendeAlsJson({for (var j = 2000; j < 2030; j++) j}))
              as Map;
      expect((kern['weggeklickt'] as List).length, jahre);
      expect(kern['weggeklickt'], [
        for (var j = 2030 - jahre; j < 2030; j++) j,
      ]);
      final wegklicken = funktion(app, 'jahresendeWegklicken');
      expect(
        wegklicken,
        contains('.sort((a, b) => a - b).slice(-JAHRESENDE_JAHRE)'),
      );
      expect(
        wegklicken,
        contains(
          'localStorage.setItem(JAHRESENDE_MERKER, '
          'JSON.stringify({ weggeklickt: jahre }))',
        ),
      );
      expect(
        funktion(app, 'jahresendeWeggeklickt'),
        contains('d.weggeklickt.filter(Number.isInteger)'),
      );
      expect(
        funktion(app, 'zeigeJahresende'),
        contains('jahresendeWeggeklickt().has(d.jahr)'),
      );
    });

    test('mit Tastatur und Bildschirmleser bedienbar', () {
      final zeige = funktion(app, 'zeigeJahresende');
      expect(zeige, contains("titel.id = 'jahresende-titel';"));
      expect(zeige, contains("zu.type = 'button';"));
      expect(
        zeige,
        contains(
          "zu.setAttribute('aria-label', t('Karte „Dein Jahr {jahr}“ "
          "ausblenden', { jahr }));",
        ),
      );
      // Die Bilder sind nur ein zweiter Weg für die Maus.
      expect(zeige, contains('bilder.tabIndex = -1;'));
      expect(zeige, contains("bilder.setAttribute('aria-hidden', 'true');"));
      expect(css, contains('.jahresende-zu:focus-visible'));
      expect(css, contains('main#inhalt #jahresende h2'));
    });

    test('die Zahlenzeile kommt vom Server, wie am Rechner und am Telefon '
        '(#695)', () {
      expect(
        funktion(app, 'zeigeJahresende'),
        contains('jahreszahlenText(d.zahlenzeile)'),
      );
      final text = funktion(app, 'jahreszahlenText');
      expect(text, startsWith('function jahreszahlenText(zeile)'));
      // Keine eigene Auswahl mehr, keine Orte.
      expect(text, isNot(contains('orte')));
      for (final art in Jahreszahl.values) {
        expect(
          funktion(app, 'jahreszahlWort'),
          contains("case '${art.name}':"),
          reason: art.name,
        );
      }
    });

    test('die Texte gibt es auf Englisch', () {
      final deutsch = {
        ...texteIn(funktion(app, 'jahreszahlWort')),
        ...texteIn(funktion(app, 'zeigeJahresende')),
      };
      expect(deutsch, contains('Karte „Dein Jahr {jahr}“ ausblenden'));
      allesUebersetzt(deutsch);
    });
  });

  group('Höhepunkte (#686)', () {
    test('je belegter Höhepunkt eine Karte, mit Weg wo es einen gibt', () {
      final h = funktion(rueckblick, 'rbHoehepunkte');
      for (final feld in [
        'staerksterTag',
        'zumErstenMal',
        'person',
        'reise',
        'vorjahr',
      ]) {
        expect(h, contains('if (h.$feld) {'), reason: feld);
      }
      expect(
        h,
        contains(
          r'ziel: `#/kalender/${tag.getFullYear()}/${tag.getMonth() + 1}/'
          r'${tag.getDate()}`',
        ),
      );
      expect(h, contains(r'ziel: `#/personen/${encodeURIComponent(p.id)}`'));
      expect(h, contains(r'ziel: `#/reisen/${encodeURIComponent(r.id)}`'));
      expect(h, contains(r'ziel: `#/jahresrueckblick/${v.jahr}`'));
      // Der Vergleich nach dem Massstab des Kerns (#695), nicht in Prozent.
      expect(h, contains('(v.unterschiede || []).map((u) =>'));
      expect(h, contains(r'`${v.jahr}: ${jahreszahlenText(v.zahlenzeile)}`'));
      expect(h, isNot(contains("t('{p} %")));
      // Orte in einem neuen Land stehen schon mit dem Land da.
      expect(
        h,
        contains('e.orte.filter((o) => !o.land || !neueLaender.has(o.land))'),
      );
      expect(
        funktion(rueckblick, 'zeigeJahresrueckblick'),
        contains('d.hoehepunkte ? rbHoehepunkte(jahr, d) : []'),
      );
    });

    test('der stärkste Tag hat einen eigenen Weg im Kalender', () {
      expect(
        app,
        contains(
          "case 'kalender': await ladeSkript('rueckblick.js'); "
          'await zeigeKalender(teile[1], teile[2], teile[3]); break;',
        ),
      );
      final kalender = funktion(rueckblick, 'zeigeKalender');
      expect(
        kalender,
        startsWith('async function zeigeKalender(jahr, monat, tag)'),
      );
      // Genau die Aufnahmen, die der Höhepunkt zählt: Der Server rechnet
      // sie mit der Regel des Kerns (#692), der Browser filtert nicht
      // selbst nach.
      expect(
        kalender,
        contains(r'api(`/api/v1/jahresrueckblick/tag/${schluessel}`)'),
      );
      expect(kalender, contains('zeigeListe({ aufnahmen: d.aufnahmen }, '));
      expect(kalender, isNot(contains('genauigkeit')));
    });

    test('die Texte gibt es auf Englisch', () {
      final deutsch = {
        ...texteIn(funktion(rueckblick, 'rbHoehepunkte')),
        ...texteIn(funktion(rueckblick, 'rbNamen')),
        ...texteIn(funktion(rueckblick, 'zeigeJahresrueckblick')),
      };
      expect(deutsch, contains('Tag mit den meisten Aufnahmen'));
      allesUebersetzt(deutsch);
    });
  });

  group('Jahresfilm (#685)', () {
    test('schreibeDiavideo folgt dem Ablauf mit Kapiteln', () {
      final schreibe = funktion(app, 'schreibeDiavideo');
      expect(
        schreibe,
        contains(
          'const ablauf = kapitel ? jahresfilmAblauf(kapitel.map((k) => '
          'k.anzahl), !!schluss) : diavideoAblauf(fotos.length);',
        ),
      );
      expect(schreibe, contains('const dauer = diavideoAblaufDauer(ablauf);'));
      expect(schreibe, contains('const m = diavideoMoment(ms, ablauf);'));
      expect(
        schreibe,
        contains('male(ablauf[m.abschnitt], m.fortschritt, 1);'),
      );
      expect(
        schreibe,
        contains(
          'if (m.naechster !== null) male(ablauf[m.naechster], 0, '
          'm.ueberblendung);',
        ),
      );
      // Fotos nach ihrer Nummer im Film, Karten mit Deckkraft.
      expect(schreibe, contains('maleDiavideoFoto(c, b, a.nummer, f, d);'));
      expect(
        schreibe,
        contains('maleDiavideoTitel(c, karte.titel, karte.untertitel, d);'),
      );
      expect(schreibe, contains('const vorn = fotoAb[m.abschnitt];'));
      // Der alte Takt ohne Kapitel ist im Ablauf aufgegangen.
      expect(app, isNot(contains('diavideoTakt(')));
      final titel = funktion(app, 'maleDiavideoTitel');
      expect(
        titel,
        startsWith(
          'function maleDiavideoTitel(c, titel, '
          'untertitel, deckkraft = 1)',
        ),
      );
      expect(titel, contains('c.globalAlpha = deckkraft;'));
      expect(titel, contains('  c.globalAlpha = 1;\n}\n'));
    });

    test('der Film kommt aus d.film, Monatsnamen in der Sprache der Seite', () {
      final film = funktion(app, 'oeffneJahresfilm');
      expect(
        film,
        contains(
          'const dazu = k.aufnahmen.slice(0, Math.max(0, DIAVIDEO.hoechstens '
          '- fotos.length));',
        ),
      );
      expect(
        film,
        contains('titel: filmMonat.format(new Date(jahr, k.monat - 1, 1))'),
      );
      expect(
        app,
        contains(
          "const filmMonat = new Intl.DateTimeFormat(GEBIET, { month: 'long' });",
        ),
      );
      // Die Schlusskarte mit derselben Zeile wie die Karte, aus dem Kern
      // (#695) – vorher ohne die Videos.
      expect(film, contains('jahreszahlenText(d.zahlenzeile) || null'));
      // Aus der eigenen Bibliothek, nicht aus der zuletzt offenen Liste.
      expect(
        film,
        contains("adresse: (a) => bildUrl(a.id, 'ansicht', a.stand),"),
      );
      // Die gewöhnliche Diashow bleibt ohne Kapitel.
      expect(
        funktion(app, 'oeffneDiavideo'),
        contains('oeffneDiavideoDialog({ fotos }, {'),
      );
      expect(index, contains('<h3 id="diavideo-titel">'));
      expect(
        funktion(rueckblick, 'zeigeJahresrueckblick'),
        contains('oeffneJahresfilm(jahr, d)'),
      );
    });

    test('die Texte gibt es auf Englisch', () {
      final deutsch = {
        ...texteIn(funktion(app, 'oeffneJahresfilm')),
        ...texteIn(funktion(app, 'oeffneDiavideo')),
        ...texteIn(funktion(rueckblick, 'zeigeJahresrueckblick')),
      };
      expect(deutsch, contains('Jahresfilm'));
      allesUebersetzt(deutsch);
    });
  });

  group('Jahrescollage „12 Monate“ (#687)', () {
    test('Vorlage, Format und Höchstzahl wie im Kern', () {
      final zeile = RegExp(
        r'const JAHRESCOLLAGE = \{([^}]*)\}',
      ).firstMatch(app)![1]!;
      expect(zeile, contains("vorlage: '$jahrescollageVorlageId'"));
      expect(zeile, contains("format: '${jahrescollageFormat.name}'"));
      expect(zeile, contains('hoechstens: $jahrescollageHoechstens'));
      expect(app, contains("  $jahrescollageVorlageId: '12 Monate',"));
    });

    test('nur diese Vorlage, keine Reihenfolge, das Jahr geht mit', () {
      final jahr = funktion(app, 'oeffneJahrescollage');
      expect(
        jahr,
        contains(
          'zeigeCollageDialog(t(\'Jahrescollage {jahr}\', { jahr }), '
          '[JAHRESCOLLAGE.vorlage]);',
        ),
      );
      expect(
        funktion(app, 'zeigeCollageDialog'),
        contains(r"$('collage-reihenfolge').hidden = !!collage.jahr;"),
      );
      expect(index, contains('<div id="collage-reihenfolge">'));
      expect(index, contains('<h3 id="collage-titel">'));
      expect(
        funktion(app, 'collageWahl'),
        contains('...(collage.jahr ? { jahr: collage.jahr } : {})'),
      );
      // Eine gewöhnliche Collage danach trägt kein Jahr und hat ihr Format
      // wieder.
      final gewoehnlich = funktion(app, 'oeffneCollage');
      expect(gewoehnlich, contains("vorlage: 'raster', jahr: null"));
      expect(
        gewoehnlich,
        contains('if (collage.jahr) collage.format = collage.gewohnt;'),
      );
      // Die Vorschau holt der Dialog wie jede Collage am Server.
      expect(
        funktion(app, 'collageZeichnen'),
        contains('body: JSON.stringify(collageWahl(true))'),
      );
      expect(
        funktion(rueckblick, 'zeigeJahresrueckblick'),
        contains(
          'oeffneJahrescollage(jahr, d.monatsbeste.map((m) => m.aufnahme))',
        ),
      );
    });

    test('die Texte gibt es auf Englisch', () {
      final deutsch = {
        ...texteIn(funktion(app, 'oeffneJahrescollage')),
        ...texteIn(funktion(app, 'zeigeCollageDialog')),
        ...texteIn(funktion(rueckblick, 'zeigeJahresrueckblick')),
        '12 Monate',
        // Die Meldung des Servers bei zu vielen Fotos der Jahrescollage.
        '$collageMindestens bis $jahrescollageHoechstens Fotos',
        'Jahrescollage gespeichert – sie steht in der Zeitleiste am {tag}.',
      };
      expect(deutsch, contains('Jahrescollage'));
      allesUebersetzt(deutsch);
    });
  });
}
