import 'dart:io';

import 'package:path/path.dart' as p;

/// Pfade aus dem Manifest einer Sicherung (#751).
///
/// Das Manifest einer unverschlüsselten Sicherung ist lesbares JSON und
/// nennt je Aufnahme ihren Ort (`backupRelativePath`). Wiederherstellung
/// und Prüfung lesen nur, was wirklich im Sicherungsordner liegt: Ein Pfad
/// mit `..`, ein absoluter Pfad oder eine Verknüpfung nach draußen könnte
/// sonst eine fremde Datei mit passender Prüfsumme als gesichert ausgeben.
class Sicherungspfad {
  Sicherungspfad._();

  /// Der Pfad von [relativ] unter [wurzel], ohne das Dateisystem zu fragen;
  /// `null`, wenn er leer oder absolut ist oder aus [wurzel] herausführt.
  /// Rückwärtsschrägstriche gelten als Trenner – Sicherungen von Windows
  /// können sie enthalten.
  static String? lexikalisch(String wurzel, String relativ) {
    final r = relativ.replaceAll(r'\', '/');
    if (r.isEmpty || p.isAbsolute(r) || p.posix.isAbsolute(r)) return null;
    final root = p.normalize(p.absolute(wurzel));
    final pfad = p.normalize(p.join(root, r));
    return p.isWithin(root, pfad) ? pfad : null;
  }

  /// Ob [datei] auch nach dem Auflösen aller Verknüpfungen im Ordner
  /// [echteWurzel] liegt (schon aufgelöst, siehe
  /// [Directory.resolveSymbolicLinks]). Eine fehlende Datei liegt nirgends
  /// draußen.
  static Future<bool> echtInnen(String echteWurzel, File datei) async {
    if (!await datei.exists()) return true;
    return p.isWithin(echteWurzel, await datei.resolveSymbolicLinks());
  }
}
