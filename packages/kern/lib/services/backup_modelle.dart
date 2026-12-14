/// Geworfen, wenn ein verschlüsseltes Backup ohne Passphrase geöffnet werden
/// soll – der Aufrufer zeigt seinen eigenen, übersetzten Hinweis.
class BackupBrauchtPassphrase implements Exception {
  const BackupBrauchtPassphrase();
}

/// Ein unveränderlicher Datenbankstand eines automatischen Backups.
///
/// Die verschlüsselten Originale bleiben im gemeinsamen Datenbestand des
/// Backups liegen. Eine Generation enthält deshalb nur den zugehörigen,
/// verschlüsselten Datenbank-Schnappschuss.
class BackupGeneration {
  const BackupGeneration({
    required this.id,
    required this.createdAt,
    required this.snapshotPath,
  });

  final String id;
  final DateTime createdAt;
  final String snapshotPath;
}

class BackupProgress {
  final int done;
  final int total;
  final String? currentFile;

  /// Wie viele Dateien beim nächsten Lauf folgen, weil die Mengenbegrenzung
  /// gegriffen hat – sonst null.
  ///
  /// Als Zahl statt als fertigem Satz: Der Dienst kennt keine
  /// Oberflächensprache, und der Satz stünde sonst in `currentFile`, wo
  /// eigentlich ein Dateiname erwartet wird.
  final int? grenzeOffen;

  /// Wie viele Bytes dieser [grenzeOffen] Dateien noch fehlen.
  final int? grenzeOffenBytes;
  final int? zusatzdateienOffen;
  final int? zusatzdateienBytes;

  /// Wie viel von [gesamtBytes] schon im Ziel liegt (#303) – nur beim
  /// automatischen Backup, sonst null.
  final int? gesichertBytes;
  final int? gesamtBytes;

  /// Wie viele Dateien in diesem Lauf nicht gesichert werden konnten –
  /// sonst null.
  ///
  /// Auch das eine Zahl statt eines Satzes, aus demselben Grund wie
  /// [grenzeOffen]. Sie muss sichtbar werden: Eine Sicherung, die einzelne
  /// Dateien auslässt, darf nicht wie eine vollständige aussehen.
  final int? fehlgeschlagen;

  /// Wie viele Zeilen aus dem Datenbank-Schnappschuss übernommen wurden –
  /// Personen, Gesichter, Verwandtschaften, Reisen, Aktivitäten und alles
  /// Weitere, was in keiner Datei-Beilage steht. `null`, wenn die Sicherung
  /// keinen Schnappschuss enthielt (eine von Hand angestossene tut das
  /// nicht) oder er sich nicht lesen liess.
  final int? uebernommeneZeilen;

  /// Wahr, solange die Wiederherstellung die Gesichtsausschnitte neu
  /// zeichnet. Das ist eine eigene Stufe mit eigener Zählung – ohne diesen
  /// Hinweis sähe es aus, als finge der Lauf von vorne an.
  final bool ausschnitteNeu;

  final BackupProbeErgebnis? wiederherstellungsprobe;
  final RestoreErgebnis? wiederherstellung;

  /// Was das automatische Backup gerade tut (#615) – sonst null. Die
  /// Zähler allein sagten nur, wie viel aussteht: Während Datenbank,
  /// Dateiliste oder Probe liefen, stand die Anzeige still, und bei einem
  /// grossen Video sah man die vorige Datei.
  final Sicherungsschritt? schritt;

  /// Grösse der Datei in [currentFile], solange sie geholt oder
  /// geschrieben wird.
  final int? dateiBytes;

  BackupProgress(
    this.done,
    this.total, {
    this.currentFile,
    this.grenzeOffen,
    this.grenzeOffenBytes,
    this.zusatzdateienOffen,
    this.zusatzdateienBytes,
    this.gesichertBytes,
    this.gesamtBytes,
    this.fehlgeschlagen,
    this.uebernommeneZeilen,
    this.ausschnitteNeu = false,
    this.wiederherstellungsprobe,
    this.wiederherstellung,
    this.schritt,
    this.dateiBytes,
  });
}

/// Die Schritte des automatischen Backups, in ihrer Reihenfolge (#615).
enum Sicherungsschritt {
  /// Schnappschuss der Datenbank und die Variantendateien verschlüsselt
  /// ablegen.
  datenbank,

  /// Je Original nachsehen, ob es heil im Ziel liegt.
  abgleichen,

  /// Ein Original für die Sicherung vom Server holen (verbundener Rechner).
  holen,

  /// Ein Original verschlüsseln und ins Ziel schreiben.
  speichern,

  /// Stand und verschlüsselte Dateiliste schreiben.
  dateiliste,

  /// Die Wiederherstellungsprobe: eine Stichprobe entschlüsseln und prüfen.
  probe,
}

/// Wie viel des automatischen Backups im Ziel liegt und wie viel noch
/// aussteht (#303) – gezählt werden Originale, ohne Gesperrtes und
/// Papierkorb.
///
/// Gehört wie [BackupProbeErgebnis] zum Sicherungsziel und enthält ebenso
/// weder Dateinamen noch Prüfsummen.
class Sicherungsstand {
  const Sicherungsstand({
    required this.am,
    required this.gesichert,
    required this.gesichertBytes,
    required this.offen,
    required this.offenBytes,
  });

  factory Sicherungsstand.ausJson(Map<String, dynamic> j) => Sicherungsstand(
    am: DateTime.parse(j['am'] as String),
    gesichert: j['gesichert'] as int,
    gesichertBytes: j['gesichertBytes'] as int,
    offen: j['offen'] as int,
    offenBytes: j['offenBytes'] as int,
  );

  final DateTime am;
  final int gesichert;
  final int gesichertBytes;
  final int offen;
  final int offenBytes;

