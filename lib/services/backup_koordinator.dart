import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:path/path.dart' as p;
import 'backup_service.dart';
import 'sicherungsziel.dart';
import 'vault_crypto.dart';

/// Schlüssel, Fälligkeit und Meldungen einer Sicherungssitzung gehören
/// zum selben Datenbankstand. Die Oberfläche bleibt beim Aufrufer.
class BackupKoordinator {
  BackupKoordinator({
    required this.db,
    required this.backupService,
    required this.istVerbunden,
    required this.meldeWarnung,
    required this.meldeProbe,
    this.meldeLauf,
    Future<String> Function(String)? oeffneZiel,
    DateTime Function()? jetzt,
  }) : oeffneZiel = oeffneZiel ?? Sicherungsziel.oeffne,
       _jetzt = jetzt ?? DateTime.now;
  final AppDatabase db;
  final BackupService backupService;
  final bool Function() istVerbunden;
  bool get verbunden => istVerbunden();
  final void Function(Backupwarnung?) meldeWarnung;
  final void Function(BackupProbeErgebnis) meldeProbe;

  /// Jede Meldung des laufenden automatischen Backups, am Ende `null`
  /// (#615) – auch für den Lauf nach Zeitplan, der sonst ganz ohne Anzeige
  /// lief.
  final void Function(BackupProgress?)? meldeLauf;
  final Future<String> Function(String) oeffneZiel;
  final DateTime Function() _jetzt;
  void sperre() => _backupKey = null;

  SecretKey? _backupKey;
  bool _autoBackupRunning = false;
  bool get backupKeyAvailableThisSession => _backupKey != null;

  Future<void> setupBackupPassphrase(String passphrase) async {
    final wrapped = await VaultCrypto.createMasterKey(passphrase);
    await db.saveBackupKey(
      kdfSalt: wrapped.kdfSalt,
      nonce: wrapped.nonce,
      wrapped: wrapped.wrapped,
    );
    _backupKey = wrapped.masterKey;
  }

  Future<void> unlockBackupKeyWithPassphrase(String passphrase) async {
    final row = await db.backupSettingsRow();
    final kdfSalt = row?.kdfSalt;
    final nonce = row?.wrappedMasterKeyNonce;
    final wrapped = row?.wrappedMasterKey;
    if (kdfSalt == null || nonce == null || wrapped == null) {
      throw StateError('Keine Backup-Passphrase eingerichtet.');
    }
    _backupKey = await VaultCrypto.unwrapMasterKey(
      passphrase,
      kdfSalt: kdfSalt,
      nonce: nonce,
      wrapped: wrapped,
    );
  }

  Future<void> changeBackupPassphrase(String newPassphrase) async {
    final key = _backupKey;
    if (key == null) {
      throw StateError('Die Backup-Passphrase muss vorher entsperrt sein.');
    }
    final wrapped = await VaultCrypto.wrapMasterKey(key, newPassphrase);
    await db.saveBackupKey(
      kdfSalt: wrapped.kdfSalt,
      nonce: wrapped.nonce,
      wrapped: wrapped.wrapped,
    );
  }

  /// Entfernt nur die lokale Backup-Verschlüsselungs-Einrichtung – bereits
  /// bestehende verschlüsselte Backups am Zielort bleiben unangetastet
  /// (anders als beim gesperrten Ordner gibt es hier nichts "zu
  /// entschlüsseln", die Originaldateien in der Bibliothek selbst waren nie
  /// verschlüsselt).
  Future<void> removeBackupEncryption() async {
    await db.clearBackupKey();
    _backupKey = null;
  }

  /// Führt ein manuelles Backup aus – bei [encrypt] mit dem für diese
  /// Sitzung entsperrten Backup-Schlüssel (siehe [ensureBackupKeyAvailable]
  /// in pin_dialogs.dart, das der Aufrufer vorher ausgeführt haben muss).
  ///
  /// **Verbunden** (#206) sichert der Rechner die Bibliothek des Servers:
  /// Das Ziel entscheidet, was fehlt, und fehlende Originale kommen vom
  /// Server. Die Markierungen „gesichert“ stehen in `assets` und damit in
  /// einer abgeglichenen Tabelle – sie zu setzen bricht am Schutz
  /// `pv_nur_ueber_server` ab. Darum war die Sicherung hier vorher ganz
  /// gesperrt („Bad state: pv_nur_ueber_server“), und das automatische
  /// Backup lief verbunden gar nicht erst an.
  Stream<BackupProgress> runManualBackup(
    String destination, {
    required bool encrypt,
  }) async* {
    // Verschlüsselt verlangt, aber kein Schlüssel: abbrechen, ehe etwas
    // geschrieben ist. `null` hiesse dem Dienst „unverschlüsselt“, und es
    // entstünde still eine Klartextkopie (#388).
    final schluessel = encrypt ? _backupKey : null;
    if (encrypt && schluessel == null) {
      throw StateError('Die Backup-Passphrase muss vorher entsperrt sein.');
    }
    final grenze = await _backupGrenzeBytes();
    yield* backupService.performBackup(
      destination,
      encryptionKey: schluessel,
      maxBytesPerRun: grenze,
      markieren: !verbunden,
    );
  }

