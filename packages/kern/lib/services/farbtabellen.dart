import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'cube_lut.dart';
import 'storage_paths.dart';

/// Wie lang der Zusatz aus der Prüfsumme im Dateinamen ist (#739).
const _zusatzlaenge = 16;

final _zusatz = RegExp('-[0-9a-f]{$_zusatzlaenge}\$');

/// Der Pfad einer Farbtabelle, wie er in der Datenbank stehen soll: mit
/// `/`, auf jedem System (#739).
///
/// Bis 3.89 baute ein Windows-Rechner ihn mit dem Trenner seines Systems,
/// in der Datenbank stand `luts\Film.cube`. Server, Handy, Browser und
/// jeder Mac oder Linux-Rechner suchten dann eine Datei mit einem
/// Rückstrich im Namen und fanden nichts. Solche Werte werden beim Lesen
/// umgestellt und mit dem nächsten Speichern richtig geschrieben – ohne
/// Umbau der Datenbank.
String? farbtabellenpfad(String? pfad) => pfad?.replaceAll(r'\', '/');

/// Wie die Farbtabelle unter [pfad] in der Oberfläche heisst: ihr
/// Dateiname ohne Endung und ohne den Zusatz aus der Prüfsumme.
String farbtabellenname(String pfad) => p.posix
    .basenameWithoutExtension(farbtabellenpfad(pfad)!)
    .replaceFirst(_zusatz, '');

/// Der Name, unter dem eine Farbtabelle mit dem Inhalt [bytes] in der
/// Bibliothek liegt: der Name der gewählten Datei [dateiname], ergänzt um
/// den Anfang der Prüfsumme ihres Inhalts (#739).
///
/// Bis 3.89 blieb der Name, wie er war. Zwei verschiedene Tabellen namens
/// `Film.cube` überschrieben einander dann, am Mac sogar `film.cube` und
/// `Film.cube` – und jedes Foto mit der ersten sah danach aus wie mit der
/// zweiten. Mit dem Inhalt im Namen bekommt eine andere Tabelle einen
/// anderen Namen, und eine schon abgelegte Datei ändert sich nie mehr;
/// verbundene Geräte, die sie vorhalten, behalten also die richtige.
///
/// Zeichen, die unter Windows nicht in einem Dateinamen stehen dürfen,
/// werden ersetzt: Der Name gilt für alle Geräte der Bibliothek.
String farbtabellenDateiname(String dateiname, List<int> bytes) {
  var stamm = p
      .basenameWithoutExtension(dateiname)
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .replaceFirst(RegExp(r'^[.\s]+'), '')
      .trimRight();
  if (stamm.length > 80) stamm = stamm.substring(0, 80).trimRight();
  if (stamm.isEmpty) stamm = 'lut';
  final summe = sha256.convert(bytes).toString().substring(0, _zusatzlaenge);
  return '$stamm-$summe.cube';
}

/// Übernimmt die gewählte `.cube`-Datei [quelle] in die Bibliothek und gibt
/// ihren Pfad dort und die gelesene Tabelle zurück.
///
/// In einer mit einem Server verbundenen Bibliothek geht die Datei gleich
/// mit zu ihm ([StoragePaths.abgelegt], #739). Bis 3.89 blieb sie auf dem
/// Rechner, der sie gewählt hatte: Browser und Handy rechneten ohne den
/// Look, ein zweiter Rechner meldete die Tabelle als fehlend. Nimmt der
/// Server sie nicht, wirft das [FarbtabelleNichtAbgelegt] – dann darf
/// nichts auf sie zeigen.
///
/// Wirft [CubeAusnahme], wenn die Datei keine brauchbare Tabelle ist; dann
/// wird nichts kopiert.
Future<({String pfad, CubeLut tabelle})> farbtabelleUebernehmen(
  StoragePaths paths,
  File quelle,
) async {
  final bytes = await quelle.readAsBytes();
  final tabelle = parseCubeLut(utf8.decode(bytes));
  final pfad = await _legeEindeutig(paths, quelle.path, bytes);
  try {
    await paths.abgelegt(pfad);
  } catch (e) {
    throw FarbtabelleNichtAbgelegt(e);
  }
  return (pfad: pfad, tabelle: tabelle);
}

/// Ob die Farbtabelle unter [pfad] noch einen Namen von vor 3.90 trägt,
/// ohne den Zusatz aus der Prüfsumme (siehe [farbtabellenDateiname]).
bool farbtabelleMitAltemNamen(String pfad) => !_zusatz.hasMatch(
  p.posix.basenameWithoutExtension(farbtabellenpfad(pfad)!),
);

/// Legt die Farbtabelle unter [pfad], die schon in der Bibliothek liegt,
/// zum Server und gibt den Pfad zurück, auf den die Einstellungen zeigen
/// sollen (#739).
///
/// Eine Tabelle mit einem Namen von vor 3.90 (`luts/Film.cube`) geht
/// vorher unter ihren eindeutigen Namen ([farbtabellenDateiname]); die
/// alte Datei bleibt für alles, was noch auf sie zeigt. Unter dem alten
/// Namen abgelegt, gewänne am Server sonst, wer zuletzt speichert: Zwei
/// Rechner mit 3.89 konnten verschiedene Tabellen gleichen Namens haben,
/// und jedes Foto mit der einen sähe danach aus wie mit der anderen.
///
/// Wirft, wenn die Datei fehlt oder der Server sie nicht nimmt.
Future<String> farbtabelleAblegen(StoragePaths paths, String pfad) async {
  var ziel = farbtabellenpfad(pfad)!;
  if (farbtabelleMitAltemNamen(ziel)) {
    final bytes = await (await paths.bereit(ziel)).readAsBytes();
    ziel = await _legeEindeutig(paths, p.posix.basename(ziel), bytes);
  }
  await paths.abgelegt(ziel);
  return ziel;
}

/// Schreibt [bytes] unter den eindeutigen Namen zu [dateiname] in die
/// Bibliothek und gibt den Pfad zurück.
Future<String> _legeEindeutig(
  StoragePaths paths,
  String dateiname,
  List<int> bytes,
) async {
  final pfad = paths.lutRelativePath(farbtabellenDateiname(dateiname, bytes));
  final ziel = paths.absolute(pfad);
  // Liegt sie schon da, dann mit diesem Inhalt: Er steckt im Namen.
  if (!await ziel.exists()) {
    await ziel.parent.create(recursive: true);
    // Neben das Ziel und dann getauscht: Ein abgebrochenes Schreiben
    // hinterlässt keine halbe Tabelle unter dem endgültigen Namen.
    final teil = File('${ziel.path}.teil');
    await teil.writeAsBytes(bytes, flush: true);
    await teil.rename(ziel.path);
  }
  return pfad;
}

/// Der Server hat eine gewählte Farbtabelle nicht genommen; sie liegt nur
/// auf diesem Gerät, und nichts zeigt auf sie.
class FarbtabelleNichtAbgelegt implements Exception {
  const FarbtabelleNichtAbgelegt(this.ursache);

  final Object ursache;

  @override
  String toString() => 'pv_farbtabelle_nicht_abgelegt: $ursache';
}

/// Die Farbtabelle eines Fotos fehlt auf diesem Gerät (#739). Wer daraus
/// ein Bild für alle Geräte rechnet, lässt das Foto dann aus: Ohne sie
/// gerechnet, wiche das Bild von seinen Einstellungen ab.
class FarbtabelleFehlt implements Exception {
  const FarbtabelleFehlt(this.pfad);

  final String pfad;

  @override
  String toString() => 'pv_farbtabelle_fehlt: $pfad';
}
