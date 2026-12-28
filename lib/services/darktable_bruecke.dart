import 'dart:io';

import 'package:path/path.dart' as p;

import 'bearbeitungsbruecke.dart';
import 'fremdprogramme.dart';

/// Der Weg zu darktable und zurück (#347) – eine [Bearbeitungsbruecke]
/// mit den Eigenheiten von darktable.
///
/// **Die Beilage.** darktable bekommt neben der Kopie die Beilage unter
/// dem Namen, den es sucht (`IMG_1234.CR3.xmp`). Darin stehen Sterne und
/// Farbmarke aus der Bibliothek; was darktable dort ändert, kommt beim
/// Übernehmen zurück, und seine Bearbeitung kann der Server rendern
/// (#351).
///
/// **Nur JPEG.** darktable exportiert nach `darktable_exported/`, und sein
/// Hinweis sagt „als JPEG“. Daran ändert #499 nichts: Wer schon einen
/// Arbeitsordner mit einem TIFF-Zwischenstand liegen hat, soll ihn nicht
/// plötzlich als Ergebnis übernommen bekommen.
///
/// **Nach dem Übernehmen geht der ganze Ordner**, anders als bei den
/// übrigen Programmen (siehe [Bearbeitungsbruecke.nachUebernahme]). Darin
/// liegt nur, was Photo Vault angelegt hat – Kopie, Beilage, Marke – und
/// was darktable exportiert hat. Ein Export ist eine Ansicht der
/// Bearbeitung, kein eigenes Werk; die Bearbeitung selbst steht in der
/// Beilage, deren Sterne und Farbmarke gerade übernommen wurden, und
/// darktable hält sie zudem in seiner eigenen Datenbank. Eine Datei mit
/// Ebenen, die verloren ginge, gibt es bei darktable nicht. Bliebe der
/// Ordner stehen, stünde nach jedem Übernehmen ein Eintrag im Menü, der
/// nur noch auf alte Exporte zeigt.
class DarktableBruecke extends Bearbeitungsbruecke {
  DarktableBruecke(
    super.ablage, {
    Future<bool> Function(String)? starte,
    super.fruehereAblage,
    super.ruhe,
  }) : super(
         starte: starte ?? starteDarktable,
         mitBeilage: true,
         endungen: const {'.jpg', '.jpeg'},
         kopieZaehlt: false,
       );

  @override
  Future<bool> nachUebernahme(
    String id,
    File genommen, {
    required String name,
    String? frueher,
  }) async {
    await schliesse(id);
    return false;
  }

  /// Unter „Bilder“, dort kommt darktable auch aus dem Flatpak hin. Auf dem
  /// Mac direkt im Container: HOME zeigt in der Sandbox dorthin, und
  /// `Pictures` wäre ein Verweis auf einen Ordner, den die App nicht
  /// beschreiben darf. Der Ort selbst steht seit #499 in
  /// [arbeitsordnerBasis], damit die anderen Programme daneben liegen.
  factory DarktableBruecke.standard() => DarktableBruecke(
    Directory(p.join(arbeitsordnerBasis(), Bekannt.darktable.ordner)),
  );
}

