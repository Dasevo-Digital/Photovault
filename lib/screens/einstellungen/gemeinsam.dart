import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import '../../services/backup_koordinator.dart';
import 'package:cryptography/cryptography.dart'
    show SecretBoxAuthenticationError;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';

import '../../l10n/app_localizations.dart';
import '../../services/aktualisierungspruefung.dart';
import '../../services/backup_service.dart';
import '../../services/backup_verification_service.dart';
import '../../services/geo_data_download_service.dart';
import '../../services/groessentext.dart';
import '../../services/vault_crypto.dart' show PassphraseFalsch;
import '../../services/library_location.dart';
import '../../services/meldungsdienst.dart';
import '../../services/serversperre.dart';
import 'package:kern/services/model_catalog.dart';
import 'package:kern/services/model_download_service.dart';
import '../../state/library_state.dart';
import 'einstellungsstand.dart';

// Was mehrere Gruppen der Einstellungen brauchen.

/// Datum in der Schreibweise der aktiven Sprache – 17.08.2026 gegen
/// 8/17/2026. Vorher stand hier `${d}.${m}.${y}` von Hand zusammengesetzt,
/// was in jeder Sprache deutsch aussah.
String datumText(BuildContext context, DateTime zeitpunkt) => DateFormat.yMd(
  Localizations.localeOf(context).toString(),
).format(zeitpunkt);

String datumZeitText(BuildContext context, DateTime zeitpunkt) =>
    datumZeitTextIn(Localizations.localeOf(context).toString(), zeitpunkt);

/// [datumZeitText] für Stellen ohne Kontext – etwa im Rückruf eines
/// Stroms, der später läuft als der Aufbau ([AppTexte.localeName]).
String datumZeitTextIn(String sprache, DateTime zeitpunkt) =>
    '${DateFormat.yMd(sprache).format(zeitpunkt)} – '
    '${DateFormat.Hm(sprache).format(zeitpunkt)}';

/// Übersetzt die Fehler der beiden Download-Dienste.
///
/// Sie melden nur die Bestandteile (siehe [ModellDownloadFehler]); alles
/// andere geht unverändert durch, damit ein unerwarteter Fehler nicht
/// stillschweigend zu einer leeren Meldung wird.
String fehlertext(BuildContext context, Object fehler) =>
    fehlertextMit(AppTexte.of(context), fehler);

