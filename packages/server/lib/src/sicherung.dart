import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:kern/abgleich/anmeldung.dart' show passwortMindestlaenge;
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/backup_fotokammer.dart';
import 'package:kern/services/backup_service.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/vault_crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' show Database;

import 'bibliotheken.dart';
import 'fotokammer.dart';
import 'konten/kontodienst.dart';
import 'konten/tresorschluessel.dart';
import 'serverdaten_sicherung.dart';

/// Wie die Sicherung steht – für die Apps.
enum Sicherungsstufe {
  /// Kein Ziel eingestellt (`PV_SICHERUNG`).
  aus,

  /// Ziel da, aber noch keine Passphrase.
  nichtEingerichtet,

  /// Die Kennmarke fehlt am Ziel: nicht eingehängt, oder ein neues Ziel.
  zielFehlt,

  /// Der letzte Lauf ist gescheitert.
  fehler,

  /// Seit über 36 Stunden kein gelungener Lauf.
  veraltet,
  ok,
}

/// Sichert jede Nacht jede Bibliothek des Servers in [ziel] (Issue #125) –
/// verschlüsselt und im Format der App, also mit ihr wiederherstellbar.
///
/// **Nur, was am Ziel fehlt:** siehe `BackupService.performAutoBackup`.
/// Ein neues, leeres Ziel füllt sich von selbst.
///
/// **Nie auf die eigene Platte:** Ist das NAS nicht eingehängt, ist [ziel]
/// ein leerer Ordner auf dem Server – eine Sicherung dorthin füllte still
/// dessen Platte und wäre beim Ausfall des Servers mit verloren. Gesichert
/// wird deshalb nur, wenn dort die Kennmarke liegt, die beim Einrichten
/// entsteht ([markeName]). Für ein neues Ziel legt [zielNeu] sie neu an.
///
/// **Schlüssel:** Die Passphrase verpackt einen zufälligen Hauptschlüssel
/// (Argon2id, wie in der App). Verpackt liegt er in jeder Bibliothek und
/// damit in jeder Sicherung – mit der Passphrase lässt sie sich überall
/// öffnen. Damit der Server nachts ohne Passphrase sichern kann, liegt er
/// zusätzlich mit dem Schlüssel des Servers verschlüsselt im Datenordner,
/// wie die TOTP-Geheimnisse.
///
/// **Serverdaten (#533):** Mit [serverdatenbank] und [tresorDatei] sichert
/// jeder Lauf auch `server.sqlite` und `server.schluessel`, siehe
/// [Serverdatensicherung].
class Serversicherung {
  Serversicherung({
    required this.daten,
    required this.ziel,
    required this.tresor,
    required this.konten,
    required this.bibliotheken,
    this.um = (stunde: 3, minute: 30),
    this.nachDemLauf,
    this.serverdatenbank,
    this.tresorDatei,
    DateTime Function()? uhr,
    BackupService Function(AppDatabase db, StoragePaths pfade)? dienst,
  }) : _uhr = uhr ?? DateTime.now,
       _dienst = dienst ?? BackupService.new;

  final Directory daten;

  /// `null`: keine Sicherung eingestellt.
  final Directory? ziel;
  final Tresorschluessel tresor;
  final Kontodienst konten;
  final Bibliotheken bibliotheken;

  /// Wann sie täglich läuft (Ortszeit des Servers).
  final ({int stunde, int minute}) um;

  /// Wenn ein Lauf durch ist, auch ein gescheiterter: Was am Ziel liegt, ist
  /// in jedem Fall einwandfrei, nur vielleicht nicht vollständig.
  final Future<void> Function()? nachDemLauf;

  /// Die Serverdatenbank und die Datei des Serverschlüssels; ohne sie
  /// sichert der Lauf nur die Bibliotheken.
  final Database? serverdatenbank;
  final File? tresorDatei;
  final DateTime Function() _uhr;

  /// Wer eine Bibliothek sichert – in Tests ersetzbar.
  final BackupService Function(AppDatabase db, StoragePaths pfade) _dienst;

  static const markeName = 'PHOTOVAULT-SICHERUNGSZIEL.json';
  static const _veraltetNach = Duration(hours: 36);

  File get _schluesselDatei =>
      File(p.join(daten.path, 'sicherung-schluessel.json'));
  File get _standDatei => File(p.join(daten.path, 'sicherung-stand.json'));
  File? get _marke => ziel == null ? null : File(p.join(ziel!.path, markeName));

  bool get eingerichtet => _schluesselDatei.existsSync();
  bool get laeuft => _lauf != null;
  Future<void>? _lauf;
  Timer? _wecker;

