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

  test('danach: erneut versuchen, ansehen, in ein Album legen', () {
    for (final id in [
      'hochladen-nochmal',
      'hochladen-ansehen',
      'hochladen-album',
      'hochladen-kammer',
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
    final beginn = index.indexOf('<div id="hochladen-stand"');
    final ende = index.indexOf('<div id="kammer-gross"', beginn);
    final html = {
      for (final m in RegExp(
        r'>([^<>]+)<',
      ).allMatches(index.substring(beginn, ende)))
        if (m[1]!.trim().isNotEmpty && m[1]!.trim() != '×') m[1]!.trim(),
    };
    expect(html, containsAll(['Erneut versuchen', 'Jetzt ansehen']));
    for (final text in {...texteImSkript, ...html}) {
      expect(texte, contains("  '$text': '"), reason: text);
    }
  });
}