  /// Portionsgrenze je Sicherungslauf in Bytes, 0 = unbegrenzt (siehe
  /// BackupSettings.autoBackupMaxMbPerRun).
  Future<int> _backupGrenzeBytes() async {
    final config = await db.backupSettingsRow();
    final mb = config?.autoBackupMaxMbPerRun ?? 0;
    return mb > 0 ? mb * 1024 * 1024 : 0;
  }

  /// Was vom automatischen Backup in [destination] liegt (#303) – `null`,
  /// solange die Passphrase nicht entsperrt ist: Die Dateinamen im Ziel
  /// folgen aus dem Schlüssel.
  Future<Sicherungsstand?> zaehleSicherung(String destination) async {
    final key = _backupKey;
    if (key == null) return null;
    return backupService.sicherungsstand(await oeffneZiel(destination), key);
  }

  /// Was der letzte Lauf dort hinterlassen hat – geht ohne Schlüssel.
  Future<Sicherungsstand?> letzterSicherungsstand(String destination) async =>
      backupService.letzterStand(
        p.join(
          await oeffneZiel(destination),
          BackupService.autoBackupFolderName,
        ),
      );

  /// Löst das automatische Backup unabhängig vom Intervall manuell aus
  /// (z.B. über den "Jetzt synchronisieren"-Button in den Einstellungen).
  /// Setzt voraus, dass die Backup-Passphrase für diese Sitzung bereits
  /// entsperrt ist.
  Stream<BackupProgress> runAutoBackupNow(String destination) async* {
    if (_autoBackupRunning) throw const BackupLaeuftBereits();
    _autoBackupRunning = true;
    try {
      final key = _backupKey;
      if (key == null) {
        throw StateError('Die Backup-Passphrase muss vorher entsperrt sein.');
      }
      // Unter macOS den Zugriff aus dem gemerkten Merkmal (#211). Nicht
      // `yield*`: Dessen Fehler gingen am `catch` vorbei.
      final ziel = await oeffneZiel(destination);
      try {
        // Verbunden: siehe [runManualBackup].
        await for (final f in backupService.performAutoBackup(
          ziel,
          key,
          maxBytesPerRun: await _backupGrenzeBytes(),
          markieren: !verbunden,
        )) {
          meldeLauf?.call(f);
          if (f.wiederherstellungsprobe case final probe?) {
            meldeProbe(probe);
            // Übersprungen heisst: nichts geprüft, nichts gescheitert. Die
            // Zeile mit dem Hinweis geht unten durch (SIC-057).
            if (!probe.erfolgreich && !probe.uebersprungen) {
              if (BackupProbeFandSchaden.aus(probe) case final schaden?) {
                meldeWarnung((
                  grund: Backuphindernis.beschaedigt,
                  letzterLauf: null,
                  fehler: schaden.namen,
                ));
                throw schaden;
              }
              meldeWarnung((
                grund: Backuphindernis.fehlgeschlagen,
                letzterLauf: null,
                fehler: probe.fehler,
              ));
              throw StateError(probe.fehler ?? 'pv_probe_unlesbar');
            }
          }
          yield f;
        }
      } on FileSystemException catch (e) {
        if (Sicherungsziel.zugriffVerweigert(e)) {
          throw BackupZielGesperrt(destination);
        }
        rethrow;
      }
      await db.setLastAutoBackupAt(_jetzt());
      meldeWarnung(null);
    } finally {
      _autoBackupRunning = false;
      meldeLauf?.call(null);
    }
  }

  /// Prüft, ob das automatische Backup fällig ist (aktiviert, Ziel gesetzt,
  /// Intervall abgelaufen) und der Backup-Schlüssel für diese Sitzung
  /// bereits vorliegt – wenn nicht, wird NICHT nach der Passphrase gefragt
  /// (das würde unerwartet mitten in der Nutzung passieren), sondern der
  /// Lauf einfach übersprungen; die Einstellungen zeigen dann an, dass eine
  /// erneute Passphrase-Eingabe nötig ist. Läuft nur, solange die App offen
  /// ist – kein Hintergrunddienst, siehe Klassenkommentar in
  /// [BackupService.performAutoBackup].
  Future<void> runAutoBackupIfDue() async {
    if (_autoBackupRunning) return;
    _autoBackupRunning = true;
    try {
      await _wennFaellig();
    } finally {
      _autoBackupRunning = false;
      meldeLauf?.call(null);
    }
  }

