import 'dart:io';

import 'package:path/path.dart' as p;

/// Zwischendateien des Servers unter `PV_DATEN/tmp` statt im Temp-Ordner
/// des Systems (#534).
///
/// Abzüge für neue Geräte, Collagen, Umwandlungen, Entwicklungen mit
/// darktable und die Schnappschüsse der Sicherung entstehen in
/// `Directory.systemTemp`. Unter systemd ist das ein eigenes `/tmp` der
/// Einheit, in Containern oft ein kleines tmpfs im Arbeitsspeicher: Ein
/// Abzug einer grossen Bibliothek füllte es, oder er landete auf einer
/// anderen Platte als die Daten, die der Speicherwächter misst. Und was ein
/// Absturz liegen liess, blieb dort.
///
/// Umgeleitet wird über [IOOverrides.global], damit auch der Kern (die
/// Sicherung, die Bildwerkzeuge) hierher schreibt, ohne dass jede Stelle
/// einen Ordner bekommt. Das gilt im Hauptisolat des Servers; Hilfsisolate
/// und Kindprozesse behalten ihr eigenes Temp.
final class Zwischenordner extends IOOverrides {
  Zwischenordner._(this.ordner, this.system);

  /// `PV_DATEN/tmp`.
  final Directory ordner;

  /// Der Temp-Ordner des Systems, wie er vor der Umleitung war.
  final Directory system;

  @override
  Directory getSystemTempDirectory() => ordner;

  static Directory ordnerIn(Directory daten) =>
      Directory(p.join(daten.path, 'tmp'));

  /// Legt `tmp` in [daten] an, räumt weg, was ein früherer Lauf dort
  /// liegen liess, und leitet `Directory.systemTemp` dorthin um. Gibt
  /// zurück, wie viele Reste es waren.
  ///
  /// Nur beim Start: Danach gehört alles darin einem laufenden Vorgang.
  static Future<int> richteEin(Directory daten) async {
    final ordner = ordnerIn(daten);
    await ordner.create(recursive: true);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['700', ordner.path]);
    }
    var reste = 0;
    await for (final e in ordner.list(followLinks: false)) {
      try {
        await e.delete(recursive: true);
        reste++;
      } on FileSystemException {
        // Was sich nicht löschen lässt, bleibt bis zum nächsten Start.
      }
    }
    IOOverrides.global = Zwischenordner._(
      Directory(ordner.absolute.path),
      Directory.systemTemp,
    );
    return reste;
  }

  /// Der Temp-Ordner des Systems an der Umleitung vorbei – für die Prüfung
  /// der Dateien von Gästen, deren abgeschotteter Prozess den Datenordner
  /// nicht sehen darf (er wird ihm leer überdeckt).
  static Directory get systemTemp => switch (IOOverrides.current) {
    final Zwischenordner z => z.system,
    _ => Directory.systemTemp,
  };
}