  int get gesamt => gesichert + offen;
  int get gesamtBytes => gesichertBytes + offenBytes;
  bool get vollstaendig => offen == 0;

  /// 0 bis 1, nach Bytes – eine Datei von 8 GB wiegt mehr als ein Foto.
  double get anteil => gesamtBytes == 0
      ? (gesamt == 0 ? 1 : gesichert / gesamt)
      : gesichertBytes / gesamtBytes;

  Map<String, Object?> alsJson() => {
    'am': am.toUtc().toIso8601String(),
    'gesichert': gesichert,
    'gesichertBytes': gesichertBytes,
    'offen': offen,
    'offenBytes': offenBytes,
  };
}

/// Der Nachweis gehört zum Sicherungsziel. Er enthält weder Dateinamen
/// noch Prüfsummen einzelner Fotos oder Schlüsselmaterial.
class BackupProbeErgebnis {
  const BackupProbeErgebnis({
    required this.am,
    required this.erfolgreich,
    required this.originale,
    required this.gesamt,
    required this.datenbank,
    this.letzterErfolg,
    this.fehler,
    this.position = 0,
    this.passphraseGeprueft,
    this.beschaedigt = const [],
  });

  final DateTime am;
  final bool erfolgreich;
  final int originale;
  final int gesamt;
  final bool datenbank;
  final DateTime? letzterErfolg;
  final String? fehler;
  final int position;
  final bool? passphraseGeprueft;

  /// Dateien der Stichprobe, die im Ziel beschädigt sind (#494): Prüfsumme
  /// der Aufnahme und ihr Name. Der nächste Lauf schreibt sie aus der
  /// Bibliothek neu (siehe [BackupService.performAutoBackup]). Vorher
  /// meldete die Probe den Schaden nur; die Größe stimmte, und die Datei
  /// blieb in jedem Lauf liegen.
  final List<({String pruefsumme, String name})> beschaedigt;

  /// Die Stichprobe fiel aus, weil kein Original ins Prüfbudget passt.
  ///
  /// Das ist kein Befund über die Sicherung: Geprüft wurde nichts, also
  /// ist auch nichts gescheitert. Ein automatisches Backup zählt dann als
  /// gelungen (SIC-057) – eine Bibliothek nur aus grossen Videos kam sonst
  /// nie zu einem „Letzten Lauf“. Ein Erfolg der Probe ist es trotzdem
  /// nicht; [erfolgreich] und [letzterErfolg] bleiben, wie sie sind.
  bool get uebersprungen =>
      !erfolgreich && fehler == 'pv_probe_stichprobe_zu_gross';

  Map<String, Object?> alsJson() => {
    'format': 1,
    'am': am.toUtc().toIso8601String(),
    'erfolgreich': erfolgreich,
    'originale': originale,
    'gesamt': gesamt,
    'datenbank': datenbank,
    'letzterErfolg': letzterErfolg?.toUtc().toIso8601String(),
    'fehler': fehler,
    'position': position,
    'passphraseGeprueft': passphraseGeprueft,
    if (beschaedigt.isNotEmpty)
      'beschaedigt': [
        for (final b in beschaedigt)
          {'pruefsumme': b.pruefsumme, 'name': b.name},
      ],
  };

  static BackupProbeErgebnis ausJson(Map<String, dynamic> j) {
    if (j['format'] != 1) throw const FormatException('pv_probe_format');
    return BackupProbeErgebnis(
      am: DateTime.parse(j['am'] as String),
      erfolgreich: j['erfolgreich'] as bool,
      originale: j['originale'] as int,
      gesamt: j['gesamt'] as int,
      datenbank: j['datenbank'] as bool,
      letzterErfolg: DateTime.tryParse('${j['letzterErfolg']}'),
      fehler: j['fehler'] as String?,
      position: j['position'] as int? ?? 0,
      passphraseGeprueft: j['passphraseGeprueft'] as bool?,
      beschaedigt: [
        for (final b in j['beschaedigt'] as List? ?? const [])
          if (b is Map &&
              b['pruefsumme'] is String &&
              RegExp(r'^[a-f0-9]{64}$').hasMatch(b['pruefsumme'] as String))
            (
              pruefsumme: b['pruefsumme'] as String,
              name: b['name'] is String ? b['name'] as String : '',
            ),
      ],
    );
  }
}

/// Ein Fehlercode ohne Dateinamen oder Schlüsselmaterial.
class RestoreProblem {
  const RestoreProblem(this.code);
  final String code;
}

/// Die Bilanz unterscheidet verarbeitete Dateien von tatsächlich importierten.
class RestoreErgebnis {
  RestoreErgebnis({
    required this.geplant,
    required this.importiert,
    required this.vorhanden,
    required this.fehlend,
    required this.gescheitert,
    required this.abgeschlossen,
    List<RestoreProblem> probleme = const [],
  }) : probleme = List.unmodifiable(probleme);
  final int geplant, importiert, vorhanden, fehlend, gescheitert;
  final bool abgeschlossen;
  final List<RestoreProblem> probleme;
  int get fehler => fehlend + gescheitert + probleme.length;
  bool get erfolgreich => abgeschlossen && fehler == 0;
}

class WiederherstellungUnvollstaendig implements Exception {
  const WiederherstellungUnvollstaendig(this.ergebnis);
  final RestoreErgebnis ergebnis;
}

/// Null als Dialogergebnis bleibt ausschließlich dem Abbruch vorbehalten.
class Wiederherstellungsauswahl {
  const Wiederherstellungsauswahl.aktuell() : generation = null;
  const Wiederherstellungsauswahl.generation(BackupGeneration punkt)
    : generation = punkt;
  final BackupGeneration? generation;
}
