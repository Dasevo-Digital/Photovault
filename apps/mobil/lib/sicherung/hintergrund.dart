import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:workmanager/workmanager.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'lauf.dart';
import 'netz.dart';
import 'photo_manager_rolle.dart';
import 'sofort.dart' show Sofortstand;
import 'stand.dart';
import 'tempo.dart';
import '../sprache.dart';

/// Die Sicherung, wenn die App nicht offen ist.
///
/// **Android:** eine periodische Aufgabe von WorkManager (alle 15 Minuten,
/// mit den Bedingungen WLAN und Laden aus den Einstellungen). Eine solche
/// Aufgabe darf rund zehn Minuten laufen. Geht die App mit offener Arbeit
/// in den Hintergrund, übernimmt eine einmalige Aufgabe als
/// Vordergrunddienst mit Benachrichtigung ([uebergib]) – so kommt auch die
/// erste grosse Sicherung durch.
///
/// **iOS:** eine Verarbeitungsaufgabe (`BGProcessingTask`). Wann sie läuft,
/// bestimmt das System – meist nachts am Ladekabel; sie darf dann Minuten
/// arbeiten und wird abgebrochen, wenn das Telefon gebraucht wird. Danach
/// plant sie sich neu.
///
/// Dazu kurze Auffrischungen (`BGAppRefreshTask`, [kurzaufgabe], #214):
/// Tagsüber lief die Sicherung sonst nur, solange die App offen war – neue
/// Fotos blieben bis zur Nacht oder zum nächsten Öffnen nur auf dem
/// Telefon. Eine Auffrischung darf rund 30 Sekunden arbeiten; iOS startet
/// sie über den Tag verteilt, frühestens alle 15 Minuten und umso öfter, je
/// öfter die App benutzt wird. Ein Lauf sichert, was in die Zeit passt; der
/// nächste macht dort weiter. Mit „Im Hintergrund nur beim Laden“ gibt es
/// sie nicht: Eine Auffrischung kennt keine Bedingung fürs Laden.
///
/// Beides ist für ein gerade aufgenommenes Foto zu selten. Dafür gibt es
/// zusätzlich [Sofortstand]: unter iOS eine Erweiterung, unter Android einen
/// Wächter auf neue Einträge (siehe `sofort.dart`).
///
/// Angefangene Uploads gehen beim nächsten Lauf an derselben Stelle weiter.
const sicherungsaufgabe = 'de.dasevo.photovault.sicherung';
const _uebergabe = 'de.dasevo.photovault.sicherung.weiter';

/// Die kurze Auffrischung unter iOS (siehe oben).
const kurzaufgabe = 'de.dasevo.photovault.sicherung.kurz';

/// Die Benachrichtigung des Vordergrunddiensts unter Android. Den Stand
/// darin zeigt `Sicherungsmeldung.kt` (#710); die Nummer steht dort auch.
const _benachrichtigung = 7100;

var _gestoppt = false;

@pragma('vm:entry-point')
void sicherungImHintergrund() {
  Workmanager().executeTask((aufgabe, daten) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    _gestoppt = false;
    // Android beendet eine Aufgabe nach zehn Minuten; vorher sauber
    // aufhören, damit der Stand geschrieben ist. iOS meldet das Ende
    // über onTaskStopped.
    final frist = DateTime.now().add(
      Platform.isAndroid
          ? const Duration(minutes: 9)
          // Eine Auffrischung hat rund 30 Sekunden; vorher aufhören, damit
          // der Stand geschrieben ist und iOS die App nicht drosselt.
          : aufgabe == kurzaufgabe
          ? const Duration(seconds: 25)
          : const Duration(minutes: 30),
    );
    try {
      await sichereImHintergrund(
        abbrechen: () => _gestoppt || DateTime.now().isAfter(frist),
        kurz: aufgabe == kurzaufgabe,
        meldung: Platform.isAndroid && daten?['uebergabe'] == true
            ? _meldeInBenachrichtigung()
            : null,
      );
    } catch (e) {
      debugPrint('Sicherung im Hintergrund: $e');
    }
    if (Platform.isIOS) await _planeIos();
    return true;
  }, onTaskStopped: (aufgabe, grund) async => _gestoppt = true);
}