/// [fehlertext] für Stellen ohne Kontext – etwa nach einem Lauf, der die
/// Seite überdauert hat.
String fehlertextMit(AppTexte t, Object fehler) {
  if (istServersperre(fehler)) return t.nurOhneServer;
  return switch (fehler) {
    BackupBrauchtPassphrase() => t.backupPassphraseNoetig,
    BackupLaeuftBereits() => t.backupLaeuftBereits,
    BackupProbeFandSchaden(:final namen) => t.backupProbeBeschaedigt(namen),
    WiederherstellungUnvollstaendig(:final ergebnis) =>
      t.backupRestoreUnvollstaendig(
        ergebnis.importiert,
        ergebnis.vorhanden,
        ergebnis.fehlend,
        ergebnis.gescheitert + ergebnis.probleme.length,
      ),
    BackupPruefungBrauchtPassphrase() => t.backupPassphraseNoetig,
    BackupOrdnerFehlt() => t.backupOrdnerFehlt,
    BackupManifestFehler(problem: Manifestproblem.fehlt) =>
      t.backupManifestFehlt,
    BackupManifestFehler(problem: Manifestproblem.unlesbar) =>
      t.backupManifestUnlesbar,
    BackupManifestFehler(problem: Manifestproblem.leer) => t.backupManifestLeer,
    PassphraseFalsch() => t.passphraseFalsch,
    // Nach einer richtigen Passphrase: eine Datei, die sich mit dem
    // Schlüssel nicht öffnen lässt.
    SecretBoxAuthenticationError() => t.entschluesselnFehlgeschlagen,
    AktualisierungsFehler(
      problem: Aktualisierungsproblem.keineVeroeffentlichungen,
    ) =>
      t.aktualisierungKeineVeroeffentlichungen,
    AktualisierungsFehler(problem: Aktualisierungsproblem.keineVersion) =>
      t.aktualisierungKeineVersion,
    ModellDownloadFehler(
      :final datei,
      erhalten: final erhalten?,
      erwartet: final erwartet?,
    ) =>
      t.downloadPruefsummeFehler(datei, erhalten, erwartet),
    ModellDownloadFehler(:final datei, :final ursache) =>
      t.downloadFehlgeschlagen(datei, ursache ?? ''),
    GeoDownloadFehler(:final datei, groessengrenze: final grenze?) =>
      t.downloadZuGross(datei, grenze),
    GeoDownloadFehler(:final datei, ursache: null, beimEntpacken: true) =>
      t.downloadNichtImZip(datei),
    GeoDownloadFehler(:final datei, :final ursache, beimEntpacken: true) =>
      t.downloadEntpackenFehler(datei, ursache ?? ''),
    GeoDownloadFehler(:final datei, :final ursache) => t.downloadFehlgeschlagen(
      datei,
      ursache ?? '',
    ),
    // Verlegen und Zurücksetzen nennen den gewählten Ordner statt einer
    // Datei tief in der Ablage samt Rohtext des Systems (#490).
    BibliotheksVerschiebefehler(
      :final ziel,
      problem: Verschiebeproblem.zugriff,
    ) =>
      t.einstVerschiebenKeinZugriff(ziel),
    BibliotheksVerschiebefehler(
      :final ziel,
      problem: Verschiebeproblem.platz,
    ) =>
      t.einstVerschiebenKeinPlatz(ziel),
    BibliotheksVerschiebefehler(:final ziel, :final grund) =>
      t.einstVerschiebenKopieFehler(
        ziel,
        grund == null || grund.isEmpty
            ? t.einstVerschiebenDateiUnvollstaendig
            : grund,
      ),
    VerschiebenVerhindert(:final hindernis) => hindernistext(t, hindernis),
    TokenablageFehler() => t.serverTokenSpeichernFehler,
    // Der Server sagt den Grund als `{"fehler": …}`; roh stand sonst das
    // JSON da bzw. „KeineVerbindung(ClientException …)“ (SIC-132, SIC-137).
    KeineVerbindung() => t.serverGeradeNichtErreichbar,
    AbzugOhnePlatz() => t.serverAbzugOhnePlatz,
    final Serverfehler f => grundAus(f) ?? t.serverFehler,
    _ => '$fehler',
  };
}

/// Warum [hindernis] gegen einen Ordner als neuen Speicherort spricht.
String hindernistext(AppTexte t, Verschiebehindernis hindernis) =>
    switch (hindernis) {
      Verschiebehindernis.inDerBibliothek => t.einstSpeicherortInBibliothek,
      Verschiebehindernis.belegt => t.einstSpeicherortBelegt,
    };

/// Die Modelle, die zur eingestellten Oberflächensprache passen –
/// siehe [ModelCatalog.fuerSprache].
List<ModelCatalogEntry> modelleFuerSprache(
  BuildContext context,
  LibraryState library,
) => ModelCatalog.fuerSprache(
  Localizations.localeOf(context).languageCode,
  istInstalliert: library.isModelInstalled,
);

/// Ein Blatt mit dem Fortschritt eines Laufs (Modell laden, Ortsverzeichnis
/// laden, Modelle prüfen), das der Lauf über [setze] füttert und am Ende
/// mit [schliesse] wieder abräumt.
///
/// **Warum nicht das `setState` eines StatefulBuilder.** Das Blatt liegt im
/// Navigator des Arbeitsbereichs, und jeder Klick in die Seitenleiste
/// räumt diesen Navigator ab. Das nächste `setState` auf dem entsorgten
/// Builder warf dann mitten in die Schleife des Laufs: Das Laden lief im
/// Hintergrund zu Ende, aber `reloadModels` bzw. `reloadGeoData` kam nie,
/// und die App hielt das Modell bis zum Neustart für fehlend. Ein Wert,
/// auf den das Blatt hört, kann der Lauf dagegen setzen, ob das Blatt
/// noch steht oder nicht.
///
/// [schliesse] nimmt nur das eigene Blatt weg. Ist es schon zu, bleibt der
/// Navigator, wie er ist – ein blindes `pop` träfe die Seite darunter.
class Fortschrittsblatt<T> {
  Fortschrittsblatt.zeige(
    this._kontext,
    T anfang,
    Widget Function(BuildContext kontext, T wert) inhalt,
  ) : _wert = ValueNotifier<T>(anfang) {
    showModalBottomSheet<void>(
      context: _kontext,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => ValueListenableBuilder<T>(
        valueListenable: _wert,
        builder: (kontext, wert, _) => inhalt(kontext, wert),
      ),
    ).whenComplete(() => _offen = false);
  }