/// Wo die Ordner der Arbeitskopien liegen (siehe [DarktableBruecke.standard]):
/// im Bilderordner des Systems (#741).
///
/// * **macOS:** direkt in HOME, in der Sandbox also im Container.
/// * **Linux:** im Ordner aus `XDG_PICTURES_DIR` (`user-dirs.dirs`), auf
///   einem deutschen System `~/Bilder`. Bis 3.89 stand hier fest
///   `~/Pictures`: Die App legte einen zweiten, englischen Bilderordner an,
///   und ein Programm aus dem Flatpak, das nur `xdg-pictures` sehen darf,
///   kam an die Arbeitskopie nicht heran.
/// * **Windows:** im Ordner „Bilder“ aus der Registrierung, sonst unter
///   `%USERPROFILE%\Pictures`. USERPROFILE geht vor HOME: Ein systemweit
///   gesetztes HOME (etwa von MSYS) zeigt nicht auf das
///   Benutzerverzeichnis. **Ein Bilderordner unter OneDrive zählt nicht**
///   (siehe [unterOneDrive]): Die Arbeitskopie ist Klartext des Fotos,
///   auch eines, das später gesperrt wird. OneDrive lüde sie in die Cloud,
///   und beim Sperren ginge sie nur hier weg, nicht dort.
///
/// Ein Ordner aus `user-dirs.dirs` oder der Registrierung zählt nur, wenn
/// es ihn gibt; sonst gilt `Pictures` im Benutzerverzeichnis wie bisher.
///
/// [umgebung], [system], [lies], [registrierung] und [gibtEs] ersetzen in
/// Tests Umgebung, Betriebssystem, Dateien, `reg query` und das Nachsehen,
/// ob ein Ordner da ist.
String arbeitsordnerBasis({
  Map<String, String>? umgebung,
  String? system,
  String? Function(String pfad)? lies,
  String? Function(List<String> argumente)? registrierung,
  bool Function(String pfad)? gibtEs,
}) {
  final env = umgebung ?? Platform.environment;
  final os = system ?? Platform.operatingSystem;
  final da = gibtEs ?? (pfad) => Directory(pfad).existsSync();
  final temp = Directory.systemTemp.path;
  switch (os) {
    case 'macos':
      return env['HOME'] ?? env['USERPROFILE'] ?? temp;
    case 'windows':
      final heim = env['USERPROFILE'] ?? env['HOME'] ?? temp;
      final umgeleitet = _bilderordnerWindows(
        env,
        registrierung ?? (argumente) => _fragRegistrierung(env, argumente),
      );
      if (umgeleitet != null &&
          !unterOneDrive(umgeleitet, env) &&
          da(umgeleitet)) {
        return umgeleitet;
      }
      return p.windows.join(heim, 'Pictures');
    default:
      final heim = env['HOME'] ?? temp;
      final xdg = bilderordnerXdg(env, heim, lies ?? _liesDatei);
      if (xdg != null && da(xdg)) return xdg;
      return p.posix.join(heim, 'Pictures');
  }
}

/// Wo die Ordner der Arbeitskopien bis 3.89 lagen, wenn das nicht mehr
/// [basis] ist (#741): ausserhalb von macOS fest `Pictures` unter HOME,
/// ohne HOME unter USERPROFILE – berechnet wie damals. `null` unter macOS
/// (dort hat sich nichts geändert) und wenn es derselbe Ordner ist.
///
/// Dort können noch Arbeitskopien liegen, unverschlüsselt, auch von
/// Fotos, die später gesperrt werden. Sie werden nicht umgezogen, sondern
/// am alten Ort weiter gefunden und aufgeräumt (siehe
/// [Bearbeitungsbruecke.fruehereAblage]): darktable merkt sich den Ort
/// jeder Kopie in seiner Datenbank, und ein Programm, das eine Kopie
/// gerade offen hat, speicherte an den alten Ort zurück.
String? fruehereArbeitsordnerBasis(
  String basis, {
  Map<String, String>? umgebung,
  String? system,
}) {
  final env = umgebung ?? Platform.environment;
  final os = system ?? Platform.operatingSystem;
  if (os == 'macos') return null;
  final kontext = os == 'windows' ? p.windows : p.posix;
  final frueher = kontext.join(
    env['HOME'] ?? env['USERPROFILE'] ?? Directory.systemTemp.path,
    'Pictures',
  );
  return kontext.equals(frueher, basis) ? null : frueher;
}