/// Ein Lauf ohne Oberfläche. Tut nichts, wenn die Sicherung aus ist, das
/// Telefon abgemeldet ist oder das Netz nicht passt.
///
/// [kurz] ist die Auffrischung unter iOS mit rund 30 Sekunden (#437): Sie
/// prüft höchstens zwei Einträge auf einmal, lädt in kleinen Stücken hoch
/// (zwischen ihnen sieht sie auf die Frist) und nimmt nur Originale, die
/// schon auf dem Telefon liegen. Sonst stellte sie eine ganze Gruppe samt
/// Downloads aus iCloud bereit, ehe sie zum ersten Mal auf die Frist sah,
/// überzog sie, und iOS drosselte künftige Auffrischungen.
Future<Laufbericht?> sichereImHintergrund({
  required bool Function() abbrechen,
  bool kurz = false,
  void Function(Fortschritt)? meldung,
}) async {
  final ordner = await Sitzung.vorgabeOrdner();
  final v = await Verbindungsdatei.lies(ordner);
  if (v == null) return null;
  // Die Sprache aus den Einstellungen gilt auch für die Benachrichtigung
  // (#733); dieser Prozess kennt die App nicht.
  Sprachregel.gewaehlt = v.sprache;
  final stand = Sicherungsstand.oeffne(ordner);
  // Dieselbe Wahl wie in der App (#699): vor dem Lauf und bei jedem
  // Netzwechsel zuerst die Heimadresse.
  final heim = Heimnetz(v.heimadresse);
  final verbindung = Serververbindung(v.server, v.token, heimnetz: heim);
  Timer? netzwaechter;
  StreamSubscription<Object?>? wechsel;
  try {
    final e = stand.einstellungen;
    if (!e.an || !await netzPasst(e)) return null;
    // Ohne Activity kann photo_manager die Berechtigung nicht prüfen;
    // erteilt wurde sie in der App.
    await PhotoManager.setIgnorePermissionCheck(true);
    await heim.pruefe();
    final lauf = Sicherungslauf(
      rolle: PhotoManagerRolle(alben: e.alben),
      verbindung: verbindung,
      stand: stand,
      // Je Lauf ein eigener Name: Die Sperre lässt denselben Namen wieder
      // herein. Mit einem gemeinsamen liefen der Wächter und die periodische
      // Aufgabe gleichzeitig (#311), und der erste gab die Sperre des
      // anderen frei.
      wer: 'hintergrund-${DateTime.now().microsecondsSinceEpoch}',
      gruppe: kurz ? 2 : 20,
      stueck: kurz ? 4 * 1024 * 1024 : 32 * 1024 * 1024,
      nurLokal: kurz,
    );
    // Eine Aufgabe unter iOS kennt nur „irgendein Netz“: Das WLAN kann
    // unterwegs wegfallen, und dann ginge es über Mobilfunk weiter.
    var netzWeg = false;
    Future<void> pruefeNetz() async {
      if (!await netzPasst(e)) netzWeg = true;
    }

    netzwaechter = Timer.periodic(
      const Duration(seconds: 15),
      (_) => pruefeNetz(),
    );
    wechsel = beobachteNetz(netzwechselVomTelefon, () async {
      await pruefeNetz();
      if (!netzWeg) unawaited(heim.pruefe());
    });
    bool halt() => netzWeg || abbrechen();
    // Übergibt die App gerade (siehe [uebergib]), hält ihr Lauf die
    // Sperre noch, bis sein letztes Stück angekommen ist. Ein beendeter
    // Prozess hinterlässt sie für zwei Minuten; so lange wird gewartet.
    for (var versuch = 0; ; versuch++) {
      try {
        return await lauf.laufe(abbrechen: halt, meldung: meldung);
      } on Gesperrt {
        if (versuch >= 30 || halt()) return null;
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }
  } finally {
    netzwaechter?.cancel();
    kuendigeNetz(wechsel);
    verbindung.schliesse();
    heim.schliesse();
    stand.schliesse();
  }
}

/// Meldet jeden Wechsel des Netzes (#595). Die Wächter der Läufe fragten
/// nur alle 15 Sekunden; riss das WLAN ab, ging bis dahin noch ein Stück
/// von bis zu 32 MB über Mobilfunk – der Upload versucht es nach zwei
/// Sekunden erneut.
Stream<Object?> netzwechselVomTelefon() => Connectivity().onConnectivityChanged;

/// Hört auf [netzwechsel] und ruft bei jedem Wechsel [pruefe]. Fehlt das
/// Plugin (in Tests, in der Hintergrund-Engine), bleibt es beim
/// regelmässigen Nachsehen.
///
/// In einer eigenen Fehlerzone: Der Kanal des Plugins meldet sich erst
/// nach dem Abonnieren an und beim Kündigen ab, beides asynchron – ein
/// fehlendes Plugin fiele sonst als unbehandelter Fehler aus dem Lauf.
StreamSubscription<Object?>? beobachteNetz(
  Stream<Object?> Function() netzwechsel,
  Future<void> Function() pruefe,
) => runZonedGuarded(
  () =>
      netzwechsel().listen((_) => unawaited(pruefe()), onError: (Object _) {}),
  (_, _) {},
);

/// Ob gerade gesichert werden darf: mit „nur im WLAN“ nicht über das
/// Mobilfunknetz, auch nicht über den persönlichen Hotspot eines anderen
/// Telefons oder ein WLAN im Datensparmodus (#705). Beides hängt per WLAN
/// an; das System kennzeichnet es aber als teuer (siehe
/// [netzlageDesTelefons]). [netz] ist für Tests ersetzbar.
Future<bool> netzPasst(
  Sicherungseinstellungen e, {
  Future<Netzlage> Function() netz = netzlageDesTelefons,
}) async {
  final lage = await netz();
  if (lage == Netzlage.keins) return false;
  return !e.nurWlan || lage == Netzlage.frei;
}

/// Plant (oder streicht) die Aufgabe nach [e].
Future<void> planeSicherung(Sicherungseinstellungen e) async {
  if (!e.an) {
    await Workmanager().cancelByUniqueName(sicherungsaufgabe);
    await Workmanager().cancelByUniqueName(_uebergabe);
    if (Platform.isIOS) await Workmanager().cancelByUniqueName(kurzaufgabe);
    return;
  }
  if (Platform.isAndroid) {
    await Workmanager().registerPeriodicTask(
      sicherungsaufgabe,
      sicherungsaufgabe,
      frequency: const Duration(minutes: 15),
      constraints: _bedingungen(e),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  } else if (Platform.isIOS) {
    await _planeIos(e);
  }
}

Constraints _bedingungen(Sicherungseinstellungen e) => Constraints(
  networkType: e.nurWlan ? NetworkType.unmetered : NetworkType.connected,
  requiresCharging: e.nurBeimLaden,
  requiresBatteryNotLow: true,
);

Future<void> _planeIos([Sicherungseinstellungen? e]) async {
  e ??= await _einstellungen();
  if (e == null || !e.an) return;
  await Workmanager().registerProcessingTask(
    sicherungsaufgabe,
    sicherungsaufgabe,
    constraints: Constraints(
      networkType: NetworkType.connected,
      requiresCharging: e.nurBeimLaden,
    ),
  );
  if (e.nurBeimLaden) {
    await Workmanager().cancelByUniqueName(kurzaufgabe);
  } else {
    await Workmanager().registerPeriodicTask(
      kurzaufgabe,
      kurzaufgabe,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }
}

Future<Sicherungseinstellungen?> _einstellungen() async {
  final stand = Sicherungsstand.oeffne(await Sitzung.vorgabeOrdner());
  try {
    return stand.einstellungen;
  } finally {
    stand.schliesse();
  }
}

/// Android: Die App geht mit offener Arbeit in den Hintergrund – eine
/// einmalige Aufgabe als Vordergrunddienst macht weiter.
Future<void> uebergib(Sicherungseinstellungen e) async {
  if (!Platform.isAndroid || !e.an) return;
  final t = lookupAppTexte(telefonsprache());
  await Workmanager().registerOneOffTask(
    _uebergabe,
    sicherungsaufgabe,
    constraints: _bedingungen(e),
    existingWorkPolicy: ExistingWorkPolicy.keep,
    // Daran erkennt die Aufgabe, dass sie ihren Stand in der
    // Benachrichtigung zeigt (#710).
    inputData: const {'uebergabe': true},
    foregroundServiceConfig: ForegroundServiceConfig(
      notificationTitle: t.sicherungBenachrichtigungTitel,
      notificationText: t.sicherungBenachrichtigungText,
      notificationChannelId: 'sicherung',
      notificationChannelName: t.sicherungKanal,
      notificationId: _benachrichtigung,
      foregroundServiceType: ForegroundServiceType.dataSync,
    ),
  );
}

/// Reicht den Stand des Laufs an die Benachrichtigung (#710): über den
/// Fortschritt von WorkManager, den `Sicherungsmeldung.kt` liest. Höchstens
/// alle zwei Sekunden – jede Meldung schreibt in die Datenbank von
/// WorkManager.
void Function(Fortschritt) _meldeInBenachrichtigung() {
  var zuletzt = DateTime.fromMillisecondsSinceEpoch(0);
  return (f) {
    final jetzt = DateTime.now();
    if (jetzt.difference(zuletzt) < const Duration(seconds: 2)) return;
    zuletzt = jetzt;
    // Erst hier: Die Wahl der Sprache liest der Lauf aus der
    // Verbindungsdatei (#733).
    final sprache = telefonsprache();
    final t = lookupAppTexte(sprache);
    unawaited(
      Workmanager()
          .reportProgress(benachrichtigungsstand(t, f, sprache.languageCode))
          .catchError((Object _) {}),
    );
  };
}

/// Was die Benachrichtigung zeigt: oben der Gesamtstand, darunter die
/// Datei mit Prozent und Geschwindigkeit, und als Balken die Datei
/// (`prozent`, -1 ohne Datei). Unter iOS dasselbe in der Anzeige des
/// Systems (`Weiterlaufen`, #707).
Map<String, Object> benachrichtigungsstand(
  AppTexte t,
  Fortschritt f,
  String sprache,
) {
  final datei = f.datei, anteil = f.anteil, tempo = f.tempo;
  return {
    'titel': t.sicherungStand(f.sicher, f.gesamt),
    'text': datei == null
        ? t.sicherungBenachrichtigungText
        : [
            t.sicherungLaedt(datei),
            if (anteil != null)
              NumberFormat.percentPattern(sprache).format(anteil),
            if (tempo != null) tempoText(tempo, sprache),
          ].join(' · '),
    'prozent': anteil == null ? -1 : (anteil * 100).floor(),
  };
}

/// Die Sprache für Texte ohne Oberfläche (Benachrichtigungen, Anzeigen des
/// Systems): nach derselben Regel wie die App (#733, [Sprachregel]) – die
/// Wahl aus den Einstellungen, sonst die erste Sprache des Telefons, die
/// die App kann, sonst Englisch. Vorher nur die erste und sonst Deutsch.
Locale telefonsprache() => Sprachregel.aktuell;

/// Beendet, was [beobachteNetz] begann. Auch das Abmelden beim Plugin kann
/// scheitern, wenn es fehlt – das ist dann kein Fehler des Laufs. Das
/// Plugin meldet sich asynchron ab, und der Fehler käme nicht über das
/// Future von `cancel` zurück; daher wieder eine eigene Fehlerzone.
void kuendigeNetz(StreamSubscription<Object?>? abo) {
  if (abo == null) return;
  runZonedGuarded(() => unawaited(abo.cancel()), (_, _) {});
}
