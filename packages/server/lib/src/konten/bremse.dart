import 'dart:io';

/// Bremst das Raten von Passwörtern und Codes – je Absender und je Name.
///
/// **Je Absender:** Mehr als [jeAdresse] Fehlschläge in [fenster] aus einem
/// Netz ([netzVon]), und es wird abgewiesen, bevor überhaupt gerechnet
/// wird. Das schützt auch die Rechenzeit: Jede Passwortprüfung kostet
/// 19 MiB und einige zehn Millisekunden.
///
/// **Je Name und Netz (#530):** Nach [sperreAb] Fehlschlägen in Folge aus
/// einem Netz ist ein Name dort eine Minute gesperrt, danach doppelt so
/// lange bis zu einer Stunde (siehe [sperrdauer]). Aus anderen Netzen geht
/// es weiter, der Inhaber kommt also von dort aus hinein. Bis 3.80 galt
/// schon diese Sperre dem Konto in jedem Netz.
///
/// **Je Name über alle Netze:** erst nach [sperreUeberallAb] Fehlschlägen
/// in Folge ([sperrdauerUeberall]), als Rückhalt für Fehlversuche aus
/// vielen Netzen. Den Zähler eines Kontos hält die
/// Serverdatenbank; Namen, die es nicht gibt, zählt diese Klasse genauso –
/// sonst verriete die Sperre, welche Namen es gibt.
class Bremse {
  Bremse({
    DateTime Function()? uhr,
    this.jeAdresse = 10,
    this.fenster = const Duration(minutes: 15),
  }) : _uhr = uhr ?? DateTime.now;

  final DateTime Function() _uhr;
  final int jeAdresse;
  final Duration fenster;

  final _fehlschlaege = <String, List<DateTime>>{};
  final _unbekannte = <String, _Zaehler>{};
  final _jeNetz = <String, _Zaehler>{};

  /// Ab wie vielen Fehlschlägen in Folge aus einem Netz ein Name dort
  /// gesperrt wird.
  static const sperreAb = 5;

  /// Ab wie vielen Fehlschlägen in Folge, gleich aus welchem Netz, ein Name
  /// überall gesperrt wird.
  static const sperreUeberallAb = 50;

  /// Wie lange nach [fehlversuche] Fehlschlägen in Folge gesperrt wird.
  static Duration? sperrdauer(int fehlversuche) {
    if (fehlversuche < sperreAb) return null;
    final stufe = fehlversuche - sperreAb;
    return Duration(minutes: stufe >= 6 ? 60 : 1 << stufe);
  }

  /// Wie [sperrdauer], für den Zähler über alle Netze: dieselben Stufen,
  /// beginnend bei [sperreUeberallAb].
  static Duration? sperrdauerUeberall(int fehlversuche) =>
      fehlversuche < sperreUeberallAb
      ? null
      : sperrdauer(fehlversuche - sperreUeberallAb + sperreAb);

  /// Höchstens so viele Netze und Namen merkt sich die Bremse. Mehr kommen
  /// nur bei einem Angriff mit sehr vielen Adressen oder Namen zusammen;
  /// dann gehen die, die am längsten nicht mehr da waren – nie alle auf
  /// einmal und nie der gerade gezählte.
  static const hoechstensEintraege = 10000;

  /// Wofür gezählt wird: eine IPv4-Adresse für sich, eine IPv6-Adresse mit
  /// ihrem /64-Netz. Ein Anschluss bekommt meist ein ganzes /64 und darin
  /// beliebig viele Adressen; gezählt wird deshalb der Anschluss, nicht die
  /// einzelne Adresse. Was keine Adresse ist, zählt für sich.
  static String netzVon(String adresse) {
    final a = InternetAddress.tryParse(adresse);
    if (a == null) return adresse;
    if (a.type == InternetAddressType.IPv4) return a.address;
    final roh = a.rawAddress;
    // Eine IPv4-Adresse, die als IPv6 ankommt (::ffff:a.b.c.d).
    var abgebildet = roh[10] == 0xff && roh[11] == 0xff;
    for (var i = 0; i < 10 && abgebildet; i++) {
      abgebildet = roh[i] == 0;
    }
    if (abgebildet) return roh.sublist(12).join('.');
    return '${[for (var i = 0; i < 8; i += 2) ((roh[i] << 8) | roh[i + 1]).toRadixString(16)].join(':')}::/64';
  }

  /// Wie lange das Netz von [adresse] noch warten muss; `null`, wenn es
  /// darf.
  Duration? wartezeit(String adresse) {
    final netz = netzVon(adresse);
    final liste = _fehlschlaege[netz];
    if (liste == null) return null;
    final grenze = _uhr().subtract(fenster);
    liste.removeWhere((t) => t.isBefore(grenze));
    if (liste.isEmpty) {
      _fehlschlaege.remove(netz);
      return null;
    }
    if (liste.length < jeAdresse) return null;
    return liste.first.add(fenster).difference(_uhr());
  }