  /// Legt den Schlüssel an und die Kennmarke am Ziel. Nur einmal: Eine
  /// neue Passphrase hiesse, dass ältere Sicherungen eine andere brauchen.
  Future<void> einrichten(String passphrase) async {
    final z = ziel;
    if (z == null) throw StateError('Kein Sicherungsziel eingestellt.');
    if (eingerichtet) {
      throw StateError('Die Sicherung ist schon eingerichtet.');
    }
    if (passphrase.length < passwortMindestlaenge) {
      throw ArgumentError(
        'Die Passphrase braucht mindestens $passwortMindestlaenge Zeichen.',
      );
    }
    if (!await z.exists()) {
      throw StateError('Das Sicherungsziel ${z.path} gibt es nicht.');
    }
    final w = await VaultCrypto.createMasterKey(passphrase);
    final roh = await w.masterKey.extractBytes();
    await _schreibe(_schluesselDatei, {
      'kdfSalt': base64.encode(w.kdfSalt),
      'nonce': base64.encode(w.nonce),
      'wrapped': base64.encode(w.wrapped),
      'server': await tresor.verschluessele(roh),
      'angelegt': _uhr().toUtc().toIso8601String(),
    });
    await _legeMarkeAn();
    protokoll('Sicherung eingerichtet, Ziel ${z.path}');
  }

  /// Ein neues (leeres) Ziel annehmen: neue Kennmarke. Was fehlt, kommt
  /// beim nächsten Lauf von selbst.
  Future<void> zielNeu() async {
    if (!eingerichtet) {
      throw StateError('Die Sicherung ist nicht eingerichtet.');
    }
    await _legeMarkeAn();
    protokoll('Sicherungsziel neu angenommen: ${ziel!.path}');
  }

  Future<void> _legeMarkeAn() async {
    final z = Random.secure();
    await _schreibe(_marke!, {
      'kennung': [
        for (var i = 0; i < 8; i++) z.nextInt(256).toRadixString(16),
      ].join(),
      'angelegt': _uhr().toUtc().toIso8601String(),
    });
  }

  bool get _markeDa => _marke?.existsSync() ?? false;

  Future<Map<String, Object?>> _lies(File f) async =>
      (jsonDecode(await f.readAsString()) as Map).cast<String, Object?>();