/// `XDG_PICTURES_DIR` unter Linux: aus der Umgebung, sonst aus
/// `user-dirs.dirs` unter `XDG_CONFIG_HOME` bzw. `~/.config`. In der
/// Datei stehen Zeilen wie `XDG_PICTURES_DIR="$HOME/Bilder"`; ersetzt wird
/// nur `$HOME`, wie es die Datei vorsieht. `null`, wenn nichts Brauchbares
/// dasteht.
///
/// Der Heimordner selbst (`"$HOME/"`) heisst bei xdg-user-dirs, dass der
/// Ordner abgeschaltet ist; er gilt deshalb nicht. Sonst lägen die
/// Arbeitsordner lose im Heimordner.
String? bilderordnerXdg(
  Map<String, String> umgebung,
  String heim,
  String? Function(String pfad) lies,
) {
  String? absolut(String? wert) {
    if (wert == null) return null;
    final pfad = wert.replaceFirst(
      RegExp(r'^\$(?:HOME|\{HOME\})(?=/|$)'),
      heim,
    );
    if (!p.posix.isAbsolute(pfad)) return null;
    final sauber = p.posix.normalize(pfad);
    return p.posix.equals(sauber, p.posix.normalize(heim)) ? null : sauber;
  }

  final ausUmgebung = absolut(umgebung['XDG_PICTURES_DIR']);
  if (ausUmgebung != null) return ausUmgebung;
  final konfig = umgebung['XDG_CONFIG_HOME'];
  for (final ordner in {
    if (konfig != null && p.posix.isAbsolute(konfig)) konfig,
    p.posix.join(heim, '.config'),
  }) {
    final inhalt = lies(p.posix.join(ordner, 'user-dirs.dirs'));
    if (inhalt == null) continue;
    String? gefunden;
    for (final zeile in inhalt.split('\n')) {
      final m = RegExp(
        r'^\s*XDG_PICTURES_DIR\s*=\s*"((?:[^"\\]|\\.)*)"\s*$',
      ).firstMatch(zeile);
      if (m == null) continue;
      // Wie in der Shell gilt die letzte Zeile.
      gefunden =
          absolut(
            m.group(1)!.replaceAllMapped(RegExp(r'\\(.)'), (x) => x[1]!),
          ) ??
          gefunden;
    }
    if (gefunden != null) return gefunden;
  }
  return null;
}

/// Der Ordner „Bilder“ unter Windows aus `User Shell Folders` – dort
/// steht er auch, wenn OneDrive ihn verlegt hat. `null`, wenn die Abfrage
/// nichts Brauchbares liefert.
String? _bilderordnerWindows(
  Map<String, String> umgebung,
  String? Function(List<String> argumente) registrierung,
) {
  final ausgabe = registrierung(const [
    'query',
    r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders',
    '/v',
    'My Pictures',
  ]);
  if (ausgabe == null) return null;
  final pfad = appPfadAus(ausgabe, umgebung);
  return pfad != null && p.windows.isAbsolute(pfad) ? pfad : null;
}

/// Ob [pfad] unter Windows in einem Ordner von OneDrive liegt (#741): in
/// einem der Ordner aus `OneDrive`, `OneDriveConsumer` oder
/// `OneDriveCommercial`, oder in einem Ordner, dessen Name mit „OneDrive“
/// beginnt (`OneDrive - Firma` für ein Geschäftskonto). Lieber einmal zu
/// vorsichtig: Dann liegt die Arbeitskopie eben unter
/// `%USERPROFILE%\Pictures`.
bool unterOneDrive(String pfad, Map<String, String> umgebung) {
  const namen = {'onedrive', 'onedriveconsumer', 'onedrivecommercial'};
  for (final MapEntry(:key, :value) in umgebung.entries) {
    if (!namen.contains(key.toLowerCase()) || !p.windows.isAbsolute(value)) {
      continue;
    }
    if (p.windows.equals(value, pfad) || p.windows.isWithin(value, pfad)) {
      return true;
    }
  }
  return p.windows
      .split(pfad)
      .any((teil) => teil.toLowerCase().startsWith('onedrive'));
}

/// `reg.exe query …` aus dem Systemordner (siehe [regPfad]). Einmal je
/// Start der App: `Bearbeitungsprogramme.standard` fragt nur einmal.
String? _fragRegistrierung(
  Map<String, String> umgebung,
  List<String> argumente,
) {
  try {
    final r = Process.runSync(regPfad(umgebung), argumente);
    return r.exitCode == 0 ? '${r.stdout}' : null;
  } on Object {
    return null;
  }
}

String? _liesDatei(String pfad) {
  try {
    return File(pfad).readAsStringSync();
  } on Exception {
    // Fehlt sie oder ist sie kein Text, gilt der Ordner wie bisher.
    return null;
  }
}

/// Startet darktable mit [datei]; `false`, wenn das nicht geht. Aus dem
/// Flatpak kommt man an Programme des Systems nicht heran.
///
/// Ohne gefundenen Pfad – genau der Weg von vor #499: unter macOS
/// `open -a darktable`, unter Windows der übliche Programmordner, unter
/// Linux `darktable` aus dem PATH (siehe [Programmstarter]).
Future<bool> starteDarktable(String datei) =>
    Programmstarter().starte(Fremdprogramm.bekannt(Bekannt.darktable), datei);
