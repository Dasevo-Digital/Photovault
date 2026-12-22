/// **Die Karte „Dein Jahr“ zum Jahresende (#684).**
///
/// Der Jahresrückblick steckt unter „Entdecken“ bzw. „Rückblick“ und sieht
/// das ganze Jahr gleich aus. Zum Jahreswechsel, wenn man ihn am ehesten
/// sucht, weist deshalb eine Karte oben auf der Startansicht auf ihn hin –
/// vom 20. Dezember bis zum 31. Januar, für das Jahr, das zu Ende geht.
///
/// Wer sie wegklickt, sieht sie für dieses Jahr nicht wieder; im nächsten
/// Jahr kommt sie neu. Gemerkt wird das **je Gerät** und nicht in der
/// Bibliothek: Dort bräuchte es eine neue Spalte (eine Schemastufe) und
/// einen Befehl, den ältere Server nicht kennen – für eine Karte, die fünf
/// Wochen im Jahr steht. Rechner und Telefon legen dafür eine kleine Datei
/// an ([JahresendeMerker]), der Browser schreibt dasselbe JSON in seinen
/// `localStorage` (web/app.js).
library;

import 'dart:convert';
import 'dart:io';

/// Ab diesem Tag im Dezember steht die Karte da …
const jahresendeAbTag = 20;

/// … und bis zum Ende dieses Monats im neuen Jahr (Januar).
const jahresendeBisMonat = 1;

/// Für welches Jahr die Karte an [heute] erscheint – vom 20.12. bis zum
/// 31.01. (beide eingeschlossen) das Jahr, das zu Ende geht, sonst `null`.
int? jahresendeJahr(DateTime heute) {
  if (heute.month == 12 && heute.day >= jahresendeAbTag) return heute.year;
  if (heute.month <= jahresendeBisMonat) return heute.year - 1;
  return null;
}

/// Wie [jahresendeJahr], aber `null`, wenn das Jahr in [weggeklickt] steht.
int? jahresendeKarteFuer(DateTime heute, Set<int> weggeklickt) {
  final jahr = jahresendeJahr(heute);
  return jahr == null || weggeklickt.contains(jahr) ? null : jahr;
}

/// Wie viele weggeklickte Jahre gemerkt bleiben – ältere spielen keine
/// Rolle mehr, die Karte fragt nur nach dem Jahr, das gerade endet.
const _gemerkteJahre = 5;

/// Die weggeklickten Jahre aus dem gemerkten Text: `{"weggeklickt":[2026]}`.
/// Was sich nicht lesen lässt, gilt als nichts weggeklickt – dann kommt die
/// Karte eben noch einmal.
Set<int> jahresendeAusJson(String? text) {
  if (text == null || text.trim().isEmpty) return {};
  try {
    final w = jsonDecode(text);
    final liste = w is Map ? w['weggeklickt'] : null;
    if (liste is! List) return {};
    return {
      for (final j in liste)
        if (j is int) j,
    };
  } on FormatException {
    return {};
  }
}

/// Der Text zum Merken, siehe [jahresendeAusJson]. Nur die jüngsten Jahre.
String jahresendeAlsJson(Set<int> weggeklickt) {
  final jahre = weggeklickt.toList()..sort();
  return jsonEncode({
    'weggeklickt': jahre
        .skip(jahre.length > _gemerkteJahre ? jahre.length - _gemerkteJahre : 0)
        .toList(),
  });
}

/// Merkt die weggeklickten Jahre in [datei] – am Rechner im Datenordner
/// (`LibraryLocation.datenordner()`), auf dem Telefon im Ordner von
/// `getApplicationSupportDirectory()`, jeweils unter [dateiname].
class JahresendeMerker {
  JahresendeMerker(this.datei);

  /// Der übliche Name der Datei.
  static const dateiname = 'jahresende.json';

  final File datei;

  /// Die weggeklickten Jahre; ohne Datei keines.
  Future<Set<int>> weggeklickt() async {
    try {
      if (!await datei.exists()) return {};
      return jahresendeAusJson(await datei.readAsString());
    } on FileSystemException {
      return {};
    }
  }

  /// Merkt [jahr] als weggeklickt. Erst in eine Nebendatei, dann
  /// umbenannt: Ein Absturz mitten im Schreiben lässt die alte stehen.
  Future<void> wegklicken(int jahr) async {
    final jahre = {...await weggeklickt(), jahr};
    await datei.parent.create(recursive: true);
    final neben = File('${datei.path}.neu');
    await neben.writeAsString(jahresendeAlsJson(jahre), flush: true);
    await neben.rename(datei.path);
  }
}
