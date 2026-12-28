import 'dart:io';

import 'package:photo_vault_server/src/freigabe_api.dart' show Freigabeapi;
import 'package:test/test.dart';

/// Abläufe der Weboberfläche, die am Quelltext von `web/app.js` geprüft
/// werden – wie in web_test.dart: Ein Browser läuft in diesen Tests nicht.
void main() {
  late String app;
  setUpAll(() => app = File('web/app.js').readAsStringSync());

  /// Der Körper der Funktion [name] bis zur nächsten Funktion auf oberster
  /// Ebene.
  String funktion(String name) {
    final beginn = app.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = app.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return app.substring(beginn, ende < 0 ? app.length : ende);
  }

  test('die Schwebevorschau stösst keine Videoumwandlung an', () {
    // Ohne HEVC stiess schon das Überfahren einer Kachel eine volle
    // Umwandlung an (#643); ein paar Sekunden Maus über einer Reihe von
    // Videos füllten die Reihe des Servers für alle Konten.
    final schwebe = funktion('schwebeStart');
    final fragen = RegExp(r'fassungUrl\(id, true\)[^,]*').allMatches(schwebe);
    expect(fragen, isNotEmpty);
    for (final f in fragen) {
      expect(f[0], contains('nurWennDa=1'));
    }
  });

  test('der Bewegungsteil eines Live Photos kommt erst nach Verweilen', () {
    // Wer durch 200 Live Photos blätterte, stellte sonst 200 Umwandlungen
    // in die Reihe des Servers (#643).
    final oeffne = funktion('oeffne');
    final vorab = oeffne.indexOf('holen(fassungUrl(a.partner, true)');
    expect(vorab, isNonNegative);
    final uhr = oeffne.lastIndexOf('liveUhr = setTimeout(', vorab);
    expect(uhr, isNonNegative);
    expect(oeffne.indexOf('LIVE_WARTEN)', vorab), isNonNegative);
    expect(oeffne.substring(0, uhr), contains('clearTimeout(liveUhr)'));
    expect(funktion('schliesse'), contains('clearTimeout(liveUhr)'));
  });

  test('die Karte lädt ab mittlerem Zoom nur ihren Ausschnitt', () {
    // Bis 3.87 lud sie je Zoomschritt alle Orte der Welt, ab Zoom 17 mit
    // allen Kennungen, und legte für jede Gruppe einen Marker an (#644).
    final lade = funktion('ladeOrte');
    expect(lade, contains('zoom >= KARTE_AUSSCHNITT_AB'));
    expect(lade, contains('&sued=\${r.getSouth()}&west=\${r.getWest()}'));
    expect(lade, contains('ausschnittEnthaelt(geladen.ausschnitt, sicht)'));
    // Die Kennungen einer Gruppe erst beim Antippen.
    expect(lade, contains('g.ids || (await api(`/api/v1/orte/zelle?'));
    expect(app, isNot(contains('json: { ids: g.ids }')));
  });

  test('eine neue Collage-Vorschau bricht die vorige ab', () {
    // Das Web verwarf nur das Ergebnis der vorigen Vorschau; am Server lief
    // sie weiter, beim Ziehen eines Reglers mehrere nebeneinander (#646).
    final zeichnen = funktion('collageZeichnen');
    final abbrechen = zeichnen.indexOf('collage.abbruch.abort()');
    final senden = zeichnen.indexOf("holen('/api/v1/collage'");
    expect(abbrechen, isNonNegative);
    expect(senden, greaterThan(abbrechen));
    expect(zeichnen, contains('signal: abbruch.signal'));
    expect(zeichnen, contains("x.name !== 'AbortError'"));
    expect(
      app,
      contains(
        "\$('collage-dialog').addEventListener('close', () => {\n"
        '  clearTimeout(collage.uhr);\n'
        '  if (collage.abbruch) collage.abbruch.abort();',
      ),
    );
  });

  test('die Frist des Papierkorbs geht nur als 1 bis 3650 Tage hinaus', () {
    // Ein geleertes Feld „nach … Tagen“ schickte Number('') = 0, und der
    // Server leerte daraufhin den ganzen Papierkorb endgültig.
    final einstellungen = funktion('zeigeEinstellungen');
    expect(einstellungen, isNot(contains('tage: Number(tage.value)')));
    final senden = RegExp(
      r"sende\('papierkorbFristSetzen', \{[^}]*tage: (\w+)",
    ).allMatches(einstellungen).map((m) => m[1]).toSet();
    expect(senden, isNotEmpty);
    expect(senden, everyElement(isIn({'n', 'tageGesendet'})));
    expect(einstellungen, contains('n >= 1 && n <= 3650'));
  });

  test('„Papierkorb leeren“ löscht genau die gezeigten Aufnahmen', () {
    // Mit {alle: true} löschte der Server alles, was in dem Moment im
    // Papierkorb lag – auch, was ein Telefon inzwischen hineingelegt hatte
    // und was die Rückfrage nicht mitzählte.
    expect(app, isNot(contains('alle: true')));
    expect(
      funktion('endgueltigLoeschen'),
      contains('json: { ids: aufnahmen.map((a) => a.id) }'),
    );
    expect(
      funktion('zeigePapierkorb'),
      contains('endgueltigLoeschen(d.aufnahmen)'),
    );
  });

  test(
    'nach einem Fehler beim Nachladen geht es erst nach einer Pause weiter',
    () {
      // Die Fehlermeldung steht in #ende, das damit sichtbar blieb; das
      // finally rief ladeMehr sofort wieder auf – Hunderte Anfragen je
      // Sekunde, solange der Server weg war oder 503 sagte.
      final lade = funktion('ladeMehr');
      final sofort = lade.indexOf('setTimeout(ladeMehr)');
      expect(sofort, isNonNegative);
      expect(lade.substring(0, sofort), contains('if (!gescheitert)'));
      expect(lade, contains('2 ** l.fehlversuche'));
      expect(lade, contains('liste.fehlversuche = 0'));
    },
  );

  test('die Suche zählt erst nach einem gelungenen Abruf weiter', () {
    // `pos` rückte vor der Anfrage vor: Jeder Fehlschlag übersprang 300
    // Treffer, und offline lief die Liste bis zum Ende aller Kennungen.
    final abruf = app.indexOf("await api('/api/v1/aufnahmen/liste'");
    expect(abruf, isNonNegative);
    final mehr = app.lastIndexOf('const mehr = async () => {', abruf);
    final weiter = app.indexOf('pos += stueck.length', mehr);
    expect(weiter, greaterThan(abruf));
  });

  test('wer sich nach einer abgelaufenen Sitzung anmeldet, bekommt eine '
      'frische Seite', () {
    // Nach einem 401 zeigte zeigeAnmeldung das Formular, und die neue
    // Anmeldung rief nur starte() auf: Zeitleiste, Suchfilter und
    // Duplikate des vorigen Kontos blieben stehen.
    expect(funktion('starte'), contains('warAngemeldet = true;'));
    final nach = funktion('nachAnmeldung');
    final neu = nach.indexOf(
      'if (warAngemeldet) { location.reload(); return; }',
    );
    expect(neu, isNonNegative);
    expect(nach.indexOf('await starte();'), greaterThan(neu));
  });

  test('eine Seite der Zeitleiste von vor dem Leeren ändert nichts mehr', () {
    // leeren() liess die laufende Anfrage stehen: Die nächste Ansicht
    // bekam sie als ihre erste Seite, und hole() schrieb Lesezeichen und
    // Liste der alten Ordnung in die neue.
    final beginn = app.indexOf('const zeitleiste = {');
    final ende = app.indexOf('  async holeSeite(', beginn);
    final z = app.substring(beginn, ende);
    expect(z, contains('leeren() { this.stand++; this.lauf = null;'));
    final hole = z.substring(z.indexOf('async hole()'));
    final pruefung = hole.indexOf('if (stand !== this.stand) return d;');
    expect(pruefung, isNonNegative);
    expect(hole.indexOf('this.weiter = d.weiter'), greaterThan(pruefung));
  });

  test('Dialoge legen bei einem Doppelklick nichts doppelt an', () {
    // Die Dialoge bleiben während der Anfrage offen; zweimal Enter legte
    // zwei Links, Regeln, gemerkte Suchen oder Personen gleichen Namens an.
    expect(app, contains('if (laufendeFormulare.has(ziel)) return;'));
    for (final form in ['form-link', 'form-autoregel', 'form-merken']) {
      final beginn = app.indexOf("\$('$form').addEventListener('submit'");
      expect(beginn, isNonNegative, reason: form);
      final ende = app.indexOf('\n});', beginn);
      expect(
        app.substring(beginn, ende),
        contains('einmalZugleich('),
        reason: form,
      );
    }
    expect(
      funktion('gesichterFertig'),
      contains("einmalZugleich(\$('gesicht-dialog')"),
    );
  });

  test('nach dem Hochladen in ein geteiltes Album nur dort neu zeichnen', () {
    // Am Ende des Uploads zeichnete die Seite das Album neu, wo auch immer
    // man inzwischen war – auch unter einem offenen Betrachter, dessen
    // Index danach auf ein anderes Foto zeigte.
    final album = funktion('zeigeGeteiltesAlbum');
    expect(
      album,
      isNot(contains('n: gut })); await zeigeGeteiltesAlbum(id);')),
    );
    expect(
      album,
      contains(
        "if (wurzel === 'geteilt' && teil === id && offen < 0) "
        'await zeigeGeteiltesAlbum(id);',
      ),
    );
  });

  test('eine Regel mit gelöschtem Zielalbum ist markiert (IMP-024)', () {
    // Vorher stand bei so einer Regel einfach kein Album – am Rechner heisst
    // sie „Zielalbum gelöscht – Regel bearbeiten“.
    final text = funktion('autoregelText');
    expect(
      text,
      contains(
        "else if (r.album) teile.push(`→ \${t('Zielalbum gelöscht – Regel "
        "bearbeiten')}`);",
      ),
    );
    expect(
      File('web/texte.js').readAsStringSync(),
      contains("  'Zielalbum gelöscht – Regel bearbeiten': '"),
    );
  });

  group('ungespeicherte Eingaben im Betrachter (#462)', () {
    /// Der Klick-Handler von [id]: eine Zeile oder bis zu seinem `});`.
    String klick(String id) {
      final beginn = app.indexOf("\$('$id').addEventListener('click'");
      expect(beginn, isNonNegative, reason: id);
      final zeile = app.substring(beginn, app.indexOf('\n', beginn));
      if (zeile.endsWith('});')) return zeile;
      return app.substring(beginn, app.indexOf('\n});', beginn));
    }

    test('Blättern, Schliessen, Ort setzen und Seitenwechsel fragen erst', () {
      // Jeder dieser Wege zeichnete die Angaben neu oder schloss den
      // Betrachter: Eine geänderte, nicht gespeicherte Beschreibung ging
      // still verloren.
      final blaettere = funktion('blaettere');
      expect(blaettere, contains('await eingabenFreigeben()'));
      expect(
        'oeffne(offen'.allMatches(app).length,
        'oeffne(offen'.allMatches(blaettere).length,
        reason: 'Blättern nur über blaettere()',
      );
      expect(
        funktion('schliesseBetrachter'),
        contains('(await eingabenFreigeben())) schliesse();'),
      );
      expect(app, isNot(contains("addEventListener('click', schliesse)")));
      expect(
        app,
        contains("\$('zu').addEventListener('click', schliesseBetrachter);"),
      );
      final wisch = funktion('wischEnde');
      expect(wisch, isNot(contains('oeffne(')));
      expect(wisch, isNot(contains('schliesse()')));
      expect(wisch, contains('schliesseBetrachter()'));
      // Die Tasten im Betrachter.
      final tasten = app.substring(
        app.indexOf('    if (offen >= 0) {\n      if (strg) return;'),
        app.indexOf("else if (taste === 'i' || taste === 'I')"),
      );
      expect(tasten, isNot(contains('schliesse()')));
      expect(tasten, isNot(contains('oeffne(')));
      expect(tasten, contains('await blaettere(1)'));
      // Dieselbe Esc schlösse sonst die Rückfrage gleich wieder.
      expect(
        tasten,
        contains(
          "if (taste === 'Escape') { e.preventDefault(); "
          'await schliesseBetrachter(); }',
        ),
      );
      // Ort setzen.
      expect(
        app,
        contains(
          'if (await eingabenFreigeben()) ortDialog([a], Boolean(d.ort), '
          'zeigeAngaben);',
        ),
      );
      // Verweise in den Angaben, Entwickeln, Diashow, Papierkorb.
      final verweis = funktion('verweisAusDemBetrachter');
      final frei = verweis.indexOf('await eingabenFreigeben()');
      expect(frei, greaterThan(verweis.indexOf('e.preventDefault()')));
      expect(verweis.indexOf('schliesse();'), greaterThan(frei));
      expect(funktion('verweise'), contains('verweisAusDemBetrachter(a)'));
      expect(funktion('zeigeAngaben'), contains('verweisAusDemBetrachter(v)'));
      for (final id in ['bearbeiten', 'diashow-knopf', 'weg', 'holen']) {
        expect(klick(id), contains('await eingabenFreigeben()'), reason: id);
      }
      expect(funktion('inDenKorb'), contains('await eingabenFreigeben()'));
      // Seitenwechsel: Zurück im Browser, ein Verweis, eine neue Adresse.
      expect(app, isNot(contains("addEventListener('hashchange', zeigeWeg)")));
      expect(
        app,
        contains("window.addEventListener('hashchange', wegGewechselt);"),
      );
      final weg = funktion('wegGewechselt');
      final zurueck = weg.indexOf(
        "history.replaceState(history.state, '', wegAdresse(gezeigterWeg));",
      );
      expect(zurueck, isNonNegative);
      expect(weg.indexOf('await eingabenFreigeben()'), greaterThan(zurueck));
      expect(weg, contains('if (!frei) return;'));
      expect(funktion('zeigeWeg'), contains('gezeigterWeg = location.hash;'));
      // Und der Tab: Der Browser warnt, solange etwas offen ist.
      final tab = app.indexOf("window.addEventListener('beforeunload'");
      expect(tab, isNonNegative);
      expect(
        app.substring(tab, app.indexOf('\n});', tab)),
        allOf(
          contains('if (!offeneEingaben().length) return;'),
          contains('e.preventDefault();'),
        ),
      );
    });

    test('mit der Einstellung wird gespeichert, sonst gefragt', () {
      // Speichern-Knopf, Verlassen des Felds und jeder Wechsel gehen über
      // denselben Befehl.
      expect("befehl('beschreibungSetzen'".allMatches(app), hasLength(1));
      final feld = funktion('beschreibungsfeld');
      expect(feld, contains("befehl('beschreibungSetzen'"));
      expect(feld, contains("text.addEventListener('blur'"));
      expect(
        feld,
        contains(
          'if (beschreibungSelbst && eingabe.geaendert()) eingabe.sichern()',
        ),
      );
      // Ein neu gezeichnetes Feld für dasselbe Foto behält den Entwurf.
      expect(feld, contains('text.value = entwurf ?? gespeichert;'));
      final frei = funktion('gibEingabenFrei');
      expect(frei, contains('if (e.selbst && beschreibungSelbst) {'));
      // Scheitert das Speichern: Meldung, und es bleibt beim Alten.
      expect(
        frei,
        contains(
          'try { await e.sichern(); } catch (x) { '
          'meldung(nichtGespeichert(x), true); return false; }',
        ),
      );
      expect(frei, contains('!(await frageNachEingabe(e))'));
      // Die Rückfrage: speichern, verwerfen oder abbrechen.
      final frage = funktion('frageNachEingabe');
      expect(frage, contains("\$('eingabe-verwerfen').onclick"));
      expect(frage, contains("\$('eingabe-abbrechen').onclick"));
      expect(frage, contains('await e.sichern(); fertig(true);'));
      final html = File('web/index.html').readAsStringSync();
      for (final id in [
        'eingabe-dialog',
        'eingabe-frage',
        'eingabe-meldung',
        'eingabe-abbrechen',
        'eingabe-verwerfen',
        'eingabe-sichern',
      ]) {
        expect(html, contains('id="$id"'), reason: id);
      }
      // Ein Kommentar geht nie von selbst hinaus.
      expect(funktion('kommentarBereich'), contains('selbst: false'));
      // Die Einstellung gilt für diesen Browser und ist zunächst aus.
      expect(
        app,
        contains("localStorage.getItem(BESCHREIBUNG_MERKER) === '1'"),
      );
      final einstellungen = funktion('zeigeEinstellungen');
      expect(
        einstellungen,
        contains("zeile('Beschreibung beim Verlassen automatisch speichern'"),
      );
      expect(
        einstellungen,
        contains("localStorage.setItem(BESCHREIBUNG_MERKER, an ? '1' : '0')"),
      );
    });

    test('die neuen Texte gibt es auch auf Englisch', () {
      final texte = File('web/texte.js').readAsStringSync();
      final deutsch = <String>{
        'Verwerfen',
        'Abbrechen',
        'Speichern',
        'Senden',
        'Die Beschreibung ist nicht gespeichert: {grund}',
        for (final m in RegExp(
          r"(?:frage|sichernText): '([^']+)'",
        ).allMatches(app))
          m[1]!,
        for (final m in RegExp(
          r"zeile\('(Beschreibung beim Verlassen[^']*)', '([^']+)'",
        ).allMatches(app)) ...[m[1]!, m[2]!],
      };
      expect(deutsch, hasLength(9));
      for (final d in deutsch) {
        expect(texte, contains("  '$d': '"), reason: d);
      }
    });
  });

  test('SRV-040 Freigaben ohne lesbaren Link: Hinweis, kein Kopieren, '
      'Löschen bleibt', () {
    // Nach einem ersetzten server.schluessel antwortete die Liste mit 500;
    // jetzt kommen die Freigaben mit `link: null` und einem `hinweis`.
    final f = funktion('zeigeFreigaben');
    expect(
      f,
      contains("if (d.hinweis) ul.append(el('li', 'fehler', t(d.hinweis)))"),
    );
    expect(
      f,
      contains("x.link ? null : t('Link nicht mehr lesbar – neu anlegen')"),
    );
    expect(f, contains('kopieren.hidden = !x.link;'));
    expect(f, contains("el('button', null, t('Löschen'))"));
    final texte = File('web/texte.js').readAsStringSync();
    expect(texte, contains("  'Link nicht mehr lesbar – neu anlegen': '"));
    expect(texte, contains("  '${Freigabeapi.linksUnlesbar}': '"));
  });

  test('WEB-177 Konten: Passwort neu setzen und TOTP zurücksetzen für '
      'andere Konten, mit Rückfrage', () {
    // Die API bot beides an (/konten/<id>/passwort, /totp-zuruecksetzen),
    // die Weboberfläche nicht.
    final verwaltung = funktion('zeigeVerwaltung');
    expect(
      verwaltung,
      contains(
        "if (!k.du) { const b = el('button', null, t('Passwort neu setzen …'));",
      ),
    );
    expect(
      verwaltung,
      contains(
        "if (!k.du && k.totp) { const b = el('button', null, t('TOTP zurücksetzen'));",
      ),
    );

    final zurueck = funktion('setzeTotpZurueck');
    final frage = zurueck.indexOf('if (!confirm(');
    final ruf = zurueck.indexOf('/totp-zuruecksetzen');
    expect(frage, isNonNegative);
    expect(ruf, greaterThan(frage), reason: 'erst die Rückfrage');

    final abschicken = app.substring(
      app.indexOf("\$('form-kontopasswort').addEventListener('submit'"),
    );
    final pruefung = abschicken.indexOf(
      'f.passwort.value !== f.passwort2.value',
    );
    final senden = abschicken.indexOf(
      "/passwort`, { methode: 'POST', json: { neu: f.passwort.value } }",
    );
    expect(pruefung, isNonNegative);
    expect(senden, greaterThan(pruefung));
    expect(abschicken.substring(senden), contains('m.textContent = x.message'));

    final index = File('web/index.html').readAsStringSync();
    final dialog = RegExp(
      r'<dialog id="kontopasswort-dialog">.*?</dialog>',
      dotAll: true,
    ).firstMatch(index)?[0];
    expect(dialog, isNotNull);
    expect(dialog, contains('type="password"'));
    expect(dialog, isNot(contains('required')));

    final texte = File('web/texte.js').readAsStringSync();
    final deutsch = {
      for (final m in RegExp(r"t\('([^']+)'").allMatches(
        funktion('oeffneKontopasswort') +
            zurueck +
            abschicken.substring(0, senden + 400),
      ))
        m[1]!,
      'Passwort neu setzen …',
      'TOTP zurücksetzen',
      'Alle Geräte des Kontos werden dabei abgemeldet.',
      'Passwort setzen',
    };
    expect(deutsch, contains('TOTP von „{name}“ zurückgesetzt.'));
    for (final d in deutsch) {
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });

  test('WEB-087 WEB-167 Mit Ort oder ohne: beim Teilen und danach, für '
      'Alben und die ganze Bibliothek', () {
    final teilungen = funktion('zeigeTeilungen');
    expect(teilungen, contains('const ort = ortWahl(z.mitOrt'));
    expect(
      teilungen,
      contains("teileMit(z.konto, recht.value === '1', ort.value === '1')"),
    );
    expect(
      funktion('teileMit'),
      contains('const json = { beitragen, mitOrt };'),
    );
    expect(funktion('teileMit'), contains("{ methode: 'PUT', json }"));
    expect(
      app,
      contains(
        "teileMit(konto, \$('konten-recht').value === '1', "
        "\$('konten-ort').value === '1', \$('konten-frei-ab').value)",
      ),
    );
    // Zeitkapsel (#612): ein Datum je Teilung, leer heisst sofort.
    expect(teilungen, contains('kapselWahl(z.freiAb'));
    expect(
      funktion('teileMit'),
      contains(
        'json.freiAb = tag ? new Date(`\${tag}T00:00:00`).toISOString() : null',
      ),
    );
    final partner = funktion('zeigePartner');
    expect(partner, contains('const ort = ortWahl(k.mitOrt'));
    // Allein `mitOrt`: Die Einschränkung bleibt am Server, wie sie ist.
    expect(
      partner,
      contains("{ methode: 'PUT', json: { mitOrt: ort.value === '1' } }"),
    );
    expect(
      app,
      contains("json: { mitOrt: \$('partner-ort').value === '1' } }"),
    );
    // Ohne Ort kommt ein JPEG (oder MP4): der Name dazu.
    expect(app, contains("\$('laden').download = ladename(a);"));
    expect(app, contains("a.art === 'video' ? 'mp4' : 'jpg'"));

    final index = File('web/index.html').readAsStringSync();
    for (final id in ['konten-ort', 'partner-ort']) {
      expect(index, contains('<select id="$id" aria-label="Ort">'));
    }
    final texte = File('web/texte.js').readAsStringSync();
    final deutsch = {
      for (final m in RegExp(
        r"t\('([^']+)'",
      ).allMatches(funktion('ortWahl') + teilungen + partner))
        m[1]!,
      for (final m in RegExp(
        r'<p class="leise klein">(„Mit Ort“[^<]+)</p>',
      ).allMatches(index))
        m[1]!,
    };
    expect(deutsch, containsAll(['Ohne Ort', 'Mit Ort', 'Ort für {name}']));
    for (final d in deutsch) {
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });

  test('die Liste zeigt eine Datierung, wie sie gilt (#486)', () {
    // Eine Datierung setzt immer auch „geschätzt“; der Zweig dafür kam
    // zuerst und zeigte „01.01.85 (geschätzt)“ statt „1985“.
    final datum = RegExp(
      r"case 'datum': text = ([^;]+);",
    ).firstMatch(funktion('zelleVon'))![1]!;
    expect(datum, startsWith('a.datierung ? aufnahmedatumText('));
    expect(
      datum.indexOf('a.datierung'),
      lessThan(datum.indexOf('a.geschaetzt')),
    );
  });

  test('ein Ort ohne Koordinaten steht in den Angaben (#484)', () {
    final angaben = funktion('zeigeAngaben');
    expect(angaben, contains('d.ortOhneKoordinaten'));
    expect(angaben, contains("t('ohne Koordinaten')"));
    expect(
      File('web/texte.js').readAsStringSync(),
      contains("  'ohne Koordinaten': '"),
    );
  });

  test('jeder Fehler der Beschriftungsvorschläge hat einen Text (#488)', () {
    // Der Dialog übersetzte nur fünf Codes; endete etwa die Teilung, stand
    // bloß „unbekannt“ da.
    final js = File('web/beschriftungen.js').readAsStringSync();
    final beginn = js.indexOf('function sammlungsFehler(');
    final fehlerText = js.substring(beginn, js.indexOf('\n}\n', beginn));
    // Was der Weg senden kann: die Antworten der Beschriftungs-API, der
    // Zugang über die Teilungs-API und die Codes des Dienstes.
    final teilung = File('lib/src/teilung_api.dart').readAsStringSync();
    final quellen = [
      File('lib/src/beschriftung_api.dart').readAsStringSync(),
      teilung.substring(
        teilung.indexOf('Future<Response> _beschriftung('),
        teilung.indexOf('// --- Kommentare'),
      ),
    ];
    final codes = {
      for (final q in quellen)
        for (final m in RegExp(r"'fehler': '(\w+)'").allMatches(q)) m[1]!,
      for (final m in RegExp(r"FormatException\('(pv_\w+)'\)").allMatches(
        File(
          '../kern/lib/services/beschriftungsvorschlaege.dart',
        ).readAsStringSync(),
      ))
        m[1]!,
    };
    expect(codes, containsAll(['unbekannt', 'pv_beschriftung_aufnahme']));
    for (final code in codes) {
      expect(
        fehlerText,
        anyOf(contains('    $code: '), contains('    $code,')),
        reason: code,
      );
    }
    expect(fehlerText, contains("code === 'pv_anfrage_grenze'"));
    // Ein unbekannter Code bleibt kein roher Bezeichner.
    expect(fehlerText, contains("t('Fehler {n}', { n: fehler.status })"));
    expect(app, contains('f.code = daten.fehler'));

    final texte = File('web/texte.js').readAsStringSync();
    for (final m in RegExp(r"'([A-ZÄÖÜ][^']+\.)'").allMatches(fehlerText)) {
      expect(texte, contains("  '${m[1]}': '"), reason: m[1]);
    }
  });

  test('Wasserzeichen im Link-Dialog (#497): nur mit Haken, Text als PNG, '
      'jeder Text übersetzt', () {
    // Ohne Haken geht kein Feld `wasserzeichen` hinaus – ein alter Server
    // kennte es ohnehin nicht, und ein neuer rechnete sonst ein leeres
    // Zeichen ein.
    final fuer = funktion('wasserzeichenFuerLink');
    expect(fuer, contains('if (!f.wasserzeichen.checked) return null;'));
    expect(fuer, contains('bild: wasserzeichenTextBild('));
    expect(fuer, contains("art: 'text'"));
    final anlegen = funktion('linkAnlegen');
    expect(anlegen, contains('wasserzeichenFuerLink(f)'));
    expect(anlegen, contains('...(wasserzeichen ? { wasserzeichen } : {})'));
    // Gezeichnet wie in den Apps (zierbild/wasserzeichen_text.dart): Rand,
    // Schatten und die Breite der grössten Ansicht der Gäste.
    final app = File('web/app.js').readAsStringSync();
    expect(app, contains('const WZ_ANSICHT = 2560;'));
    expect(app, contains('const WZ_RAUM = 0.15;'));
    final bild = funktion('wasserzeichenTextBild');
    expect(bild, contains('z.shadowBlur = 0.08 * g;'));
    expect(bild, contains('z.shadowOffsetY = 0.03 * g;'));
    expect(bild, contains("toDataURL('image/png')"));
    final kern = File(
      '../zierbild/lib/wasserzeichen_text.dart',
    ).readAsStringSync();
    expect(kern, contains('const _schattenraum = 0.15;'));
    expect(kern, contains('blurRadius: schriftgroesse * 0.08'));
    expect(kern, contains('offset: Offset(0, schriftgroesse * 0.03)'));

    // Jeder neue Text hat eine englische Fassung.
    final html = File('web/index.html').readAsStringSync();
    final beginn = html.indexOf('<input name="wasserzeichen"');
    final ende = html.indexOf('</div>', html.indexOf('id="link-wz-original"'));
    expect(beginn, isNonNegative);
    final teil = html.substring(beginn, ende);
    final texte = File('web/texte.js').readAsStringSync();
    final gefunden = [
      for (final m in RegExp(r'>([^<>]+)<').allMatches(teil))
        if (m[1]!.trim().isNotEmpty && !m[1]!.trim().endsWith('%'))
          m[1]!.trim(),
      for (final quelle in [fuer, anlegen])
        for (final m in RegExp(r"t\('([^']+)'").allMatches(quelle)) m[1]!,
      'mit Wasserzeichen',
      'Wasserzeichen nicht lesbar – Bilder gesperrt, neu anlegen',
      Freigabeapi.wasserzeichenUngueltig,
    ];
    expect(gefunden, contains('Unten rechts'));
    expect(
      funktion('zeigeFreigaben'),
      contains("x.wasserzeichen ? t('mit Wasserzeichen') : null"),
    );
    // Ein gesetztes, aber unlesbares Zeichen (#497): Der Server zeigt die
    // Bilder dann nicht; die Liste sagt, warum.
    expect(
      funktion('zeigeFreigaben'),
      contains(
        "x.wasserzeichenUnlesbar ? t('Wasserzeichen nicht lesbar – Bilder "
        "gesperrt, neu anlegen') : null",
      ),
    );
    for (final text in gefunden) {
      expect(texte, contains("  '$text': '"), reason: text);
    }
  });

  group('Auf den Fernseher (#542)', () {
    late String html;
    setUpAll(() => html = File('web/index.html').readAsStringSync());

    test('der Knopf ist verborgen, bis der Browser ein Ziel meldet', () {
      final knopf = RegExp(r'<button id="fernseher"[^>]*>').firstMatch(html);
      expect(knopf, isNotNull);
      expect(knopf![0], contains(' hidden'));
      // Ein Ziel melden nur diese beiden; ohne sie bleibt der Weg leer.
      expect(
        app,
        contains("addEventListener('webkitplaybacktargetavailabilitychanged'"),
      );
      expect(app, contains("e.availability === 'available'"));
      expect(
        app,
        contains('remote.watchAvailability((da) => { fernseherDa = da;'),
      );
      // Gezeigt wird er nur mit Ziel, bei eigenen Videos.
      final bar = funktion('fernsehbar');
      expect(bar, contains('fernseherDa'));
      expect(bar, contains("a.art === 'video'"));
      expect(bar, contains('!fremdeAufnahme(a)'));
      expect(
        funktion('oeffne'),
        contains("\$('fernseher').hidden = !fernsehbar(a);"),
      );
      expect(
        funktion('zeigeFernseher'),
        contains("\$('fernseher').hidden = !da;"),
      );
      // Und er rückt mit den anderen Knöpfen zusammen.
      expect(funktion('ordneKnoepfe'), contains("'fernseher'"));
    });

    test('der Fernseher bekommt eine Fernsehadresse, und die Wahl des '
        'Geräts folgt dem Tipp ohne Warten auf das Netz', () {
      expect(funktion('bereiteFernsehenVor'), contains('/fernsehadresse`'));
      final tipp = app.substring(
        app.indexOf("\$('fernseher').addEventListener('click'"),
        app.indexOf('function fernsehstand('),
      );
      final wechsel = tipp.indexOf('aufFernsehadresse(z);');
      expect(wechsel, isNonNegative);
      // Das einzige await vor dem Wechsel steht im seltenen Zweig ohne
      // Adresse.
      final vorher = tipp.substring(0, wechsel);
      expect(RegExp('await ').allMatches(vorher).length, 1);
      expect(vorher, contains('if (!z) {'));
      expect(
        tipp.substring(wechsel),
        contains('v.webkitShowPlaybackTargetPicker()'),
      );
      expect(tipp.substring(wechsel), contains('v.remote.prompt()'));
      // Kein Cast-SDK: Die Inhaltsregel erlaubt keine fremden Skripte.
      expect(html, isNot(contains('gstatic.com')));
      expect(app, isNot(contains('cast_sender')));
    });

    test('die Texte gibt es auf Englisch', () {
      final texte = File('web/texte.js').readAsStringSync();
      for (final text in [
        'Auf dem Fernseher abspielen',
        'Das Video lässt sich gerade nicht an den Fernseher geben.',
      ]) {
        expect(texte, contains("  '$text': '"), reason: text);
      }
    });
  });

  test('die Angaben nennen die benannten Tiere (#542)', () {
    final angaben = funktion('zeigeAngaben');
    expect(angaben, contains('d.tiere && d.tiere.length'));
    expect(angaben, contains("el('span', 'marke', x.name)"));
  });

  test('der Jahresfilm taktet im Browser wie am Rechner (#685)', () {
    // Dieselben Zeiten wie packages/gelaende/lib/diashow.dart
    // (diashowJeBild, diashowUeberblendung, diashowTitel, diashowKapitel,
    // diashowSchluss) – sonst liefe der Film im Browser anders lang.
    final zeile = RegExp(r'const DIAVIDEO = \{([^}]*)\}').firstMatch(app)![1]!;
    final werte = {
      for (final m in RegExp(r'(\w+): (\d+)').allMatches(zeile))
        m[1]!: int.parse(m[2]!),
    };
    expect(werte, containsPair('jeBild', 3500));
    expect(werte, containsPair('ueberblendung', 800));
    expect(werte, containsPair('titel', 2500));
    expect(werte, containsPair('kapitel', 2000));
    expect(werte, containsPair('schluss', 3500));
    expect(werte, containsPair('hoechstens', 40));
    final moment = funktion('diavideoMoment');
    expect(moment, contains('bisEnde < DIAVIDEO.ueberblendung'));
    expect(moment, contains('i < ablauf.length - 1'));
    expect(funktion('jahresfilmAblauf'), contains('if (n <= 0) return;'));
  });

  group('am iPhone als Web-App (#738)', () {
    test('die Seite reicht unter die Ränder, die Leisten weichen aus', () {
      final html = File('web/index.html').readAsStringSync();
      final css = File('web/app.css').readAsStringSync();
      expect(html, contains('viewport-fit=cover'));
      // env() nur an einer Stelle; alles andere rechnet mit den Variablen.
      expect(RegExp(r'env\(safe-area-inset-').allMatches(css), hasLength(4));
      for (final regel in [
        '--kopf: calc(56px + var(--sicher-oben))',
        '--unten: calc(64px + var(--sicher-unten))',
        '#zu { top: calc(12px + var(--sicher-oben)); right: calc(12px + var(--sicher-rechts)); }',
      ]) {
        expect(css, contains(regel), reason: regel);
      }
    });

    test('ohne Zwischenablage kopiert ein Feld im offenen Dialog', () {
      final kopiere = funktion('kopiere');
      expect(kopiere, contains("document.querySelectorAll('dialog[open]')"));
      expect(kopiere, contains('ort.append(feld)'));
      expect(kopiere, isNot(contains('document.body.append(feld)')));
      // Scheitert es, steht nicht „Link kopiert“ da.
      expect(kopiere, contains("ok ? t('Link kopiert')"));
      expect(
        File('web/texte.js').readAsStringSync(),
        contains("'Kopieren ging nicht – bitte den Link markieren"),
      );
    });
  });

  group('Befehlspalette hinter ⌘K (#728)', () {
    test('öffnet nicht über einem Eingabefeld oder einem Dialog', () {
      final beginn = app.indexOf("document.addEventListener('keydown'");
      final ende = app.indexOf('\n});', beginn);
      final tasten = app.substring(beginn, ende);
      final feld = tasten.indexOf('/^(INPUT|TEXTAREA|SELECT)\$/');
      final dialog = tasten.indexOf("document.querySelector('dialog[open]')");
      final palette = tasten.indexOf('oeffnePalette()');
      expect(feld, isNonNegative);
      expect(dialog, isNonNegative);
      expect(palette, greaterThan(feld));
      expect(palette, greaterThan(dialog));
      expect(
        tasten,
        contains("strg && !e.shiftKey && (taste === 'k' || taste === 'K')"),
      );
      // Auch aus dem Betrachter: vor dessen „if (strg) return“.
      expect(palette, lessThan(tasten.indexOf('if (offen >= 0)')));
    });

    test('dieselben Präfixe und Gruppen wie am Rechner', () {
      expect(
        app,
        contains(
          "const PALETTE_PRAEFIXE = { '@': 'person', '#': 'schlagwort', "
          "'/': 'album', '>': 'befehl' };",
        ),
      );
      expect(
        app,
        contains(
          "const PALETTE_REIHE = ['befehl', 'person', 'album', 'ort', "
          "'reise', 'schlagwort'];",
        ),
      );
      final rechner = File(
        '../../lib/services/globale_suche.dart',
      ).readAsStringSync();
      for (final zeile in [
        "'@': Fundart.person,",
        "'#': Fundart.schlagwort,",
        "'/': Fundart.album,",
        "'>': Fundart.befehl,",
      ]) {
        expect(rechner, contains(zeile));
      }
      final treffer = funktion('paletteTreffer');
      // Ohne Eingabe nur die Befehle, sonst je Art fünf, zuletzt der Satz.
      expect(treffer, contains("kandidaten.filter((k) => k.art === 'befehl')"));
      expect(treffer, contains('jeArt = 5, nurEineArt = 60'));
      expect(treffer, contains("if (!nur && text) aus.push({ art: 'satz'"));
    });

    test('fragt nur, was der Server für die Seiten schon schickt', () {
      final laden = funktion('ladePalettenbestand');
      for (final pfad in [
        '/api/v1/suche/auswahl?sprache=',
        "'/api/v1/alben'",
        "'/api/v1/geteilt'",
        "'/api/v1/intelligente-alben'",
        '/api/v1/reisen?sprache=',
      ]) {
        expect(laden, contains(pfad), reason: pfad);
      }
      // Fehlt eine Quelle, fehlt nur sie.
      expect(RegExp(r'\.catch\(').allMatches(laden), hasLength(5));
      expect(laden, contains('w.schlagwoerter'));
      expect(laden, contains('.filter((a) => !a.zeitkapsel)'));
      // Enter öffnet den markierten Treffer, der Satz sucht nach dem Inhalt.
      expect(
        funktion('waehlePalette'),
        contains("palettenSuche(f.titel, 'inhalt')"),
      );
    });

    test('Dialog und Texte, auch auf Englisch', () {
      final html = File('web/index.html').readAsStringSync();
      for (final id in [
        'palette',
        'palette-feld',
        'palette-praefixe',
        'palette-liste',
      ]) {
        expect(html, contains('id="$id"'), reason: id);
      }
      final texte = File('web/texte.js').readAsStringSync();
      final gefunden = {
        'Suchen und springen',
        'Bereich, Person, Album, Ort, Reise oder Schlagwort',
        '@ Personen · # Schlagwörter · / Alben · > Befehle',
        'Strg/⌘ + K',
        for (final name in ['ladePalettenbestand', 'zeichnePalette'])
          for (final m in RegExp(r"t\('([^']+)'").allMatches(funktion(name)))
            m[1]!,
        for (final m in RegExp(r"(\w+): '([^']+)'").allMatches(
          app.substring(app.indexOf('const PALETTE_GRUPPEN')).split('\n').first,
        ))
          m[2]!,
      };
      expect(
        gefunden,
        containsAll(['Befehle', 'Schlagwörter', 'Nichts Passendes gefunden']),
      );
      for (final text in gefunden) {
        expect(texte, contains("'$text':"), reason: text);
      }
    });
  });
}