  Future<void> _schreibe(File f, Map<String, Object?> j) async {
    final teil = File('${f.path}.neu');
    await teil.writeAsString(jsonEncode(j), flush: true);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', teil.path]);
    }
    await teil.rename(f.path);
  }

  /// Der Stand für die Apps.
  Future<Map<String, Object?>> stand() async {
    final letzter = await _standDatei.exists()
        ? await _lies(_standDatei)
        : const <String, Object?>{};
    return {
      'stufe': (await stufe(letzter)).name,
      'ziel': ziel?.path,
      'eingerichtet': eingerichtet,
      'laeuft': laeuft,
      'um':
          '${um.stunde.toString().padLeft(2, '0')}:'
          '${um.minute.toString().padLeft(2, '0')}',
      // Ohne Ziel oder vor dem Einrichten sichert kein Lauf (#487) – ein
      // Termin stand trotzdem in der Weboberfläche.
      if (ziel != null && eingerichtet)
        'naechster': naechsterLauf().toUtc().toIso8601String(),
      ...letzter,
    };
  }

  Future<Sicherungsstufe> stufe([Map<String, Object?>? letzter]) async {
    if (ziel == null) return Sicherungsstufe.aus;
    if (!eingerichtet) return Sicherungsstufe.nichtEingerichtet;
    if (!_markeDa) return Sicherungsstufe.zielFehlt;
    final l =
        letzter ??
        (await _standDatei.exists() ? await _lies(_standDatei) : const {});
    if (l['ok'] == false) return Sicherungsstufe.fehler;
    // Seit dem letzten Erfolg – oder, vor dem ersten Lauf, seit dem
    // Einrichten: Eine Sicherung, die nie läuft, ist nicht „ok“.
    final seit =
        DateTime.tryParse('${l['letzterErfolg']}') ??
        DateTime.tryParse('${(await _lies(_schluesselDatei))['angelegt']}');
    if (seit == null || _uhr().difference(seit) > _veraltetNach) {
      return Sicherungsstufe.veraltet;
    }
    return Sicherungsstufe.ok;
  }

  DateTime naechsterLauf() {
    final jetzt = _uhr();
    var t = DateTime(jetzt.year, jetzt.month, jetzt.day, um.stunde, um.minute);
    if (!t.isAfter(jetzt)) t = t.add(const Duration(days: 1));
    return t;
  }

  void starte() {
    if (ziel == null) return;
    _plane();
  }

  void _plane() {
    _wecker?.cancel();
    _wecker = Timer(naechsterLauf().difference(_uhr()), () async {
      // Im Takt liefe ein Fehler in keine Anfrage, sondern beendete den
      // ganzen Server, und der nächste Lauf fiele aus.
      try {
        await jetzt();
      } catch (e) {
        protokoll('Sicherung des Servers gescheitert: $e');
      } finally {
        _plane();
      }
    });
  }

  void beende() => _wecker?.cancel();

  /// Wartet auf einen laufenden Lauf; ohne einen sofort fertig – für das
  /// Beenden des Servers (#534).
  Future<void> warteAufLauf() async {
    try {
      await _lauf;
    } catch (_) {
      // Der Lauf hat seinen Fehler schon in den Stand geschrieben.
    }
  }

  /// Sichert jetzt; läuft schon ein Lauf, wartet es auf diesen.
  Future<void> jetzt() => _lauf ??= _laufe().whenComplete(() => _lauf = null);

  Future<void> _laufe() async {
    if (ziel == null || !eingerichtet) return;
    final beginn = _uhr();
    final ergebnis = <Map<String, Object?>>[];
    String? fehler, hinweis, serverFehler;
    Map<String, Object?>? serverdaten;
    try {
      if (!_markeDa) {
        throw StateError(
          'Am Ziel ${ziel!.path} fehlt die Kennmarke – ist das NAS '
          'eingehängt? Für ein neues, leeres Ziel: „Ziel neu einrichten“.',
        );
      }
      final s = await _lies(_schluesselDatei);
      final schluessel = SecretKey(
        await tresor.entschluessele('${s['server']}'),
      );
      final verpackt = (
        kdfSalt: base64.decode('${s['kdfSalt']}'),
        nonce: base64.decode('${s['nonce']}'),
        wrapped: base64.decode('${s['wrapped']}'),
      );
      // Zuerst, weil schnell: Ohne die Konten nützen die Bibliotheken nach
      // einem Verlust des Datenordners nur halb.
      final sdb = serverdatenbank, td = tresorDatei;
      if (sdb != null && td != null) {
        try {
          final g = await Serverdatensicherung.sichere(
            datenbank: sdb,
            tresorDatei: td,
            ziel: ziel!,
            schluessel: schluessel,
            verpackt: verpackt,
            zwischen: Directory(p.join(daten.path, 'tmp')),
            jetzt: _uhr(),
          );
          serverdaten = {
            'stand': g.name,
            'konten': g.konten,
            'schema': g.schema,
          };
        } catch (e) {
          protokoll('Sicherung der Serverdaten gescheitert: $e');
          serverFehler = 'Serverdaten nicht gesichert: $e';
        }
      }
      // Jedes Konto für sich (#404): Ein Ziel, das sich für ein Konto nicht
      // beschreiben lässt, oder eine Bibliothek, die sich nicht öffnen
      // lässt, hielt vorher die übrigen Konten auf – der Lauf brach beim
      // ersten Fehler ab, und der Fehler nannte nur einen Pfad.
      final kontofehler = <String>[];
      for (final k in konten.alle()) {
        try {
          final b = (await bibliotheken.fuer(k.id)).bibliothek;
          await _verpackterSchluesselIn(b.db, verpackt);
          // Die Fotokammer gehört nicht zur Bibliothek, liegt aber oft nur
          // hier: Die Karte ist womöglich schon formatiert (#341).
          // Die Kammer vor der Bibliotheksprobe reparieren. Die Probe
          // liest ihre Angaben und kann so die gerade reparierte Kopie sehen.
          final kammer =
              await FotokammerSicherung.sichere(
                kammer: Fotokammer(b).ordner,
                sicherung: Directory(
                  p.join(
                    ziel!.path,
                    ordnerFuer(k),
                    BackupService.autoBackupFolderName,
                  ),
                ),
                schluessel: schluessel,
                jetzt: _uhr(),
              ).onError<Object>((e, _) {
                // Eine nicht lesbare Kammer soll die Bibliothek weiter sichern.
                protokoll('Sicherung der Fotokammer von ${k.name}: $e');
                fehler ??= 'Fotokammer von „${k.name}“ nicht gesichert';
                return const KammerSicherungsbilanz(
                  eintraege: 0,
                  neu: 0,
                  geprueft: 0,
                  gescheitert: 1,
                  entfernt: 0,
                );
              });
          final dienst = _dienst(b.db, b.pfade);
          var gesamt = 0, fehlgeschlagen = 0;
          BackupProbeErgebnis? probe;
          await for (final f in dienst.performAutoBackup(
            p.join(ziel!.path, ordnerFuer(k)),
            schluessel,
            markieren: false,
          )) {
            gesamt = f.total;
            fehlgeschlagen += f.fehlgeschlagen ?? 0;
            fehlgeschlagen += f.zusatzdateienOffen ?? 0;
            probe = f.wiederherstellungsprobe ?? probe;
          }
          fehlgeschlagen += kammer.gescheitert;
          // Passt kein Original ins Prüfbudget der Probe (128 MB), wurde
          // nichts geprüft und nichts ist gescheitert: Der Lauf gilt als
          // gelungen, mit Hinweis – wie das automatische Backup am Rechner
          // (SIC-057). Vorher scheiterte hier jeder Lauf einer Bibliothek
          // nur aus grossen Videos, und die Apps meldeten
          // „pv_probe_unlesbar“.
          final uebersprungen = probe?.uebersprungen ?? false;
          if (fehlgeschlagen == 0 &&
              (probe?.erfolgreich == true || uebersprungen)) {
            await b.db.setLastAutoBackupAt(_uhr());
          }
          ergebnis.add({
            'konto': k.name,
            'dateien': gesamt,
            'neu': dienst.letzterLaufNeu,
            'kammer': kammer.eintraege,
            'kammerNeu': kammer.neu,
            'kammerGeprueft': kammer.geprueft,
            'kammerFehler': kammer.gescheitert,
            'fehlgeschlagen': fehlgeschlagen,
            'wiederherstellungsprobe': probe?.alsJson(),
          });
          if (uebersprungen) {
            hinweis ??= 'pv_probe_stichprobe_zu_gross';
          } else if (probe != null && !probe.erfolgreich) {
            fehler ??= 'pv_probe_unlesbar';
          }
          if (fehlgeschlagen > 0) {
            fehler ??=
                '$fehlgeschlagen Dateien von „${k.name}“ nicht gesichert';
          }
        } catch (e) {
          protokoll('Sicherung von ${k.name} gescheitert: $e');
          kontofehler.add('„${k.name}“: $e');
        }
      }
      if (kontofehler.isNotEmpty) fehler = kontofehler.join('; ');
      if (serverFehler != null) {
        fehler = fehler == null ? serverFehler : '$fehler; $serverFehler';
      }
    } on StateError catch (e) {
      // Der Satz selbst, ohne „Bad state:“ davor – die Weboberfläche zeigt
      // ihn so, wie er hier steht.
      fehler = e.message;
    } catch (e) {
      fehler = '$e';
    }
    final vorher = await _standDatei.exists()
        ? await _lies(_standDatei)
        : const <String, Object?>{};
    final ende = _uhr();
    await _schreibe(_standDatei, {
      'beginn': beginn.toUtc().toIso8601String(),
      'ende': ende.toUtc().toIso8601String(),
      'ok': fehler == null,
      'fehler': ?fehler,
      // Gelungen, aber mit etwas, das ein Verwalter wissen sollte – als
      // Code, die Apps und die Weboberfläche sagen es in ihrer Sprache.
      'hinweis': ?hinweis,
      'konten': ergebnis,
      'serverdaten': ?serverdaten,
      'letzterErfolg': fehler == null
          ? ende.toUtc().toIso8601String()
          : vorher['letzterErfolg'],
    });
    final neu = ergebnis.fold<int>(0, (n, e) => n + (e['neu']! as int));
    protokoll(
      fehler == null
          ? 'Sicherung fertig nach ${ende.difference(beginn).inSeconds} s: '
                '$neu neue Dateien'
                '${hinweis == null ? '' : ' (Stichprobe übersprungen: kein '
                          'Original passt ins Prüfbudget)'}'
          : 'Sicherung gescheitert: $fehler',
    );
    final danach = nachDemLauf;
    if (danach != null) {
      // Nicht abwarten: Der erste Lauf ausser Haus darf Tage dauern.
      unawaited(
        danach().catchError(
          (Object e) => protokoll('Sicherung ausser Haus gescheitert: $e'),
        ),
      );
    }
  }

  /// Der verpackte Schlüssel gehört in die Bibliothek – von dort schreibt
  /// die Sicherung ihn als `vault.key` ins Ziel.
  Future<void> _verpackterSchluesselIn(
    AppDatabase db,
    ({Uint8List kdfSalt, Uint8List nonce, Uint8List wrapped}) v,
  ) async {
    final zeile = await db.backupSettingsRow();
    bool gleich(Uint8List? a, Uint8List b) =>
        a != null &&
        a.length == b.length &&
        base64.encode(a) == base64.encode(b);
    if (gleich(zeile?.kdfSalt, v.kdfSalt) &&
        gleich(zeile?.wrappedMasterKeyNonce, v.nonce) &&
        gleich(zeile?.wrappedMasterKey, v.wrapped)) {
      return;
    }
    await db.saveBackupKey(
      kdfSalt: v.kdfSalt,
      nonce: v.nonce,
      wrapped: v.wrapped,
    );
  }

  /// Ein Ordner je Konto: lesbar, und eindeutig, falls ein Name nach dem
  /// Entfernen eines Kontos wieder vergeben wird.
  static String ordnerFuer(Konto k) => '${k.name}_${k.id.substring(0, 8)}';
}
