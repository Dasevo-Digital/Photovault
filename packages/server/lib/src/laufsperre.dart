import 'dart:io';

import 'package:path/path.dart' as p;

/// Zeigt anderen Prozessen, dass ein Server mit diesem Datenordner läuft:
/// eine Dateisperre auf `server.lauf`, solange der Prozess lebt. Das
/// Betriebssystem gibt sie mit dem Ende des Prozesses frei, auch nach einem
/// Absturz.
///
/// Gebraucht wird das, bevor die Kommandozeile `server.sqlite` austauscht
/// (#533): Ein laufender Server schriebe weiter in die alte Datei. Die
/// Frage nach dem Port reicht dafür nicht – unter Docker läuft die
/// Kommandozeile oft in einem zweiten Container mit eigenem Netz, aber
/// demselben Datenordner.
class Laufsperre {
  Laufsperre._(this._datei);

  final RandomAccessFile _datei;

  static File _pfad(Directory daten) => File(p.join(daten.path, 'server.lauf'));

  /// Nimmt die Sperre für den laufenden Server. `null`, wenn das nicht geht
  /// (ein Dateisystem ohne Sperren); der Server läuft trotzdem.
  static Future<Laufsperre?> nimm(Directory daten) async {
    RandomAccessFile? datei;
    try {
      await daten.create(recursive: true);
      datei = await _pfad(daten).open(mode: FileMode.append);
      await datei.lock(FileLock.exclusive);
      return Laufsperre._(datei);
    } on FileSystemException {
      await datei?.close();
      return null;
    }
  }

  /// Ob gerade ein anderer Prozess die Sperre hält.
  static Future<bool> gehalten(Directory daten) async {
    final f = _pfad(daten);
    if (!await f.exists()) return false;
    RandomAccessFile? datei;
    try {
      datei = await f.open(mode: FileMode.append);
      await datei.lock(FileLock.exclusive);
      await datei.unlock();
      return false;
    } on FileSystemException {
      return true;
    } finally {
      await datei?.close();
    }
  }

  Future<void> gibFrei() async {
    try {
      await _datei.unlock();
    } finally {
      await _datei.close();
    }
  }
}