  final BuildContext _kontext;

  // Bewusst nie entsorgt: Das Blatt hört beim Ausblenden noch zu, und ein
  // entsorgter Notifier wirft dann („used after being disposed“).
  final ValueNotifier<T> _wert;
  var _offen = true;

  /// Ob das Blatt noch steht.
  bool get offen => _offen;

  void setze(T wert) => _wert.value = wert;

  void schliesse() {
    if (_offen && _kontext.mounted) Navigator.of(_kontext).pop();
    _offen = false;
  }
}

/// Gemeinsamer Ablauf für Verlegen/Zurücksetzen/Reset: Ladeanzeige → Aktion
/// ausführen (schließt dabei die DB-Verbindung) → bei Erfolg zum Neustart
/// auffordern und die App schließen, bei Fehler die bisherigen Daten
/// unangetastet lassen (siehe [LibraryLocation]) und den Fehler anzeigen.
Future<void> verlegeBibliothek(
  Einstellungsstand stand, {
  required String loadingText,
  required Future<void> Function() action,
  ValueListenable<BibliotheksVerschiebefortschritt?>? progress,
  // Kein Vorgabewert im Kopf: Ein übersetzter Text braucht den Kontext,
  // den es dort noch nicht gibt. null heisst „der übliche Text".
  String? restartMessage,
  String? errorPrefix,
}) async {
  final context = stand.kontext;
  restartMessage ??= AppTexte.of(context).einstSpeicherortGeaendert;
  errorPrefix ??= AppTexte.of(context).einstVerschiebenFehlgeschlagen;
  // Als eigene Route statt über showDialog: Beim Scheitern wartet der
  // Ablauf, bis das Fenster wirklich weg ist (siehe unten).
  final navigator = Navigator.of(context, rootNavigator: true);
  final ladeanzeige = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (context) {
      Widget inhalt(BibliotheksVerschiebefortschritt? wert) => Semantics(
        label: loadingText,
        value: wert?.anteil == null
            ? null
            : '${(wert!.anteil! * 100).round()} %',
        child: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(loadingText),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: wert?.anteil),
              if (wert != null) ...[
                const SizedBox(height: 10),
                Text(
                  AppTexte.of(context).einstSpeicherortFortschritt(
                    groessentext(wert.kopierteBytes),
                    groessentext(wert.gesamtBytes),
                    wert.kopierteDateien,
                    wert.gesamtDateien,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      );

      return AlertDialog(
        content: progress == null
            ? inhalt(null)
            : ValueListenableBuilder<BibliotheksVerschiebefortschritt?>(
                valueListenable: progress,
                builder: (context, wert, _) => inhalt(wert),
              ),
      );
    },
  );
  unawaited(navigator.push(ladeanzeige));
  // Obenauf mit dem üblichen Ausblenden, sonst genau dieses Fenster.
  void ladeanzeigeSchliessen() => ladeanzeige.isCurrent
      ? navigator.pop()
      : navigator.removeRoute(ladeanzeige);

  Future<void> neustart(String text) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(AppTexte.of(context).einstNeustartTitel),
      content: Text(text),
      actions: [
        FilledButton(
          onPressed: () => exit(0),
          child: Text(AppTexte.of(context).allgSchliessen),
        ),
      ],
    ),
  );

  try {
    await action();
    if (!context.mounted) return;
    // Das Fenster liegt auf dem Wurzel-Navigator; der nächste Navigator
    // über [context] wäre der des Arbeitsbereichs (#406).
    ladeanzeigeSchliessen();
    await neustart(restartMessage);
  } catch (e) {
    if (!context.mounted) return;
    ladeanzeigeSchliessen();
    melde.fehler('$errorPrefix: ${fehlertext(context, e)}');
    // Erst zurückkehren, wenn das Fenster abgebaut ist: Der Aufrufer
    // entsorgt danach [progress], und ein Fenster, das im Ausblenden noch
    // mit dem Notifier baut, warf „A ValueNotifier … was used after being
    // disposed“.
    await ladeanzeige.completed;
    // War die Datenbank schon zu, als es scheiterte, geht bis zum Neustart
    // nichts mehr – das muss die App sagen, statt mit einer Fehlermeldung
    // unbedienbar weiterzulaufen (GRU-101).
    if (stand.library.datenbankGeschlossen && context.mounted) {
      await neustart(AppTexte.of(context).einstNeustartNachFehler);
    }
  }
}