  /// Zählt einen Fehlschlag aus dem Netz von [adresse].
  ///
  /// Ein Netz steht nur mit mindestens einem Fehlschlag in der Liste, und
  /// frisch gezählte rücken ans Ende. Vorher legte schon jede Frage einen
  /// leeren Eintrag an; ab 10 000 Adressen räumte die Bremse nur die
  /// leeren weg – darunter den gerade angelegten der fragenden Adresse.
  /// Gezählt wurde dann in eine Liste, die niemand mehr ansah, und die
  /// Bremse war für jede Adresse still abgeschaltet.
  void fehlschlag(String adresse) {
    final netz = netzVon(adresse);
    final grenze = _uhr().subtract(fenster);
    final liste = (_fehlschlaege.remove(netz) ?? <DateTime>[])
      ..removeWhere((t) => t.isBefore(grenze))
      ..add(_uhr());
    if (_fehlschlaege.length >= hoechstensEintraege) {
      // Erst alles, was ganz abgelaufen ist, …
      _fehlschlaege.removeWhere((_, l) => l.last.isBefore(grenze));
      // … dann, falls noch nötig, die am längsten nicht gesehenen.
      _kuerze(_fehlschlaege);
    }
    _fehlschlaege[netz] = liste;
  }

  /// Bis auf neun Zehntel von [hoechstensEintraege], die ältesten zuerst
  /// (eine Map behält die Reihenfolge des Einfügens). Mit Abstand, damit
  /// nicht jeder weitere Eintrag die ganze Map durchgeht.
  static void _kuerze(Map<String, Object> eintraege) {
    const ziel = hoechstensEintraege * 9 ~/ 10;
    final zuViel = eintraege.length - ziel;
    if (zuViel <= 0) return;
    for (final k in eintraege.keys.take(zuViel).toList()) {
      eintraege.remove(k);
    }
  }

  /// Zählt einen Fehlschlag in [zaehler] unter [schluessel], mit
  /// [dauer] als Sperre ab einer Zahl. Ist die Liste voll, gehen zuerst
  /// die Einträge ohne laufende Sperre, dann die am längsten nicht mehr
  /// versuchten. Vorher wurde sie ganz geleert, und mit ihr jede laufende
  /// Sperre.
  _Zaehler _zaehle(
    Map<String, _Zaehler> zaehler,
    String schluessel,
    Duration? Function(int) dauer,
  ) {
    final n = (zaehler.remove(schluessel)?.fehlversuche ?? 0) + 1;
    if (zaehler.length >= hoechstensEintraege) {
      final jetzt = _uhr();
      zaehler.removeWhere((_, e) => !(e.bis?.isAfter(jetzt) ?? false));
      _kuerze(zaehler);
    }
    final d = dauer(n);
    return zaehler[schluessel] = (
      fehlversuche: n,
      bis: d == null ? null : _uhr().add(d),
    );
  }

  DateTime? _bis(_Zaehler? z) {
    final bis = z?.bis;
    return bis != null && bis.isAfter(_uhr()) ? bis : null;
  }

  static String _schluessel(String name, String adresse) =>
      '$name\n${netzVon(adresse)}';

  /// Bis wann [name] im Netz von [adresse] gesperrt ist.
  DateTime? gesperrtBis(String name, String adresse) =>
      _bis(_jeNetz[_schluessel(name, adresse)]);

  /// Zählt einen Fehlschlag für [name] aus dem Netz von [adresse]. Gibt
  /// die Sperre zurück, die damit beginnt, sonst `null`.
  Duration? zaehle(String name, String adresse) {
    final z = _zaehle(_jeNetz, _schluessel(name, adresse), sperrdauer);
    return z.bis?.difference(_uhr());
  }

  /// Ein Erfolg aus diesem Netz: Die Fehlschläge in Folge beginnen dort
  /// von vorn.
  void erfolg(String name, String adresse) =>
      _jeNetz.remove(_schluessel(name, adresse));

  /// Hebt jede Sperre von [name] in jedem Netz auf.
  void entsperre(String name) =>
      _jeNetz.removeWhere((k, _) => k.startsWith('$name\n'));

  /// Ob [name] in irgendeinem Netz gesperrt ist.
  bool irgendwoGesperrt(String name) => _jeNetz.entries.any(
    (e) => e.key.startsWith('$name\n') && _bis(e.value) != null,
  );

  /// Bis wann ein unbekannter Name überall „gesperrt“ ist.
  DateTime? unbekanntGesperrtBis(String name) =>
      _bis(_unbekannte[name.toLowerCase()]);

  /// Ein Fehlschlag für einen unbekannten Namen, gezählt über alle Netze
  /// wie der Zähler eines Kontos in der Serverdatenbank.
  void unbekanntFehlschlag(String name) =>
      _zaehle(_unbekannte, name.toLowerCase(), sperrdauerUeberall);
}

typedef _Zaehler = ({int fehlversuche, DateTime? bis});