  Future<void> _wennFaellig() async {
    final config = await db.backupSettingsRow();
    if (config == null || !config.autoBackupEnabled) return;
    final destination = config.autoBackupDestination;
    if (destination == null || destination.isEmpty) return;

    final lastRun = config.lastAutoBackupAt;
    if (lastRun != null) {
      final due = lastRun.add(Duration(hours: config.autoBackupIntervalHours));
      if (_jetzt().isBefore(due)) return;
    }

    final key = _backupKey;
    if (key == null) {
      // Passphrase muss erst wieder manuell entsperrt werden. Bis #207
      // geschah das wortlos: Das Backup blieb wochenlang aus, und nur die
      // Einstellungen hätten es gezeigt.
      meldeWarnung((
        grund: Backuphindernis.passphrase,
        letzterLauf: lastRun,
        fehler: null,
      ));
      return;
    }

    try {
      var ausfaelle = 0;
      var zusatzAusfaelle = 0;
      await for (final f in backupService.performAutoBackup(
        // Unter macOS über das gemerkte Merkmal (#211).
        await oeffneZiel(destination),
        key,
        maxBytesPerRun: (config.autoBackupMaxMbPerRun > 0)
            ? config.autoBackupMaxMbPerRun * 1024 * 1024
            : 0,
        // Verbunden: siehe [runManualBackup].
        markieren: !verbunden,
      )) {
        meldeLauf?.call(f);
        ausfaelle = f.fehlgeschlagen ?? ausfaelle;
        zusatzAusfaelle = f.zusatzdateienOffen ?? zusatzAusfaelle;
        if (f.wiederherstellungsprobe case final probe?) {
          meldeProbe(probe);
          // Passt kein Original ins Prüfbudget, ist die Sicherung trotzdem
          // vollständig. Vorher scheiterte hier jeder Lauf mit „Bad state:
          // pv_probe_stichprobe_zu_gross“, und „Letzter Lauf“ blieb leer
          // (SIC-057).
          if (!probe.erfolgreich && !probe.uebersprungen) {
            throw BackupProbeFandSchaden.aus(probe) ??
                StateError(probe.fehler ?? 'pv_probe_unlesbar');
          }
        }
      }
      await db.setLastAutoBackupAt(_jetzt());
      // Einzelne Dateien, die nicht gingen (verbunden etwa: Server kurz
      // weg), kommen beim nächsten Lauf wieder dran – gesagt wird es
      // trotzdem.
      meldeWarnung(
        ausfaelle + zusatzAusfaelle == 0
            ? null
            : (
                grund: Backuphindernis.dateienFehlen,
                letzterLauf: _jetzt(),
                fehler: '${ausfaelle + zusatzAusfaelle}',
              ),
      );
    } on BackupProbeFandSchaden catch (e) {
      protokoll('Automatisches Backup: beschädigt im Ziel: ${e.namen}');
      meldeWarnung((
        grund: Backuphindernis.beschaedigt,
        letzterLauf: lastRun,
        fehler: e.namen,
      ));
    } catch (e) {
      protokoll('Automatisches Backup fehlgeschlagen: $e');
      meldeWarnung((
        grund: Sicherungsziel.zugriffVerweigert(e)
            ? Backuphindernis.zielGesperrt
            : Backuphindernis.fehlgeschlagen,
        letzterLauf: lastRun,
        fehler: '$e',
      ));
    }
  }
}

/// Warum das automatische Backup ausbleibt (siehe
/// [LibraryState.backupwarnung]).
enum Backuphindernis {
  /// Fällig, aber die Passphrase wurde in dieser Sitzung nicht eingegeben.
  passphrase,

  /// Gelaufen und gescheitert.
  fehlgeschlagen,

  /// Gelaufen, aber einzelne Dateien gingen nicht ([Backupwarnung.fehler]
  /// trägt ihre Zahl).
  dateienFehlen,

  /// Das Betriebssystem lässt nicht ins Ziel schreiben – unter macOS fehlt
  /// das Merkmal für den Ordner, er muss einmal neu gewählt werden (#211).
  zielGesperrt,

  /// Die Wiederherstellungsprobe fand beschädigte Dateien im Ziel; der
  /// nächste Lauf schreibt sie neu ([Backupwarnung.fehler] nennt sie, #494).
  beschaedigt,
}

typedef Backupwarnung = ({
  Backuphindernis grund,
  DateTime? letzterLauf,
  String? fehler,
});

class BackupLaeuftBereits implements Exception {
  const BackupLaeuftBereits();
}

/// Die Wiederherstellungsprobe fand beschädigte Dateien im Ziel (#494).
/// Vorher kam nur „Bad state: pv_probe_unlesbar“ an, ohne die Aufnahme.
class BackupProbeFandSchaden implements Exception {
  const BackupProbeFandSchaden(this.namen);

  /// Die Namen der Aufnahmen, höchstens fünf, durch Komma getrennt.
  final String namen;

  static BackupProbeFandSchaden? aus(BackupProbeErgebnis probe) {
    if (probe.beschaedigt.isEmpty) return null;
    final namen = [for (final b in probe.beschaedigt) b.name];
    return BackupProbeFandSchaden(
      namen.length > 5 ? '${namen.take(5).join(', ')} …' : namen.join(', '),
    );
  }

  @override
  String toString() => 'BackupProbeFandSchaden($namen)';
}
