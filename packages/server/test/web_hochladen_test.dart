import 'dart:io';

import 'package:kern/services/import_service.dart' show unterstuetzteEndungen;
import 'package:test/test.dart';

/// Das Hochladen im Browser wie der Import am Rechner (#524), geprüft am
/// Quelltext von `web/hochladen.js` – wie web_test.dart: Ein Browser läuft
/// in diesen Tests nicht.
void main() {
  late String hochladen;
  late String app;
  late String index;
  late String texte;
  setUpAll(() {
    hochladen = File('web/hochladen.js').readAsStringSync();
    app = File('web/app.js').readAsStringSync();
    index = File('web/index.html').readAsStringSync();
    texte = File('web/texte.js').readAsStringSync();
  });

  String funktion(String quelle, String name) {
    final beginn = quelle.indexOf(RegExp('(async )?function $name\\('));
    expect(beginn, isNonNegative, reason: name);
    final ende = quelle.indexOf(RegExp(r'\n(async )?function '), beginn + 1);
    return quelle.substring(beginn, ende < 0 ? quelle.length : ende);
  }

  test('die Dateiauswahl nimmt, was der Import kennt, und XMP-Beilagen', () {
    final accept = RegExp(
      r'<input id="hochladen-datei"[^>]*accept="([^"]*)"',
    ).firstMatch(index)?[1];
    expect(accept, isNotNull);
    final eintraege = accept!.split(',').map((e) => e.trim()).toSet();
    expect(eintraege, containsAll(['image/*', 'video/*', '.xmp']));
    // Dieselbe Liste wie der Import: Was hier fehlt, liesse sich nicht
    // auswählen und fiele in einem Ordner als „übersprungen“ heraus; was
    // hier zu viel ist, lehnte der Server mit 415 ab.
    expect(
      eintraege.where((e) => e.startsWith('.') && e != '.xmp').toSet(),
      unterstuetzteEndungen,
    );
    // Ordner: ein eigenes Feld, im Ordner filtert das Skript selbst.
    expect(index, contains('<input id="hochladen-ordner" type="file"'));
    expect(index, contains('webkitdirectory'));
    expect(hochladen, contains("\$('hochladen-datei').accept"));
  });

  test('vorher prüfen, was schon da ist, und die Summe mitschicken', () {
    final vorpruefen = funktion(hochladen, 'hlVorpruefen');
    expect(vorpruefen, contains("'/api/v1/pruefsummen'"));
    // Höchstens 1000 Summen nimmt der Server je Anfrage.
    expect(hochladen, contains('const HL_BUENDEL_DATEIEN = 200;'));
    final lauf = funktion(hochladen, 'ladeHoch');
    expect(lauf, contains('if (e.sha256 && vorhanden[e.sha256])'));
    expect(lauf, contains('hl.ids.push(vorhanden[e.sha256]);'));
    final versuch = funktion(hochladen, 'hlVersuch');
    expect(versuch, contains('if (e.sha256) meta.sha256 = e.sha256;'));
    // Grosse Dateien und Heimnetze ohne HTTPS: in Stücken selbst gerechnet.
    final summe = funktion(hochladen, 'hlPruefsumme');
    expect(summe, contains('datei.size <= HL_SUBTLE_BIS'));
    expect(summe, contains('new Sha256()'));
    expect(hochladen, contains('class Sha256 {'));
  });

  test('XMP-Beilagen liest der Server, darktable nur für neue Fotos', () {
    final sammeln = funktion(hochladen, 'hlSammle');
    // Wie beilageNeben in der App: name.xmp oder name.ext.xmp, die neuere.
    expect(sammeln, contains(r'`${ordner}${hlOhneEndung(name)}.xmp`'));
    expect(sammeln, contains(r'`${ordner}${name}.xmp`'));
    expect(sammeln, contains('(y.lastModified || 0) - (x.lastModified || 0)'));
    final beilage = funktion(hochladen, 'hlLiesBeilage');
    expect(beilage, contains("'/api/v1/beilage'"));
    expect(beilage, contains('e.beilage.size > HL_BEILAGE_BIS'));
    expect(
      funktion(hochladen, 'hlVersuch'),
      contains('if (e.angaben) meta.xmp = e.angaben;'),
    );
    expect(
      funktion(hochladen, 'ladeHoch'),
      contains("if (r.ausgang === 'neu' && r.id && e.darktable)"),
    );
    final darktable = funktion(hochladen, 'hlDarktable');
    expect(darktable, contains('/api/v1/darktable/'));
    expect(darktable, contains("method: 'PUT'"));
    expect(
      darktable,
      contains('if (r.status === 501) hl.ohneDarktable = true;'),
    );
  });

  test('ein entpackter Takeout-Ordner nach den Regeln des Umzugs', () {
    // Dieselben Regeln wie Umzugsquelle.lies in der Rechner-App.
    final umzug = File(
      '../../lib/services/umzugsquelle.dart',
    ).readAsStringSync();
    expect(umzug, contains(r"RegExp(r'(\.supplemental-metadata)?\.json$'"));
    expect(
      umzug,
      contains("p.basename(pfad).toLowerCase() == 'metadata.json'"),
    );
    expect(umzug, contains('sekunden.abs() > 253402300799'));
    expect(
      umzug,
      contains("throw const FormatException('pv_umzug_mehrdeutig')"),
    );
    final sammeln = funktion(hochladen, 'hlSammle');
    expect(
      sammeln,
      contains(r"replace(/(\.supplemental-metadata)?\.json$/, '')"),
    );
    final rest = funktion(hochladen, 'hlTakeoutRest');
    expect(rest, contains("=== 'metadata.json'"));
    expect(rest, contains('titel.length <= 200'));
    final takeout = funktion(hochladen, 'hlMitTakeout');
    expect(takeout, contains('Math.abs(sekunden) > 253402300799'));
    expect(takeout, contains('(breite !== 0 || laenge !== 0)'));
    expect(takeout, contains('neu.favorit = true'));
    expect(takeout, contains('neu.alben = [album]'));
    final angaben = funktion(hochladen, 'hlLiesAngaben');
    expect(angaben, contains("t('Takeout-Angaben nicht eindeutig')"));
    // Angehalten statt ohne Angaben aufgenommen – und kein „Erneut
    // versuchen“ dafür.
    expect(angaben, contains('throw new HlAbgelehnt('));
    expect(
      funktion(hochladen, 'ladeHoch'),
      contains('nochmal: !(x instanceof HlAbgelehnt)'),
    );
    // Wie Beilagenangaben.alsText: Passt es nicht, fehlen Beschreibung und
    // Schlagwörter.
    final text = funktion(hochladen, 'hlAngabenText');
    expect(text, contains('const { beschreibung, schlagwoerter, ...rest }'));
    expect(hochladen, contains('const HL_ANGABEN_BIS = 4096;'));
  });

  test('vorübergehende Fehler wie in der App, verworfene Uploads neu', () {
    // Dieselben Pausen und Antworten wie TusHochladen im Kern.
    final tus = File('../kern/lib/abgleich/tus.dart').readAsStringSync();
    for (final s in [2, 5, 10, 20, 30]) {
      expect(tus, contains('Duration(seconds: $s)'));
    }
    expect(tus, contains('{408, 425, 429, 500, 502, 503, 504}'));
    expect(hochladen, contains('const HL_PAUSEN = [2, 5, 10, 20, 30];'));
    expect(
      hochladen,
      contains(
        'const HL_VORUEBERGEHEND = new Set([408, 425, 429, 500, 502, 503, 504]);',
      ),
    );
    final versuch = funktion(hochladen, 'hlVersuch');
    // Der Server hat den Upload gelöscht (#316): von vorn, mit neuem POST.
    expect(versuch, contains("=== 'pv_import_voruebergehend'"));
    expect(versuch, contains("return { ausgang: 'neuanfang'"));
    expect(versuch, contains("hlFrage(ort, 'HEAD', {})"));
    // Den Grund vom Server zeigen statt nur „gescheitert“.
    expect(versuch, contains('decodeURIComponent(fehler)'));
    expect(hochladen, contains('Retry-After'));
    // Abgelehnt wegen Format oder Grösse: Ein neuer Versuch hilft nicht.
    final format = RegExp(
      r'if \(angelegt\.status === 415\) return \{[^}]*\}',
    ).firstMatch(versuch)![0]!;
    expect(format, isNot(contains('nochmal')));
  });

  test('„Erneut versuchen“ setzt fort, statt bei Byte 0 neu anzulegen, und '
      'was keiner mehr fortsetzt, geht weg (#703)', () {
    final versuch = funktion(hochladen, 'hlVersuch');
    // Erst nachsehen, ob der Upload des letzten Versuchs noch da ist.
    expect(
      versuch,
      contains('let versatz = await hlFortsetzen(e, metadaten, warten);'),
    );
    expect(
      versuch.indexOf('hlFortsetzen('),
      lessThan(versuch.indexOf("'POST'")),
    );
    expect(versuch, contains('e.ort = ort;'));
    expect(versuch, contains('e.ortMeta = metadaten;'));
    // Mit einem Ergebnis des Servers, nach einem Neuanfang oder Abbruch ist
    // er erledigt.
    expect(
      RegExp(r'e\.ort = null;').allMatches(versuch).length,
      greaterThanOrEqualTo(4),
    );
    expect(versuch, isNot(contains('hlNachfragen(ort)')));
    expect(funktion(hochladen, 'hlNachfragen'), contains('e.ort = null;'));
    final fortsetzen = funktion(hochladen, 'hlFortsetzen');
    expect(fortsetzen, contains("hlFrage(ort, 'HEAD', {})"));
    expect(fortsetzen, contains("stand.headers.get('Upload-Length')"));
    expect(fortsetzen, contains("stand.headers.get('Upload-Offset')"));
    // Anders angekündigt: der alte geht weg.
    expect(
      fortsetzen,
      contains('if (e.ortMeta !== metadaten) { hlVerwirf(ort);'),
    );
    expect(
      funktion(hochladen, 'hlVerwirf'),
      contains("hlFrage(ort, 'DELETE', {})"),
    );
    // Schliessen oder eine neue Auswahl: Niemand setzt die gemerkten fort.
    expect(
      funktion(hochladen, 'hlZuruecksetzen'),
      contains('hlVerwirfGemerkte();'),
    );
    expect(funktion(hochladen, 'hlVerwirfGemerkte'), contains('...hl.offen'));
  });

  test('danach: erneut versuchen, ansehen, in ein Album legen', () {
    for (final id in [
      'hochladen-nochmal',
      'hochladen-ansehen',
      'hochladen-album',
      'hochladen-kammer',
      'hochladen-beleg',
    ]) {
      expect(index, contains('<button id="$id" type="button" hidden>'));
    }
    expect(hochladen, contains('zeigeAlbumDialog(hl.ids)'));
    final dialog = funktion(app, 'zeigeAlbumDialog');
    expect(dialog, contains('albumZiel = Array.isArray(ids) ? ids : null;'));
    expect(app, contains('const ziel = albumZiel || gewaehlte().map('));
    expect(
      app,
      contains("await befehl('albumFuellen', { albumId, ids: ziel });"),
    );
    expect(
      app,
      contains("case 'hochgeladen': await zeigeHochgeladen(); break;"),
    );
    expect(
      funktion(hochladen, 'zeigeHochgeladen'),
      contains("'/api/v1/aufnahmen/liste'"),
    );
  });

  test('jede Kennung gibt es, jeder Text hat eine englische Fassung', () {
    for (final m in RegExp(r"\$\('([\w-]+)'\)").allMatches(hochladen)) {
      expect(index, contains('id="${m[1]}"'), reason: m[1]);
    }
    final texteImSkript = {
      for (final m in RegExp(r"(?<![\w.$])t\('([^']+)'").allMatches(hochladen))
        m[1]!,
    };
    expect(texteImSkript, contains('Prüft, was schon da ist … {i} von {n}'));
    expect(texteImSkript, isNot(contains('Pv-Ausgang')));
    // Der Kasten des Hochladens samt Vorschau und Beleg (#528).
    final beginn = index.indexOf('<div id="hochladen-stand"');
    final ende = index.indexOf('<div id="ablage"', beginn);
    final html = {
      for (final m in RegExp(
        r'>([^<>]+)<',
      ).allMatches(index.substring(beginn, ende)))
        if (m[1]!.trim().isNotEmpty && m[1]!.trim() != '×') m[1]!.trim(),
    };
    expect(
      html,
      containsAll(['Erneut versuchen', 'Jetzt ansehen', 'Hochladen prüfen']),
    );
    // Was über eine Tabelle durch t() geht.
    for (final tabelle in ['HL_GRUENDE', 'HL_BELEG_ERGEBNIS']) {
      final block = RegExp(
        'const $tabelle = \\{([^}]*)\\}',
      ).firstMatch(hochladen)![1]!;
      for (final m in RegExp(r":\s*'([^']+)'").allMatches(block)) {
        expect(texte, contains("  '${m[1]}': '"), reason: m[1]);
      }
    }
    for (final text in {...texteImSkript, ...html}) {
      expect(texte, contains("  '$text': '"), reason: text);
    }
  });

  test('Vorschau: Regeln vorher zeigen, Regelstand mitschicken (#528)', () {
    final server = File('lib/src/hochladen.dart').readAsStringSync();
    int konstante(String name) => int.parse(
      RegExp('static const $name = ([0-9 *]+);')
          .firstMatch(server)![1]!
          .split('*')
          .map((x) => int.parse(x.trim()))
          .reduce((a, b) => a * b)
          .toString(),
    );
    // Die Grenzen der Anfrage an /api/v1/importplan wie am Server.
    expect(
      hochladen,
      contains('const HL_PLAN_DATEIEN = ${konstante('planDateien')};'),
    );
    expect(
      hochladen,
      contains('const HL_STELLEN = ${konstante('planStuecke')};'),
    );
    final bytes = int.parse(
      RegExp(
        r'const HL_PLAN_BYTES = (\d+) \* 1024;',
      ).firstMatch(hochladen)![1]!,
    );
    expect(bytes * 1024, lessThanOrEqualTo(konstante('planBytes')));

    // Ohne Regeln und in die Fotokammer keine Vorschau.
    final stand = funktion(hochladen, 'hlPlanstand');
    expect(stand, contains('if (kammerAn()) return null;'));
    expect(stand, contains('return j.regeln || j.vorgaben ? j : null;'));
    // Der Browser schickt Auszüge, der Server plant.
    expect(
      funktion(hochladen, 'hlPlanAnfrage'),
      contains("'/api/v1/importplan'"),
    );
    final stellen = funktion(hochladen, 'hlStellen');
    expect(stellen, contains("art === 'moov' || art === 'meta'"));
    expect(stellen, contains('if (mit.length <= HL_STELLEN) stellen = mit;'));
    // Alle Teile eines Plans unter demselben Regelstand.
    expect(
      funktion(hochladen, 'hlPlane'),
      contains(
        'if (regelstand !== null && j.regelstand !== regelstand) '
        'throw new HlRegelnGeaendert();',
      ),
    );
    // Den Regelstand trägt nur, was als neu geprüft ist – nie in die
    // Fotokammer.
    final lauf = funktion(hochladen, 'ladeHoch');
    expect(
      lauf,
      contains(
        "plan && e.plan && e.plan.art === 'neu' ? plan.regelstand : null",
      ),
    );
    expect(
      funktion(hochladen, 'hlVersuch'),
      contains('else if (regelstand) meta.regelstand = regelstand;'),
    );
    // Abgebrochen in der Vorschau: nichts geht hoch.
    expect(lauf, contains('if (!gewaehlt) {'));
    // Scheitert die Vorschau, sperrt das nicht das Hochladen: Wer hochlädt,
    // entscheidet, ob es ohne sie weitergeht.
    expect(
      lauf,
      contains("confirm(t('Die Vorschau liess sich nicht erstellen"),
    );
  });

  test('Beleg: was die Regeln taten, auch zum Herunterladen (#528)', () {
    final versuch = funktion(hochladen, 'hlVersuch');
    expect(versuch, contains("r.headers.get('Pv-Regeln')"));
    // Passte es nicht in die Kopfzeile: aus dem Stand.
    expect(versuch, contains('erg.regeln = await hlRegelnAusStand(ort);'));
    expect(funktion(hochladen, 'hlNachfragen'), contains('j.ergebnis.regeln'));
    expect(funktion(hochladen, 'hlZaehle'), contains('hlBelege(e, r.ausgang'));
    final csv = funktion(hochladen, 'hlBelegCsv');
    expect(csv, contains(r'﻿'));
    // Keine Zelle, die ein Tabellenprogramm als Formel ausführt.
    expect(
      csv,
      contains(
        r'if (/^[=+\-@\t\r]/.test(s)) s = `'
        "'"
        r'${s}`;',
      ),
    );
    expect(
      funktion(hochladen, 'hlAnders'),
      contains('kurz(b.plan) !== kurz(b.regeln)'),
    );
  });
}
