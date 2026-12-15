import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'package:kern/db/database.dart';
import 'package:kern/services/backup_auswahl.dart';
import '../../l10n/app_localizations.dart';
import '../../services/backup_service.dart';
import '../../services/backup_verification_service.dart';
import '../../services/groessentext.dart';
import '../../services/meldungsdienst.dart';
import '../../services/platform/folder_access.dart';
import '../../services/sicherungsziel.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/pin_dialogs.dart';
import '../../widgets/progress_dialog.dart';
import '../backup_auswahl_screen.dart';
import '../importquittungen_screen.dart';
import 'einstellungsstand.dart';
import 'gemeinsam.dart';
import 'backup_probe_status.dart';
import 'backup_stand.dart';

/// Die Passphrase, mit der Sicherungen verschlüsselt werden.
class SicherungsschluesselGruppe extends StatelessWidget {
  const SicherungsschluesselGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Card(
        child: FutureBuilder<bool>(
          future: stand.hasBackupKeyFuture,
          builder: (context, snapshot) {
            final hasKey = snapshot.data ?? false;
            if (!hasKey) {
              return ListTile(
                leading: const Icon(Icons.enhanced_encryption_outlined),
                title: Text(AppTexte.of(context).einstPassphraseEinrichten),
                subtitle: Text(
                  AppTexte.of(context).einstBackupVerschluesselungText,
                ),
                isThreeLine: true,
                trailing: FilledButton(
                  onPressed: () => _setupBackupPassphrase(stand),
                  child: Text(AppTexte.of(context).allgEinrichten),
                ),
              );
            }
            final unlocked = stand.library.backupKeyAvailableThisSession;
            return Column(
              children: [
                ListTile(
                  leading: Icon(
                    unlocked ? Icons.lock_open_outlined : Icons.lock_outline,
                  ),
                  title: Text(AppTexte.of(context).einstBackupPassphrase),
                  subtitle: Text(
                    unlocked
                        ? AppTexte.of(context).einstBackupEntsperrt
                        : AppTexte.of(context).einstBackupGesperrt,
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _changeBackupPassphrase(stand),
                          child: Text(AppTexte.of(context).einstBackupAendern),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _removeBackupEncryption(stand),
                          child: Text(AppTexte.of(context).allgEntfernen),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

/// Sichern, Wiederherstellen und Prüfen von Hand.
class SicherungVonHandGruppe extends StatelessWidget {
  const SicherungVonHandGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(AppTexte.of(context).einstLetztesBackup),
              subtitle: Text(
                stand.lastBackup == null
                    ? AppTexte.of(context).einstBackupNieGesichert
                    : AppTexte.of(context).einstBackupZusammenfassung(
                        datumText(context, stand.lastBackup!.performedAt),
                        stand.lastBackup!.fileCount,
                        stand.lastBackup!.destinationPath,
                      ),
              ),
            ),
            const Divider(height: 1),
            CheckboxListTile(
              value: stand.encryptManualBackup,
              onChanged: (v) =>
                  stand.aendere(() => stand.encryptManualBackup = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(AppTexte.of(context).einstBackupVerschluesseln),
              subtitle: Text(AppTexte.of(context).einstBackupPassphraseAbfrage),
            ),
            // Was mitkommt und was nicht. Der Hinweis stand nirgends, und
            // der Unterschied ist erheblich: Ohne Passphrase liegt kein
            // Schnappschuss der Datenbank in der Sicherung, und damit
            // kämen Personen, Stammbaum, Reisen und Aktivitäten beim
            // Zurückspielen nicht wieder (Befund der 19. Prüfrunde).
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                AppTexte.of(context).einstBackupManuellHinweis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _runBackup(stand),
                      icon: const Icon(Icons.backup_outlined),
                      label: Text(AppTexte.of(context).einstJetztSichern),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _runRestore(stand),
                      icon: const Icon(Icons.settings_backup_restore),
                      label: Text(AppTexte.of(context).einstWiederherstellen),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _pruefeBackup(stand),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(AppTexte.of(context).einstBackupPruefen),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _pruefeWiederherstellung(stand),
              icon: const Icon(Icons.restore_outlined),
              label: Text(AppTexte.of(context).backupProbeStarten),
            ),
            ListTile(
              leading: const Icon(Icons.image_search_outlined),
              title: Text(AppTexte.of(context).backupAuswahlTitel),
              onTap: () => _durchsucheSicherung(stand),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(AppTexte.of(context).importQuittungenTitel),
              onTap: () => zeigeImportquittungen(stand.kontext, stand.library),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Text(
                AppTexte.of(context).einstBackupZielHinweis,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Die automatische Sicherung: Ziel, Abstand, Menge je Lauf.
class AutomatischeSicherungGruppe extends StatelessWidget {
  const AutomatischeSicherungGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Text(
          AppTexte.of(context).einstBackupAutoHinweis,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      Card(
        child: FutureBuilder<BackupSettingsData?>(
          future: stand.backupSettingsFuture,
          builder: (context, snapshot) {
            final config = snapshot.data;
            final enabled = config?.autoBackupEnabled ?? false;
            final destination = config?.autoBackupDestination;
            final intervalHours = config?.autoBackupIntervalHours ?? 24;
            final maxMbPerRun = config?.autoBackupMaxMbPerRun ?? 0;
            final lastRun = config?.lastAutoBackupAt;
            final keyReady = stand.library.backupKeyAvailableThisSession;

            return Column(
              children: [
                SwitchListTile(
                  value: enabled,
                  onChanged: destination == null
                      ? null
                      : (v) async {
                          await stand.library.db.setAutoBackupConfig(
                            enabled: v,
                          );
                          if (stand.aktiv) stand.reloadBackupSettings();
                        },
                  title: Text(AppTexte.of(context).allgAktiv),
                  subtitle: Text(
                    destination ?? AppTexte.of(context).einstBackupZuerstZiel,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(AppTexte.of(context).einstZielordner),
                  subtitle: Text(
                    destination ?? AppTexte.of(context).einstBackupKeinOrdner,
                  ),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      // Mit Merkmal: Unter macOS hielt der Zugriff auf
                      // einen nur per Pfad gemerkten Ordner bis zum
                      // nächsten Start (#211, siehe Sicherungsziel).
                      final picked = await FolderAccess.forCurrentPlatform()
                          .pickFolder(
                            message: AppTexte.of(
                              context,
                            ).einstBackupAutoZielWaehlen,
                          );
                      if (picked == null) return;
                      await Sicherungsziel.merke(picked.path, picked.token);
                      await stand.library.db.setAutoBackupConfig(
                        enabled: enabled,
                        destination: picked.path,
                      );
                      if (stand.aktiv) stand.reloadBackupSettings();
                    },
                    child: Text(AppTexte.of(context).einstWaehlen),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(AppTexte.of(context).einstIntervall),
                  trailing: DropdownButton<int>(
                    value: intervalHours,
                    items: [
                      DropdownMenuItem(
                        value: 1,
                        child: Text(AppTexte.of(context).einstStuendlich),
                      ),
                      DropdownMenuItem(
                        value: 6,
                        child: Text(
                          AppTexte.of(context).einstIntervallSechsStunden,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 24,
                        child: Text(AppTexte.of(context).einstTaeglich),
                      ),
                      DropdownMenuItem(
                        value: 168,
                        child: Text(AppTexte.of(context).einstWoechentlich),
                      ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await stand.library.db.setAutoBackupConfig(
                        enabled: enabled,
                        intervalHours: v,
                      );
                      if (stand.aktiv) stand.reloadBackupSettings();
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history_outlined),
                  title: Text(
                    AppTexte.of(context).einstBackupGenerationenTitel,
                  ),
                  subtitle: Text(
                    AppTexte.of(context).einstBackupGenerationenText,
                    style: const TextStyle(fontSize: 12),
                  ),
                  isThreeLine: true,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.speed_outlined),
                  title: Text(AppTexte.of(context).einstMengeJeLauf),
                  subtitle: Text(
                    AppTexte.of(context).einstBackupGrenzeText,
                    style: const TextStyle(fontSize: 12),
                  ),
                  isThreeLine: true,
                  trailing: DropdownButton<int>(
                    value: maxMbPerRun,
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text(AppTexte.of(context).einstUnbegrenzt),
                      ),
                      const DropdownMenuItem(value: 500, child: Text('500 MB')),
                      const DropdownMenuItem(value: 2000, child: Text('2 GB')),
                      const DropdownMenuItem(
                        value: 10000,
                        child: Text('10 GB'),
                      ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await stand.library.db.setAutoBackupMaxMbPerRun(v);
                      if (stand.aktiv) stand.reloadBackupSettings();
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(AppTexte.of(context).einstLetzterLauf),
                  subtitle: Text(
                    lastRun == null
                        ? AppTexte.of(context).einstNieAusgefuehrt
                        : datumZeitText(context, lastRun),
                  ),
                ),
                // Was der Lauf gerade tut, auch der nach Zeitplan (#615).
                BackupLaufAnzeige(
                  lauf: stand.library.laufendeSicherung,
                  // Danach stimmen „Letzter Lauf“ und der Stand nicht mehr.
                  beendet: () {
                    if (stand.aktiv) stand.reloadBackupSettings();
                  },
                ),
                // Wie viel gesichert ist und wie viel aussteht (#303).
                if (destination != null)
                  BackupStandAnzeige(
                    ziel: destination,
                    letzterLauf: lastRun,
                    entsperrt: keyReady,
                    zaehle: stand.library.zaehleSicherung,
                    gemerkt: stand.library.letzterSicherungsstand,
                    entsperren: () async {
                      final ok = await _schluesselBereit(stand);
                      if (ok && stand.aktiv) stand.reloadBackupSettings();
                    },
                  ),
                if (destination != null)
                  BackupProbeStatus(
                    dienst: stand.library.backupService,
                    ziel: destination,
                    letzterLauf: lastRun,
                  ),
                if (enabled && !keyReady)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xs,
                    ),
                    child: Text(
                      AppTexte.of(context).einstBackupPassphraseGesperrt,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.semantik.warnung,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: SizedBox(
                    width: double.infinity,
                    // Gesperrt, solange ein Lauf geht: Ein zweiter scheiterte
                    // ohnehin an „läuft bereits“.
                    child: ValueListenableBuilder<BackupProgress?>(
                      valueListenable: stand.library.laufendeSicherung,
                      builder: (context, lauf, _) => FilledButton.icon(
                        onPressed: destination == null || lauf != null
                            ? null
                            : () => _runAutoBackupNow(stand),
                        icon: const Icon(Icons.sync),
                        label: Text(
                          AppTexte.of(context).einstJetztSynchronisieren,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

/// Die Zeile im Fortschrittsfenster der Wiederherstellung.
///
/// Die Übernahme aus dem Datenbank-Schnappschuss muss dastehen: Sie ist
/// der Unterschied zwischen „die Fotos sind zurück" und „die Bibliothek
/// ist zurück", und ohne ein Wort dazu bemerkt man erst Tage später, dass
/// die Namen an den Gesichtern fehlen.
String _wiederherstellZeile(AppTexte t, BackupProgress p) {
  if (p.wiederherstellung case final ergebnis?) {
    if (ergebnis.abgeschlossen) {
      if (!ergebnis.erfolgreich) {
        throw WiederherstellungUnvollstaendig(ergebnis);
      }
      return t.backupRestoreZusammenfassung(
        ergebnis.importiert,
        ergebnis.vorhanden,
      );
    }
  }
  if (p.uebernommeneZeilen != null) {
    return t.backupUebernommen(p.uebernommeneZeilen!);
  }
  if (p.ausschnitteNeu) {
    return '${t.backupAusschnitteNeu}  ${p.done} / ${p.total}';
  }
  return '${p.done} / ${p.total}'
      '${p.currentFile != null ? ' — ${p.currentFile}' : ''}';
}

/// Eine Zeile Backup-Fortschritt.
///
/// Der Dienst meldet nur Zahlen und Dateinamen; ob die Mengenbegrenzung
/// gegriffen hat, steht als Zahl in [BackupProgress.grenzeOffen] und wird
/// erst hier zu einem Satz.
@visibleForTesting
String backupZeile(AppTexte t, BackupProgress p) {
  if (p.zusatzdateienOffen != null) {
    return '${t.backupVariantenOffen}: ${p.zusatzdateienOffen} (${groessentext(p.zusatzdateienBytes ?? 0)})';
  }
  if (p.wiederherstellungsprobe case final probe?) {
    return backupProbeTextMit(
      t,
      probe,
      // In der Sprache der Oberfläche: Ohne Angabe nahm DateFormat die
      // Vorgabe von intl, und in deutscher Oberfläche stand „11/17/2026“.
      (d) => datumZeitTextIn(t.localeName, d),
    );
  }
  if (p.fehlgeschlagen != null) {
    return t.backupNichtGesichert(p.fehlgeschlagen!);
  }
  if (p.grenzeOffen != null) {
    return t.backupGrenzeErreicht(
      p.grenzeOffen!,
      groessentext(p.grenzeOffenBytes ?? 0),
    );
  }
  if (p.schritt case final schritt?) return _schrittZeilen(t, p, schritt);
  final zeile =
      '${p.done} / ${p.total}'
      '${p.currentFile != null ? ' — ${p.currentFile}' : ''}';
  final gesichert = p.gesichertBytes, gesamt = p.gesamtBytes;
  if (gesichert == null || gesamt == null) return zeile;
  // Wie viel schon im Ziel liegt und wie viel aussteht (#303).
  return '$zeile\n${t.backupLaufMenge(groessentext(gesichert), groessentext(gesamt), groessentext(gesamt - gesichert))}';
}

/// Was das automatische Backup gerade tut, darunter Zählerstand und
/// Menge (#615).
String _schrittZeilen(AppTexte t, BackupProgress p, Sicherungsschritt schritt) {
  final datei = p.currentFile ?? '';
  final groesse = groessentext(p.dateiBytes ?? 0);
  final was = switch (schritt) {
    Sicherungsschritt.datenbank => t.backupSchrittDatenbank,
    Sicherungsschritt.abgleichen => t.backupSchrittAbgleichen,
    Sicherungsschritt.holen => t.backupSchrittHolen(datei, groesse),
    Sicherungsschritt.speichern => t.backupSchrittSpeichern(datei, groesse),
    Sicherungsschritt.dateiliste => t.backupSchrittDateiliste,
    Sicherungsschritt.probe => t.backupSchrittProbe,
  };
  if (p.total == 0) return was;
  // Beim Abgleich die Datei, die gerade geprüft wurde; beim Holen und
  // Speichern steht sie schon in der ersten Zeile.
  final zaehler =
      '${p.done} / ${p.total}'
      '${schritt == Sicherungsschritt.abgleichen && p.currentFile != null ? ' — ${p.currentFile}' : ''}';
  final gesichert = p.gesichertBytes, gesamt = p.gesamtBytes;
  return [
    was,
    zaehler,
    if (gesichert != null && gesamt != null)
      t.backupLaufMenge(
        groessentext(gesichert),
        groessentext(gesamt),
        groessentext(gesamt - gesichert),
      ),
  ].join('\n');
}

/// Der laufende automatische Backup-Lauf, wie [backupZeile] ihn beschreibt,
/// mit Balken (#615). Unsichtbar, solange keiner läuft. Vorher lief der
/// Lauf nach Zeitplan ganz ohne Anzeige: Man sah nur, wie viel aussteht.
class BackupLaufAnzeige extends StatefulWidget {
  const BackupLaufAnzeige({
    super.key,
    required this.lauf,
    required this.beendet,
  });

  final ValueListenable<BackupProgress?> lauf;

  /// Wenn ein Lauf zu Ende ging.
  final VoidCallback beendet;

  @override
  State<BackupLaufAnzeige> createState() => _BackupLaufAnzeigeState();
}

class _BackupLaufAnzeigeState extends State<BackupLaufAnzeige> {
  late BackupProgress? _lauf = widget.lauf.value;

  @override
  void initState() {
    super.initState();
    widget.lauf.addListener(_neu);
  }

  @override
  void didUpdateWidget(BackupLaufAnzeige alt) {
    super.didUpdateWidget(alt);
    if (!identical(alt.lauf, widget.lauf)) {
      alt.lauf.removeListener(_neu);
      widget.lauf.addListener(_neu);
      _lauf = widget.lauf.value;
    }
  }

  @override
  void dispose() {
    widget.lauf.removeListener(_neu);
    super.dispose();
  }

  void _neu() {
    final neu = widget.lauf.value;
    final ende = _lauf != null && neu == null;
    setState(() => _lauf = neu);
    if (ende) widget.beendet();
  }

  /// Nach Bytes wie der Stand darunter; während Datenbank, Dateiliste und
  /// Probe ohne Mass, denn die zählen keine Dateien.
  static double? _anteil(BackupProgress p) => switch (p.schritt) {
    Sicherungsschritt.datenbank ||
    Sicherungsschritt.dateiliste ||
    Sicherungsschritt.probe ||
    null => null,
    _ when (p.gesamtBytes ?? 0) > 0 => (p.gesichertBytes ?? 0) / p.gesamtBytes!,
    _ when p.total > 0 => p.done / p.total,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final p = _lauf;
    if (p == null) return const SizedBox.shrink();
    final t = AppTexte.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        ListTile(
          leading: const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          title: Text(t.backupLaufTitel),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(backupZeile(t, p)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LinearProgressIndicator(value: _anteil(p)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _backupPruefZeile(AppTexte t, BackupPrueffortschritt p) {
  if (p.abgeschlossen) {
    return p.erfolgreich
        ? t.einstBackupPruefungErfolgreich(p.gueltig)
        : t.einstBackupPruefungFehler(p.gueltig, p.fehlend, p.beschaedigt);
  }
  return '${p.erledigt} / ${p.gesamt}'
      '${p.datei != null ? ' — ${p.datei}' : ''}';
}

Future<void> _runBackup(Einstellungsstand stand) async {
  final context = stand.kontext;
  if (stand.encryptManualBackup) {
    final ok = await _schluesselBereit(stand);
    if (!ok || !context.mounted) return;
  }
  final destination = await FilePicker.getDirectoryPath(
    dialogTitle: AppTexte.of(context).einstBackupZielWaehlen,
  );
  if (destination == null || !context.mounted) return;
  final t = AppTexte.of(context);
  // Vor dem Dialog: Dessen Builder läuft bei jedem Neuaufbau der App
  // erneut, und ein dort erzeugter Strom finge von vorn an (#423).
  final verlauf = stand.library
      .runManualBackup(destination, encrypt: stand.encryptManualBackup)
      .map((p) => backupZeile(t, p));
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => ProgressDialog(
      title: AppTexte.of(context).einstBackupSichertLaeuft,
      stream: verlauf,
    ),
  );
  stand.refresh();
}

Future<void> _runRestore(Einstellungsstand stand) async {
  final context = stand.kontext;
  // Verbunden geht es nicht (#245) – gesagt wird es vor dem Ordnerdialog,
  // nicht erst, wenn jede Datei gescheitert ist (serversperre.dart).
  stand.library.pruefeWiederherstellen();
  final source = await FilePicker.getDirectoryPath(
    dialogTitle: AppTexte.of(context).einstBackupOrdnerWaehlen,
  );
  if (source == null || !context.mounted) return;

  final wurzel = await BackupPruefdienst.findeBackupWurzel(source);
  String? passphrase;
  if (await File(p.join(wurzel, 'vault.key')).exists()) {
    if (!context.mounted) return;
    passphrase = await showEnterPassphraseDialog(
      context,
      title: AppTexte.of(context).einstBackupPassphraseEingeben,
    );
    if (passphrase == null) return;
  }

  final generationen = await stand.library.backupService.autoBackupGenerations(
    wurzel,
  );
  if (!context.mounted) return;
  final auswahl = await _waehleWiederherstellungspunkt(stand, generationen);
  if (auswahl == null || !context.mounted) return;
  final generation = auswahl.generation;

  // Die Texte einmal hier holen und nicht im Rückruf des Stroms: Der
  // läuft später, und der Prüfer nimmt den Kontext dann zu Recht nicht
  // mehr an. Der Strom entsteht vor dem Dialog: Dessen Builder läuft bei
  // jedem Neuaufbau der App erneut, und das Zurückschreiben des
  // Erinnerungsfilters löst selbst einen aus (#423).
  final t = AppTexte.of(context);
  final verlauf = stand.library
      .restoreFromBackup(
        wurzel,
        passphrase: passphrase,
        generationSnapshotPath: generation?.snapshotPath,
      )
      .map((p) => _wiederherstellZeile(t, p));
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => ProgressDialog(
      title: t.einstBackupWiederherstellenLaeuft,
      stream: verlauf,
    ),
  );
  stand.refresh();
}

Future<void> _durchsucheSicherung(Einstellungsstand stand) async {
  final context = stand.kontext;
  final t = AppTexte.of(context);
  try {
    final quelle = await FilePicker.getDirectoryPath(
      dialogTitle: t.einstBackupOrdnerWaehlen,
    );
    if (quelle == null || !context.mounted) return;
    final wurzel = await BackupPruefdienst.findeBackupWurzel(quelle);
    String? passphrase;
    if (await File(p.join(wurzel, 'vault.key')).exists()) {
      if (!context.mounted) return;
      passphrase = await showEnterPassphraseDialog(
        context,
        title: t.einstBackupPassphraseEingeben,
      );
      if (passphrase == null) return;
    }
    final generationen = await stand.library.backupService
        .autoBackupGenerations(wurzel);
    if (!context.mounted) return;
    final auswahl = await _waehleWiederherstellungspunkt(stand, generationen);
    if (auswahl == null || !context.mounted) return;
    final katalog = BackupAuswahl.oeffne(
      wurzel,
      schemaVersion: stand.library.db.schemaVersion,
      passphrase: passphrase,
      generation: auswahl.generation?.snapshotPath,
    );
    final bibliothek = stand.library.paths.root.parent;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FutureBuilder<BackupAuswahl>(
          future: katalog,
          builder: (context, snapshot) {
            if (snapshot.data case final daten?) {
              return BackupAuswahlScreen(
                katalog: daten,
                bibliothek: bibliothek,
              );
            }
            return Scaffold(
              appBar: AppBar(title: Text(t.backupAuswahlTitel)),
              body: Center(
                child: snapshot.hasError
                    ? Text(t.backupAuswahlLesefehler)
                    : const CircularProgressIndicator(),
              ),
            );
          },
        ),
      ),
    );
  } on Object {
    if (context.mounted) melde.fehler(t.backupAuswahlLesefehler);
  }
}

/// `null` bedeutet ausschließlich Abbruch. Ohne Generationen wird der
/// aktuelle Stand direkt gewählt; sonst ist jede Wahl ausdrücklich.
Future<Wiederherstellungsauswahl?> _waehleWiederherstellungspunkt(
  Einstellungsstand stand,
  List<BackupGeneration> generationen,
) async {
  final context = stand.kontext;
  if (generationen.isEmpty) return const Wiederherstellungsauswahl.aktuell();
  final t = AppTexte.of(context);
  return showModalBottomSheet<Wiederherstellungsauswahl>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Text(
              t.einstBackupWiederherstellungspunktTitel,
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: Text(t.einstBackupAktuellerStand),
            subtitle: Text(t.einstBackupAktuellerStandText),
            onTap: () => Navigator.pop(
              sheetContext,
              const Wiederherstellungsauswahl.aktuell(),
            ),
          ),
          const Divider(),
          for (final generation in generationen)
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(
                t.einstBackupGenerationZeit(
                  datumZeitText(context, generation.createdAt),
                ),
              ),
              subtitle: Text(t.einstBackupGenerationText),
              onTap: () => Navigator.pop(
                sheetContext,
                Wiederherstellungsauswahl.generation(generation),
              ),
            ),
        ],
      ),
    ),
  );
}

Future<void> _pruefeBackup(Einstellungsstand stand) async {
  final context = stand.kontext;
  final source = await FilePicker.getDirectoryPath(
    dialogTitle: AppTexte.of(context).einstBackupOrdnerWaehlen,
  );
  if (source == null || !context.mounted) return;
  final wurzel = await BackupPruefdienst.findeBackupWurzel(source);
  String? passphrase;
  if (await File(p.join(wurzel, 'vault.key')).exists()) {
    if (!context.mounted) return;
    passphrase = await showEnterPassphraseDialog(
      context,
      title: AppTexte.of(context).einstBackupPassphraseEingeben,
    );
    if (passphrase == null) return;
  }
  if (!context.mounted) return;
  final t = AppTexte.of(context);
  BackupPrueffortschritt? letzter;
  // Vor dem Dialog: Dessen Builder läuft bei jedem Neuaufbau der App
  // erneut (#423).
  final verlauf = BackupPruefdienst()
      .pruefe(wurzel, passphrase: passphrase)
      .map((fortschritt) {
        letzter = fortschritt;
        return _backupPruefZeile(t, fortschritt);
      });
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) =>
        ProgressDialog(title: t.einstBackupPruefungLaeuft, stream: verlauf),
  );
  if (!context.mounted || letzter == null) return;
  if (letzter!.erfolgreich) {
    melde.erfolg(t.einstBackupPruefungErfolgreich(letzter!.gueltig));
  } else {
    melde.warnung(
      t.einstBackupPruefungFehler(
        letzter!.gueltig,
        letzter!.fehlend,
        letzter!.beschaedigt,
      ),
    );
  }
}

/// Entsperrt den Sicherungsschlüssel, falls nötig – und zeigt den neuen
/// Stand gleich an.
///
/// Die Gruppe liest „entsperrt“ nur beim Aufbau
/// ([LibraryState.backupKeyAvailableThisSession]). Wer über „Ändern“ mit
/// der richtigen Passphrase entsperrte und dann abbrach, sah weiter
/// „Eingerichtet – wird beim nächsten Backup abgefragt.“ mit Schloss
/// (SIC-005); dasselbe galt für „Verschlüsselung entfernen“ und die
/// Sicherungen. Deshalb geht jedes Entsperren der Einstellungen hier
/// durch.
Future<bool> _schluesselBereit(Einstellungsstand stand) async {
  final ok = await ensureBackupKeyAvailable(stand.kontext, stand.library);
  if (ok && stand.aktiv) stand.reloadBackupKeyState();
  return ok;
}

Future<void> _setupBackupPassphrase(Einstellungsstand stand) =>
    _schluesselBereit(stand);

Future<void> _changeBackupPassphrase(Einstellungsstand stand) async {
  final context = stand.kontext;
  final unlocked = await _schluesselBereit(stand);
  if (!unlocked || !context.mounted) return;
  final newPass = await showSetPassphraseDialog(context);
  if (newPass == null) return;
  await stand.library.changeBackupPassphrase(newPass);
}

Future<void> _removeBackupEncryption(Einstellungsstand stand) async {
  final context = stand.kontext;
  final unlocked = await _schluesselBereit(stand);
  if (!unlocked || !context.mounted) return;
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppTexte.of(context).einstBackupEntschluesselnTitel),
      content: Text(AppTexte.of(context).einstBackupEntschluesselnText),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(AppTexte.of(context).allgEntfernen),
        ),
      ],
    ),
  );
  if (confirm == true) {
    await stand.library.removeBackupEncryption();
    if (context.mounted) stand.reloadBackupKeyState();
  }
}

/// „Jetzt synchronisieren“: das automatische Backup sofort, ohne Fenster
/// (#622).
///
/// Vorher stand ein Fenster ohne Schliessen über der App, bis der Lauf
/// endete – bei einem Cloud-Ordner als Ziel leicht eine Stunde. Was der
/// Lauf tut, steht ohnehin unter „Läuft gerade“ ([BackupLaufAnzeige],
/// #615), und wie der Lauf nach Zeitplan geht er weiter, wenn man die
/// Einstellungen verlässt. Das Ergebnis kommt als Meldung; „Letzter Lauf“
/// und den Stand lädt die Anzeige an seinem Ende neu.
Future<void> _runAutoBackupNow(Einstellungsstand stand) async {
  final context = stand.kontext;
  final ok = await _schluesselBereit(stand);
  if (!ok || !context.mounted) return;
  final config = await stand.library.db.backupSettingsRow();
  final destination = config?.autoBackupDestination;
  if (destination == null || !context.mounted) return;
  // Vorher auflösen: Der Lauf überdauert leicht die Seite, und einen
  // BuildContext so lange festzuhalten ist genau das, wovor
  // `use_build_context_synchronously` warnt.
  final t = AppTexte.of(context);
  BackupProgress? letzte;
  try {
    await for (final p in stand.library.runAutoBackupNow(destination)) {
      letzte = p;
    }
  } on BackupZielGesperrt {
    // Lesbar statt „PathAccessException … errno = 1“ (#211).
    melde.fehler(t.einstBackupFehlgeschlagen(t.backupZielGesperrt));
    return;
  } catch (e) {
    melde.fehler(t.einstBackupFehlgeschlagen(fehlertextMit(t, e)));
    return;
  }
  final p = letzte;
  final zeile =
      p == null ||
          p.total == 0 &&
              p.wiederherstellungsprobe == null &&
              (p.schritt == null || p.schritt == Sicherungsschritt.abgleichen)
      ? t.einstBackupKeineNeuen
      : backupZeile(t, p);
  // Einzelne Dateien, die nicht gingen, kommen beim nächsten Lauf wieder
  // dran; gelungen ist der Lauf trotzdem.
  if (p?.fehlgeschlagen != null) {
    melde.warnung(t.einstBackupErgebnis(zeile));
  } else {
    melde.erfolg(t.einstBackupErgebnis(zeile));
  }
}

Future<void> _pruefeWiederherstellung(Einstellungsstand stand) async {
  final context = stand.kontext;
  final t = AppTexte.of(context);
  final source = await FilePicker.getDirectoryPath(
    dialogTitle: t.einstBackupOrdnerWaehlen,
  );
  if (source == null || !context.mounted) return;
  final wurzel = await BackupPruefdienst.findeBackupWurzel(source);
  String? passphrase;
  if (await File(p.join(wurzel, 'vault.key')).exists()) {
    if (!context.mounted) return;
    passphrase = await showEnterPassphraseDialog(
      context,
      title: t.einstBackupPassphraseEingeben,
    );
    if (passphrase == null) return;
  }
  if (!context.mounted) return;
  BackupProbeErgebnis? ergebnis;
  final format = DateFormat.yMd(
    Localizations.localeOf(context).toString(),
  ).add_Hm();
  // Vor dem Dialog: Dessen Builder läuft bei jedem Neuaufbau der App
  // erneut, und die Probe beginnt schon beim Aufruf, nicht erst beim
  // Abonnieren (#423).
  final verlauf =
      Stream.fromFuture(
        stand.library.backupService.pruefeWiederherstellung(
          wurzel,
          passphrase: passphrase,
        ),
      ).map((r) {
        ergebnis = r;
        return backupProbeTextMit(t, r, format.format);
      });
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) =>
        ProgressDialog(title: t.backupProbeTitel, stream: verlauf),
  );
  if (context.mounted && ergebnis != null) {
    final text = backupProbeText(context, ergebnis!);
    if (ergebnis!.erfolgreich) {
      melde.erfolg(text);
    } else {
      melde.warnung(text);
    }
  }
}
