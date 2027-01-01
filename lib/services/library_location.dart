import 'dart:convert';
import 'dart:io';

import 'package:kern/services/kalenderquellen.dart' show Kalenderablage;
import 'package:kern/db/umstufungskopie.dart' show Umstufungskopie;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'platform/folder_access.dart';

export 'platform/folder_access.dart' show PickedFolder;

/// Warum ein Ordner als neuer Speicherort nicht taugt.
enum Verschiebehindernis {
  /// Er liegt in der Bibliothek selbst. Das Löschen der Originale nach dem
  /// Kopieren nähme die Kopie gleich mit.
  inDerBibliothek,

  /// Dort liegt schon eine Bibliothek; sie würde überschrieben.
  belegt,
}

/// Gegen den neuen Ort spricht [hindernis]; es wurde nichts angefasst.
///
/// Die Einstellungen prüfen das vorher selbst. Füllte sich das Ziel
/// danach noch, stand bis #490 „Bad state: pv_verschieben_belegt“ da.
class VerschiebenVerhindert implements Exception {
  const VerschiebenVerhindert(this.hindernis);
  final Verschiebehindernis hindernis;

  @override
  String toString() => 'VerschiebenVerhindert(${hindernis.name})';
}

/// Woran das Kopieren der Bibliothek an den neuen Ort scheiterte.
enum Verschiebeproblem {
  /// Das System lässt dort nicht schreiben: fehlende Rechte, der
  /// Sandkasten von macOS oder ein schreibgeschützter Datenträger.
  zugriff,

  /// Der Datenträger ist voll.
  platz,

  /// Alles andere, auch eine Datei, die nicht vollständig ankam.
  kopie,
}

/// Das Verlegen der Bibliothek nach [ziel] scheiterte beim Kopieren; die
/// Bibliothek liegt unverändert am bisherigen Ort (#490).
///
/// Vorher kam die [FileSystemException] selbst bis in die Meldung, also
/// „PathAccessException: Cannot open file, path = '…/library/
/// .standortkennung' …“: ein Pfad tief in der Ablage statt des Ordners,
/// den man gewählt hat.
class BibliotheksVerschiebefehler implements Exception {
  const BibliotheksVerschiebefehler(this.ziel, this.problem, [this.grund]);

  /// Aus einem Fehler beim Kopieren nach [ziel].
  factory BibliotheksVerschiebefehler.aus(String ziel, Object fehler) {
    final os = fehler is FileSystemException ? fehler.osError : null;
    final code = os?.errorCode;
    // Unter Windows sind auch Schreibschutz und Sperren eine
    // PathAccessException, unter macOS und Linux nicht ein
    // schreibgeschützter Datenträger (EROFS).
    final zugriff =
        fehler is PathAccessException || (!Platform.isWindows && code == 30);
    // ENOSPC; unter Windows ERROR_DISK_FULL und ERROR_HANDLE_DISK_FULL.
    final platz = Platform.isWindows ? code == 112 || code == 39 : code == 28;
    return BibliotheksVerschiebefehler(
      ziel,
      zugriff
          ? Verschiebeproblem.zugriff
          : platz
          ? Verschiebeproblem.platz
          : Verschiebeproblem.kopie,
      os?.message,
    );
  }

  /// Der Ordner, in den die Bibliothek sollte.
  final String ziel;
  final Verschiebeproblem problem;

  /// Was das System dazu sagt, sofern es etwas sagt.
  final String? grund;

  @override
  String toString() =>
      'BibliotheksVerschiebefehler(${problem.name}, $ziel, $grund)';
}

/// Unter [alt] liegen die Daten einer früheren Kennung, aber das System
/// gibt sie dieser Fassung nicht frei (#510). Nichts wurde angefasst, auch
/// [neu] nicht.
///
/// Unter macOS gehört jeder Datenordner zum Container einer App. Eine App
/// mit anderer Kennung darf ihn nur öffnen, wenn sie vom selben Team
/// signiert ist wie die App, der er gehört – sonst nicht einmal lesen.
/// `exists()` meldet ihn trotzdem: Die Abfrage der Eigenschaften lässt
/// macOS durch. Bis #510 arbeitete die App dann „am alten Ort weiter“,
/// konnte dort aber nichts öffnen und blieb auf der Ladeanzeige stehen.
///
/// Der Start zeigt stattdessen den `FruehereDatenScreen`: Den Ordner
/// einmal im Ordnerdialog auswählen hebt die Sperre auf
/// ([gibFruehereDatenFrei]), oder man beginnt bewusst neu
/// ([verzichteAufFruehereDaten]).
class FruehereDatenGesperrt implements Exception {
  const FruehereDatenGesperrt(this.alt, this.neu);

  /// Der Datenordner der früheren Kennung.
  final Directory alt;

  /// Wohin er gehört: der Datenordner dieser Fassung.
  final Directory neu;

  @override
  String toString() => 'FruehereDatenGesperrt(${alt.path})';
}

/// Was aus der Freigabe im Ordnerdialog wurde, siehe
/// [LibraryLocation.gibFruehereDatenFrei].
enum Freigabeergebnis {
  /// Umbenannt; die Daten liegen jetzt im Ordner dieser Fassung.
  uebernommen,

  /// Der Dialog wurde abgebrochen.
  abgebrochen,

  /// Gewählt wurde ein anderer Ordner. Die Freigabe gilt nur für ihn und
  /// was darunter liegt, nicht für den alten Datenordner.
  andererOrdner,

  /// Freigegeben, aber das Umbenennen scheiterte trotzdem.
  gescheitert,
}

@immutable
class BibliotheksVerschiebefortschritt {
  const BibliotheksVerschiebefortschritt({
    required this.kopierteBytes,
    required this.gesamtBytes,
    required this.kopierteDateien,
    required this.gesamtDateien,
  });

  final int kopierteBytes;
  final int gesamtBytes;
  final int kopierteDateien;
  final int gesamtDateien;

  double? get anteil =>
      gesamtBytes == 0 ? null : (kopierteBytes / gesamtBytes).clamp(0, 1);
}

/// Eine der App bekannte Bibliothek. [path] und [token] sind dasselbe
/// Paar, das [LibraryLocation.pickFolder] liefert; [name] dient nur der
/// Anzeige und ist standardmäßig der Ordnername.
class Bibliothekseintrag {
  const Bibliothekseintrag({
    required this.path,
    this.token,
    required this.name,
  });

  final String path;
  final String? token;
  final String name;

  Map<String, dynamic> toJson() => {'path': path, 'token': token, 'name': name};

  static Bibliothekseintrag fromJson(Map<String, dynamic> json) =>
      Bibliothekseintrag(
        path: json['path'] as String,
        // Ältere Konfigurationen (vor der Plattform-Trennung) speichern das
        // Token noch unter dem macOS-Namen "bookmark".
        token: (json['token'] ?? json['bookmark']) as String?,
        name: (json['name'] as String?) ?? p.basename(json['path'] as String),
      );
}

/// Ein Listeneintrag samt der Auskunft, ob er gerade benutzbar ist – ein
/// Ordner auf einer nicht eingebundenen Platte existiert weiterhin, lässt
/// sich aber nicht öffnen.
class BibliothekMitZustand {
  const BibliothekMitZustand({
    required this.eintrag,
    required this.erreichbar,
    required this.istAktiv,
    required this.istStandard,
    this.aufgeloesterPfad,
  });

  final Bibliothekseintrag eintrag;
  final bool erreichbar;
  final bool istAktiv;

  /// Der Standardordner im Programmbereich. Er wird von
  /// [LibraryLocation.bekannte] erzeugt und steht NICHT in der
  /// gespeicherten Liste – er lässt sich deshalb auch nicht daraus
  /// entfernen, und es gibt ihn immer.
  final bool istStandard;

  /// Tatsächlich erreichbarer Pfad nach Auflösen eines Lesezeichens.
  final String? aufgeloesterPfad;

  /// Ob sich dieser Eintrag aus der Liste streichen lässt. Der
  /// Standardordner nicht (es gibt ihn immer), die aktive Bibliothek auch
  /// nicht (der Zeiger zeigte sonst ins Leere).
  bool get entfernbar => !istStandard && !istAktiv;

  /// Der Name, wie ihn die Oberfläche zeigt.
  ///
  /// Der Standardordner hat keinen gespeicherten Namen; er heisst in jeder
  /// Sprache anders, und [standardname] ist der übersetzte. Vorher stand
  /// er als festes „Standard“ in [LibraryLocation.bekannte] und blieb so
  /// auch in der englischen Oberfläche.
  String anzeigename(String standardname) =>
      istStandard ? standardname : eintrag.name;
}

/// Verwaltet, WO die eigentlichen Bibliotheksdaten (`library.sqlite` +
/// `library/`-Ordner mit Originalen/Thumbnails/Gesichts-Crops) liegen, und
/// welche der bekannten Bibliotheken gerade geöffnet ist.
///
/// Zwei Dinge, die sich leicht verwechseln lassen und es nicht dürfen:
/// [wechsleZu] biegt nur den Zeiger um und bewegt keine einzige Datei,
/// [applyRoot] verschiebt die aktuelle Bibliothek tatsächlich an einen
/// anderen Ort.
///
/// Der Zeiger (`location.json`) liegt bewusst IMMER am unveränderlichen
/// Standardpfad, nie in einer der Bibliotheken selbst – sonst wüsste die
/// App beim nächsten Start nicht, wo sie suchen soll. Der `models/`-Ordner
/// bleibt unabhängig davon immer am Standardpfad (Modelldateien sind
/// jederzeit neu herunterladbar, keine "echten" Nutzerdaten) und wird von
/// einem Wechsel folglich nicht berührt.
class LibraryLocation {
  LibraryLocation._();

  /// Plattformabhängiger Teil (Sandbox-Bookmarks unter macOS, blanker Pfad
  /// unter Linux/Windows) – siehe services/platform/folder_access.dart.
  static FolderAccess _access = FolderAccess.forCurrentPlatform();

  /// Nur für Tests: verlegt den Standardordner und ersetzt den
  /// Plattformzugriff. Beides führt sonst über echte Platform-Channels
  /// (`path_provider` bzw. die Sandbox-Bookmarks), die es im Testlauf nicht
  /// gibt – dieselbe Begründung wie bei [StoragePaths.forTesting].
  /// [zuruecksetzenFuerTests] stellt den Auslieferungszustand wieder her.
  @visibleForTesting
  static void nutzeFuerTests({
    required Directory anker,
    FolderAccess? zugriff,
  }) {
    _ankerFuerTests = anker;
    if (zugriff != null) _access = zugriff;
  }

  @visibleForTesting
  static void zuruecksetzenFuerTests() {
    _ankerFuerTests = null;
    _datenordner = null;
    _access = FolderAccess.forCurrentPlatform();
  }

  static Directory? _ankerFuerTests;

  /// Der Ordner, in dem die App ihre eigenen Daten hält: `location.json`,
  /// die Modelle, die Geodaten – und, solange keine Bibliothek gewählt
  /// ist, die Bibliothek selbst.
  ///
  /// Normalerweise `<App-Support>/PhotoVault`. Unter Windows gibt es
  /// einen zweiten Fall, seit es die App auch als MSIX-Paket gibt:
  /// Windows meldet einem Paket einen anderen App-Support-Ordner. Aus
  ///
  ///     C:\Users\X\AppData\Roaming\de.dasevo\photovault
  ///
  /// wird dann
  ///
  ///     C:\Users\X\AppData\Local\Packages\<Paket>\LocalCache\Roaming\de.dasevo\photovault
  ///
  /// Wer bisher das Zip benutzt hat und auf die Paketfassung wechselt,
  /// stünde sonst vor einer leeren App, während seine Bibliothek
  /// unauffindbar daneben läge.
  ///
  /// Umgezogen wird trotzdem nichts. In der Windows-Sandbox gemessen: Ein
  /// Prozess mit Paketidentität darf den alten Ort lesen **und**
  /// schreiben, beides geht ungehindert an die echte Stelle durch –
  /// umgeleitet wird allein, was über `SHGetKnownFolderPath` läuft. Das
  /// Paket benutzt also einfach weiter, was schon da ist. Das kostet
  /// keine Sekunde, kein Byte und lädt kein Modell erneut herunter.
  ///
  /// Nur wenn dort nichts liegt – also bei einer frischen Installation
  /// aus dem Store – bleibt es beim Ordner des Pakets. Sonst legte jede
  /// Neuinstallation Daten ausserhalb ihres Behälters an, wo niemand sie
  /// vermutet.
  static Future<Directory> datenordner() async {
    final vorgabe = _ankerFuerTests;
    if (vorgabe != null) {
      await vorgabe.create(recursive: true);
      return vorgabe;
    }
    // Einmal je Programmlauf entschieden: Der Ordner wird bei jedem Lesen
    // der Konfiguration erfragt, und ein gescheiterter Umzug (im Flatpak
    // immer, siehe [uebernimmFruehereKennung]) würde sonst jedes Mal neu
    // versucht. Ein Fehler wird nicht festgehalten.
    final entscheidung = _datenordner ??= _bestimmeDatenordner();
    try {
      return await entscheidung;
    } catch (_) {
      if (identical(_datenordner, entscheidung)) _datenordner = null;
      rethrow;
    }
  }

  static Future<Directory>? _datenordner;

  static Future<Directory> _bestimmeDatenordner() async {
    final support = await getApplicationSupportDirectory();
    final alt = klassischerDatenordner(support.path);
    // Windows, ausgepackte Fassung: lokal, nicht im Roaming-Profil.
    if (Platform.isWindows && alt == null) {
      final lokal = await getApplicationCacheDirectory();
      return uebernimmFruehereKennung(
        Directory(p.join(lokal.path, 'PhotoVault')),
        windowsVorgaenger(support.path),
      );
    }
    final neu = Directory(p.join(support.path, 'PhotoVault'));
    // Wo die Daten unter früheren Kennungen lagen – im Paket und
    // ausserhalb, die jüngste zuerst, siehe [fruehereSupportordner].
    final frueher = <Directory>[
      for (final ort in [support.path, ?alt])
        for (final f in fruehereSupportordner(
          ort,
          plattform: Platform.operatingSystem,
        ))
          Directory(p.join(f, 'PhotoVault')),
    ];
    final gewaehlt = await uebernimmFruehereKennung(
      neu,
      frueher,
      // Im MSIX-Paket nicht: Was ein Paket ausserhalb seines Behälters
      // neu anlegt, leitet Windows in den Behälter um. Ein Umbenennen
      // dorthin landete also nicht da, wo es hin soll.
      umbenennen: alt == null,
    );
    if (gewaehlt.path != neu.path) return gewaehlt;
    // Die ausgepackte Fassung liegt seit 3.28 lokal, davor im
    // Roaming-Profil – wo Daten liegen, dort arbeitet auch das Paket.
    Directory? klassisch;
    for (final ort in [?klassischerLokalerDatenordner(support.path), ?alt]) {
      final kandidat = Directory(p.join(ort, 'PhotoVault'));
      klassisch ??= kandidat;
      if (await _siehtNachDatenAus(kandidat)) {
        klassisch = kandidat;
        break;
      }
    }
    return waehleDatenordner(neu, klassisch);
  }

  /// Wo die ausgepackte Windows-Fassung ihre Daten vor 3.28 hatte, in
  /// dieser Reihenfolge: im Roaming-Profil unter der heutigen Kennung,
  /// dann unter der früheren (`com.example\photo_vault`).
  ///
  /// **Warum sie umziehen.** `getApplicationSupportDirectory()` liefert
  /// unter Windows das Roaming-Profil. Dort lagen Bibliothek, Vorschauen
  /// und die Modelle, zusammen leicht mehrere Gigabyte. Auf einem Rechner
  /// mit servergespeichertem Profil kopierte Windows das bei jeder An- und
  /// Abmeldung zum Server; Microsofts eigene Regel ist, dass grosse,
  /// rechnergebundene Daten nach `%LOCALAPPDATA%` gehören. Umbenannt wird
  /// wie beim Kennungswechsel: auf demselben Laufwerk ohne Kopie, und geht
  /// es nicht (umgeleitetes Profil auf einem Netzlaufwerk, Datei offen),
  /// arbeitet die App am alten Ort weiter.
  @visibleForTesting
  static List<Directory> windowsVorgaenger(String roamingSupport) => [
    Directory(p.windows.join(roamingSupport, 'PhotoVault')),
    if (fruehererSupportordner(roamingSupport, plattform: 'windows')
        case final f?)
      Directory(p.windows.join(f, 'PhotoVault')),
  ];

  /// Die Kennung, unter der die App vorher lief, je Plattform.
  ///
  /// Seit 3.20 heisst sie `de.dasevo.photovault` (die Testvariante
  /// `de.dasevo.photovault.test`). Vorher stand dort der Platzhalter aus
  /// der Flutter-Vorlage. Seit 3.71 heisst die Mac-App
  /// `de.dasevo.photovault.mac` (Test: `de.dasevo.photovault.mac.test`):
  /// Mit derselben Kennung wie die Handy-App lief deren iPad-Fassung auf
  /// einem Mac mit Apple-Chip im Container der Mac-App (#509). An der
  /// Kennung hängt der Datenordner:
  ///
  /// - macOS: der Container `~/Library/Containers/<Kennung>/…`
  /// - Windows: `%APPDATA%\<CompanyName>\<ProductName>`
  /// - Linux: `~/.local/share/<GTK-Kennung>`, im Flatpak zusätzlich
  ///   `~/.var/app/<Flatpak-Kennung>/…`
  ///
  /// Liefert den Support-Ordner, den die unmittelbar vorige Kennung an
  /// derselben Stelle hatte, oder `null`, wenn [supportPfad] nicht nach
  /// einer späteren Kennung aussieht. Reine Zeichenkettenarbeit, damit sie
  /// für alle drei Plattformen auf einem Rechner prüfbar ist. Alle
  /// früheren Orte liefert [fruehereSupportordner].
  @visibleForTesting
  static String? fruehererSupportordner(
    String supportPfad, {
    required String plattform,
  }) {
    final windows = plattform == 'windows';
    final trenner = windows ? r'\' : '/';
    final teile = supportPfad.split(trenner);
    String? frueher(int i) {
      final teil = teile[i];
      switch (plattform) {
        case 'macos':
          const kennungen = {
            'de.dasevo.photovault.mac': 'de.dasevo.photovault',
            'de.dasevo.photovault.mac.test': 'de.dasevo.photovault.test',
            'de.dasevo.photovault': 'com.example.photoVault',
            'de.dasevo.photovault.test': 'com.example.photoVault.test',
          };
          return kennungen[teil];
        case 'linux':
          if (teil != 'de.dasevo.photovault') return null;
          // Im Flatpak hiess der Behälter anders als das Programm.
          final imFlatpak =
              i >= 2 && teile[i - 1] == 'app' && teile[i - 2] == '.var';
          return imFlatpak
              ? 'com.example.PhotoVault'
              : 'com.example.photo_vault';
        case 'windows':
          // Zwei Teile: <CompanyName>\<ProductName>.
          final klein = teil.toLowerCase();
          if (klein == 'de.dasevo' &&
              i + 1 < teile.length &&
              teile[i + 1].toLowerCase() == 'photovault') {
            return 'com.example';
          }
          if (klein == 'photovault' &&
              i > 0 &&
              teile[i - 1].toLowerCase() == 'de.dasevo') {
            return 'photo_vault';
          }
          return null;
      }
      return null;
    }

    final ergebnis = [
      for (var i = 0; i < teile.length; i++) frueher(i) ?? teile[i],
    ];
    final geaendert = [
      for (var i = 0; i < teile.length; i++) ergebnis[i] != teile[i],
    ].contains(true);
    return geaendert ? ergebnis.join(trenner) : null;
  }

  /// Alle früheren Support-Ordner zu [supportPfad], der jüngsten Kennung
  /// zuerst: unter macOS für `de.dasevo.photovault.mac` erst
  /// `de.dasevo.photovault`, dann `com.example.photoVault`.
  ///
  /// Die ältere bleibt in der Liste, falls der Umzug 3.20 nicht
  /// umbenennen konnte und die App seither am alten Ort weiterarbeitet.
  /// [uebernimmFruehereKennung] nimmt den ersten Ort, an dem Daten liegen.
  @visibleForTesting
  static List<String> fruehereSupportordner(
    String supportPfad, {
    required String plattform,
  }) {
    final ergebnis = <String>[];
    var ort = supportPfad;
    // Jede Stufe ersetzt eine Kennung durch ihre Vorgängerin; mehr als
    // drei Stufen gibt es nicht, die Grenze schützt nur vor einem Kreis.
    for (var stufe = 0; stufe < 4; stufe++) {
      final vorher = fruehererSupportordner(ort, plattform: plattform);
      if (vorher == null || ergebnis.contains(vorher)) break;
      ergebnis.add(vorher);
      ort = vorher;
    }
    return ergebnis;
  }

  /// Holt die Daten der früheren Kennung an den neuen Ort.
  ///
  /// Liegen unter [neu] schon Daten, bleibt alles, wie es ist. Sonst wird
  /// der erste Kandidat aus [frueher], der nach Daten aussieht,
  /// **umbenannt** – nicht kopiert: Der Ordner kann die ganze Bibliothek
  /// enthalten, und ein Umbenennen auf demselben Laufwerk kostet keine
  /// Sekunde und kein Byte. Gelöscht wird nichts.
  ///
  /// Geht das Umbenennen nicht (anderes Laufwerk, Datei offen, Sandbox,
  /// oder [umbenennen] ist aus), arbeitet die App einfach am alten Ort
  /// weiter – dieselbe Lösung wie beim MSIX-Paket. Dann liefert die
  /// Funktion den alten Ordner.
  ///
  /// Nur wenn sie dort auch lesen darf. Sonst wirft sie
  /// [FruehereDatenGesperrt], und der Start fragt, was geschehen soll
  /// (#510). Hat man dort einmal bewusst neu begonnen
  /// ([verzichteAufFruehereDaten]), bleibt es bei [neu].
  @visibleForTesting
  static Future<Directory> uebernimmFruehereKennung(
    Directory neu,
    List<Directory> frueher, {
    bool umbenennen = true,
  }) async {
    if (await _siehtNachDatenAus(neu)) return neu;
    if (await _verzichtVermerkt(neu)) return neu;
    for (final alt in frueher) {
      try {
        if (!await _siehtNachDatenAus(alt)) continue;
      } on FileSystemException {
        // Ohne Umbenennen (MSIX-Paket) gibt es nichts zu fragen: Die
        // Freigabe führte zum Umbenennen, und das landete im Paketbehälter,
        // der beim Deinstallieren mitgeht. Dann bleibt es beim Fehler.
        if (!umbenennen) rethrow;
        // Nicht einmal die Einträge lassen sich abfragen. Ob dort Daten
        // liegen, ist offen – also fragen, statt still neu zu beginnen.
        throw FruehereDatenGesperrt(alt, neu);
      }
      if (!umbenennen) return alt;
      try {
        await _benenneUm(alt, neu);
        return neu;
      } catch (e) {
        if (!await _lesbar(alt)) throw FruehereDatenGesperrt(alt, neu);
        debugPrint('Daten der früheren Kennung bleiben unter ${alt.path}: $e');
        return alt;
      }
    }
    return neu;
  }

  static Future<void> _benenneUm(Directory alt, Directory neu) async {
    // Ein leerer neuer Ordner (etwa von einem abgebrochenen Start) stünde
    // dem Umbenennen im Weg. Ein nicht leerer wird nicht angefasst –
    // `delete` ohne `recursive` scheitert dann, und die App bleibt beim
    // alten Ort.
    if (await neu.exists()) await neu.delete();
    await neu.parent.create(recursive: true);
    await alt.rename(neu.path);
    await schreibePfadeUm(neu, von: alt.path);
  }

  /// Nach dem Umbenennen: Einträge in `location.json`, die im alten
  /// Datenordner lagen, zeigen auf den neuen.
  ///
  /// Die Liste speichert absolute Pfade, auch für Bibliotheken im eigenen
  /// Datenordner – die Kopien verbundener Bibliotheken unter `verbunden/…`
  /// (siehe [fuegeEigenenOrdnerHinzu]). Ohne das Umschreiben zeigten sie
  /// nach dem Umzug in den alten Ordner, der nicht mehr existiert, und der
  /// Start meldete die eigene Bibliothek als nicht erreichbar.
  ///
  /// Gelingt das Umschreiben nicht, bleibt die Datei, wie sie war; der
  /// Umzug selbst ist dann trotzdem geschehen.
  @visibleForTesting
  static Future<void> schreibePfadeUm(
    Directory datenordner, {
    required String von,
  }) async {
    final datei = File(p.join(datenordner.path, 'location.json'));
    try {
      if (!await datei.exists()) return;
      final json = jsonDecode(await datei.readAsString());
      if (json is! Map<String, dynamic>) return;
      var geaendert = false;
      String? verlegt(Object? pfad) {
        if (pfad is! String) return null;
        if (!p.equals(pfad, von) && !p.isWithin(von, pfad)) return null;
        geaendert = true;
        if (p.equals(pfad, von)) return datenordner.path;
        return p.join(datenordner.path, p.relative(pfad, from: von));
      }

      for (final schluessel in const ['aktiv', 'path']) {
        if (verlegt(json[schluessel]) case final neu?) json[schluessel] = neu;
      }
      final liste = json['bibliotheken'];
      if (liste is List) {
        for (final eintrag in liste) {
          if (eintrag is! Map) continue;
          if (verlegt(eintrag['path']) case final neu?) eintrag['path'] = neu;
        }
      }
      if (!geaendert) return;
      final teil = File('${datei.path}.neu');
      await teil.writeAsString(jsonEncode(json), flush: true);
      await teil.rename(datei.path);
    } catch (e) {
      debugPrint('location.json nach dem Umzug nicht umgeschrieben: $e');
    }
  }

  /// Ob die App in [ordner] wirklich lesen darf.
  ///
  /// `exists()` reicht dafür nicht: Den Container einer fremden App lässt
  /// macOS abfragen (`stat`), aber nicht öffnen – weder das Verzeichnis
  /// noch eine Datei darin (#510, gemessen mit Probe-Apps). Geprüft wird
  /// deshalb beides, das Verzeichnis und die Datei, die der Start als
  /// Erstes liest.
  static Future<bool> _lesbar(Directory ordner) async {
    try {
      await ordner.list().take(1).toList();
      for (final name in const ['location.json', 'library.sqlite']) {
        final datei = File(p.join(ordner.path, name));
        if (!await datei.exists()) continue;
        final zugriff = await datei.open();
        await zugriff.close();
        break;
      }
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Vermerk in [neu], dass man ohne die früheren Daten begonnen hat.
  static const _verzichtsvermerk = '.ohne_fruehere_daten';

  static Future<bool> _verzichtVermerkt(Directory neu) =>
      File(p.join(neu.path, _verzichtsvermerk)).exists();

  /// Nach der Auswahl im Ordnerdialog: Die Freigabe gilt für den gewählten
  /// Ordner und alles darunter, solange die App läuft. Damit lässt sich
  /// der alte Datenordner jetzt umbenennen (#510, mit Probe-Apps gemessen:
  /// lesen, schreiben und umbenennen gehen danach).
  ///
  /// [gewaehlt] muss deshalb der alte Ordner selbst sein oder ein Ordner
  /// darüber. Der Dialog öffnet ihn schon; „Öffnen“ ohne Auswahl wählt
  /// genau ihn.
  @visibleForTesting
  static Future<Freigabeergebnis> uebernimmNachFreigabe(
    FruehereDatenGesperrt sperre,
    String gewaehlt,
  ) async {
    final alt = sperre.alt.path;
    if (!p.equals(gewaehlt, alt) && !p.isWithin(gewaehlt, alt)) {
      return Freigabeergebnis.andererOrdner;
    }
    try {
      // Reste ohne Datenbestand im neuen Ordner, etwa von einem früheren
      // Startversuch, kommen beiseite statt in den Weg: Man hat den Umzug
      // eben ausdrücklich bestätigt. Gelöscht wird auch hier nichts.
      final neu = sperre.neu;
      if (await neu.exists() && !await _siehtNachDatenAus(neu)) {
        try {
          await neu.delete();
        } on FileSystemException {
          final stempel = DateTime.now().millisecondsSinceEpoch;
          await neu.rename('${neu.path}.vorher-$stempel');
        }
      }
      await _benenneUm(sperre.alt, sperre.neu);
    } catch (e) {
      debugPrint('Daten der früheren Kennung nicht übernommen: $e');
      return Freigabeergebnis.gescheitert;
    }
    _datenordner = null;
    return Freigabeergebnis.uebernommen;
  }

  /// Zeigt den Ordnerdialog am alten Datenordner und übernimmt ihn, wenn
  /// er gewählt wurde (siehe [uebernimmNachFreigabe]).
  static Future<Freigabeergebnis> gibFruehereDatenFrei(
    FruehereDatenGesperrt sperre, {
    String? dialogMessage,
  }) async {
    final gewaehlt = await _access.gibOrdnerFrei(
      sperre.alt.path,
      message: dialogMessage,
    );
    if (gewaehlt == null) return Freigabeergebnis.abgebrochen;
    return uebernimmNachFreigabe(sperre, gewaehlt);
  }

  /// Ohne die früheren Daten beginnen. Sie bleiben unverändert, wo sie
  /// sind; der Vermerk in [FruehereDatenGesperrt.neu] sorgt dafür, dass
  /// der nächste Start nicht wieder fragt. Eine Bibliothek darin lässt
  /// sich später unter Speicherort hinzufügen – deren Ordnerdialog hebt
  /// die Sperre genauso auf.
  static Future<void> verzichteAufFruehereDaten(
    FruehereDatenGesperrt sperre,
  ) async {
    await sperre.neu.create(recursive: true);
    await File(
      p.join(sperre.neu.path, _verzichtsvermerk),
    ).writeAsString('${sperre.alt.path}\n', flush: true);
    _datenordner = null;
  }

  /// Die Entscheidung selbst, getrennt davon, *wo* die beiden Orte
  /// liegen. Nur so lässt sie sich auch dort prüfen, wo es keine
  /// Windows-Pfade gibt – und die Suite läuft nicht unter Windows.
  ///
  /// Der alte Ort gewinnt nur, solange das Paket noch gar keinen eigenen
  /// Ordner hat. Sobald einer existiert, ist die Wahl gefallen und bleibt
  /// es: Ein Wechsel mitten im Betrieb hiesse, dass die App je nach
  /// Tageslage eine andere Bibliothek öffnet.
  @visibleForTesting
  static Future<Directory> waehleDatenordner(
    Directory imPaket,
    Directory? klassisch,
  ) async {
    if (klassisch != null &&
        !await imPaket.exists() &&
        await _siehtNachDatenAus(klassisch)) {
      return klassisch;
    }
    await imPaket.create(recursive: true);
    return imPaket;
  }

  /// Ob in [ordner] wirklich Daten dieser App liegen.
  ///
  /// Ein leerer Ordner reicht nicht: Er kann von einem abgebrochenen Lauf
  /// stammen, und ihn zu übernehmen hiesse, eine frische Installation an
  /// einen Ort zu binden, an dem nichts ist.
  static Future<bool> _siehtNachDatenAus(Directory ordner) async {
    if (!await ordner.exists()) return false;
    for (final name in const ['location.json', 'library.sqlite']) {
      if (await File(p.join(ordner.path, name)).exists()) return true;
    }
    return await Directory(p.join(ordner.path, 'models')).exists();
  }

  /// Der App-Support-Ordner der ausgepackten Fassung, von einem
  /// MSIX-Paket aus gesehen – oder `null`, wenn [supportPfad] gar nicht
  /// nach einem Paket aussieht.
  ///
  /// Reine Zeichenkettenarbeit, damit sie ohne Windows prüfbar ist. Die
  /// beiden Marken stammen aus einer echten Messung, nicht aus der
  /// Dokumentation.
  @visibleForTesting
  static String? klassischerDatenordner(String supportPfad) {
    if (!Platform.isWindows && !_pfadPruefungErzwingen) return null;
    const marke = r'\AppData\Local\Packages\';
    const mitte = r'\LocalCache\Roaming\';
    final klein = supportPfad.toLowerCase();
    final i = klein.indexOf(marke.toLowerCase());
    if (i < 0) return null;
    final j = klein.indexOf(mitte.toLowerCase(), i);
    if (j < 0) return null;
    final benutzer = supportPfad.substring(0, i);
    final rest = supportPfad.substring(j + mitte.length);
    if (benutzer.isEmpty || rest.isEmpty) return null;
    return '$benutzer\\AppData\\Roaming\\$rest';
  }

  /// Wie [klassischerDatenordner], aber der lokale Ort der ausgepackten
  /// Fassung seit 3.28 (`%LOCALAPPDATA%` statt Roaming, siehe
  /// [windowsVorgaenger]).
  @visibleForTesting
  static String? klassischerLokalerDatenordner(String supportPfad) {
    final roaming = klassischerDatenordner(supportPfad);
    if (roaming == null) return null;
    const von = '\\AppData\\Roaming\\';
    const nach = '\\AppData\\Local\\';
    final i = roaming.toLowerCase().indexOf(von.toLowerCase());
    if (i < 0) return null;
    return roaming.replaceRange(i, i + von.length, nach);
  }

  static bool _pfadPruefungErzwingen = false;

  /// Nur für den Test: Die Pfadableitung ist reine Rechnung, liesse sich
  /// aber sonst allein unter Windows prüfen – und dort läuft die Suite
  /// nicht.
  @visibleForTesting
  static set pfadPruefungErzwingen(bool an) => _pfadPruefungErzwingen = an;

  static Future<Directory> _anchorDir() => datenordner();

  static Future<File> _configFile() async {
    final anchor = await _anchorDir();
    return File(p.join(anchor.path, 'location.json'));
  }

  /// Liest `location.json` und versteht dabei BEIDE Formate:
  ///
  /// - alt: `{path, token}` – genau eine Bibliothek, wie vor der Einführung
  ///   des Wechsels. Wird als Liste mit einem Eintrag gelesen, der zugleich
  ///   der aktive ist. Deshalb braucht es keinen Migrationsschritt: Eine
  ///   bestehende Konfiguration funktioniert unverändert weiter und wird
  ///   erst beim nächsten Schreibvorgang ins neue Format überführt.
  /// - neu: `{aktiv, bibliotheken: [...]}`
  ///
  /// Fehlt die Datei oder ist sie unlesbar, ist die Liste leer – die App
  /// arbeitet dann im Standardordner.
  static Future<({String? aktiv, List<Bibliothekseintrag> liste})> _leseKonfig({
    bool fehlerMelden = false,
  }) async {
    final configFile = await _configFile();
    if (!await configFile.exists()) {
      return (aktiv: null, liste: <Bibliothekseintrag>[]);
    }
    try {
      final String text;
      if (fehlerMelden) {
        final teile = <int>[];
        await for (final block in configFile.openRead()) {
          if (teile.length + block.length > 1024 * 1024) {
            throw const FormatException('pv_bibliotheksliste_umfang');
          }
          teile.addAll(block);
        }
        text = utf8.decode(teile);
      } else {
        text = await configFile.readAsString();
      }
      final json = jsonDecode(text) as Map<String, dynamic>;
      final roh = json['bibliotheken'] as List<dynamic>?;
      if (roh == null) {
        // Altes Format.
        final pfad = json['path'] as String?;
        if (pfad == null) {
          if (fehlerMelden) throw const FormatException('pv_bibliotheksliste');
          return (aktiv: null, liste: <Bibliothekseintrag>[]);
        }
        return (aktiv: pfad, liste: [Bibliothekseintrag.fromJson(json)]);
      }
      if (fehlerMelden && roh.length > 2000) {
        throw const FormatException('pv_bibliotheksliste_umfang');
      }
      return (
        aktiv: json['aktiv'] as String?,
        liste: roh
            .map((e) => Bibliothekseintrag.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    } catch (_) {
      if (fehlerMelden) rethrow;
      return (aktiv: null, liste: <Bibliothekseintrag>[]);
    }
  }

  /// Schreibt die Konfiguration – erst daneben, dann umbenennen.
  ///
  /// Ein `writeAsString` kürzt die Datei zuerst auf null und füllt sie dann.
  /// Bricht das Programm oder der Rechner in diesem Moment ab, bleibt ein
  /// Rumpf zurück, den [_leseKonfig] nicht auswerten kann – und da es dort
  /// (bewusst) keinen Fehler gibt, sondern einen Rückfall auf „keine
  /// Bibliothek", stünde die App danach wortlos im Standardordner: leere
  /// Übersicht, und das Security-Scoped-Bookmark des echten Ordners weg,
  /// das nur der Ordnerdialog wieder erzeugen kann. Selten, aber teuer –
  /// und ein Umbenennen kostet nichts.
  static Future<void> _schreibeKonfig(
    String? aktiv,
    List<Bibliothekseintrag> liste,
  ) async {
    final configFile = await _configFile();
    if (aktiv == null && liste.isEmpty) {
      if (await configFile.exists()) await configFile.delete();
      return;
    }
    final inhalt = jsonEncode({
      'aktiv': aktiv,
      'bibliotheken': [for (final e in liste) e.toJson()],
    });
    final teil = File('${configFile.path}.neu');
    try {
      await teil.writeAsString(inhalt, flush: true);
      await teil.rename(configFile.path);
    } finally {
      // Bleibt nur liegen, wenn schon das Schreiben scheiterte – dann ist
      // die alte Fassung noch da und der Rumpf hat nichts zu suchen.
      if (await teil.exists()) await teil.delete();
    }
  }

  /// Aktuelles Wurzelverzeichnis für `library.sqlite` und den `library/`-
  /// Ordner. Stellt dabei – falls ein externer Ordner konfiguriert ist – den
  /// Zugriff darauf wieder her: unter macOS über das gespeicherte
  /// Security-Scoped-Bookmark (die Sandbox entzieht ihn sonst bei jedem
  /// Neustart), unter Linux/Windows über den gespeicherten Pfad.
  static Future<Directory> currentRoot() async =>
      (await wurzelMitBefund()).wurzel;

  /// Wie [currentRoot], sagt aber zusätzlich, ob die eingestellte
  /// Bibliothek gerade **nicht** erreichbar war.
  ///
  /// [unerreichbar] ist dann der Eintrag, und [wurzel] der Standardordner,
  /// auf den zurückgefallen wurde. Der Start fragt in diesem Fall nach
  /// (siehe `BibliothekUnerreichbarScreen`), statt still eine andere
  /// Bibliothek zu öffnen: Wer seine Fotos auf einer externen Platte hat
  /// und sie vergessen hat anzuschliessen, sähe sonst eine leere oder
  /// fremde Übersicht. Und unter macOS gilt ein Security-Scoped-Bookmark
  /// nur für die App, die es angelegt hat – nach dem Wechsel der Kennung
  /// muss jeder externe Ordner einmal neu freigegeben werden.
  static Future<({Directory wurzel, Bibliothekseintrag? unerreichbar})>
  wurzelMitBefund() async {
    final konfig = await _leseKonfig();
    final aktiv = konfig.aktiv;
    if (aktiv == null) return (wurzel: await _anchorDir(), unerreichbar: null);

    final eintrag = konfig.liste
        .where((e) => p.equals(e.path, aktiv))
        .firstOrNull;
    if (eintrag == null) {
      return (wurzel: await _anchorDir(), unerreichbar: null);
    }

    final resolved =
        await _imEigenenOrdner(eintrag) ??
        await _access.resolveRoot(path: eintrag.path, token: eintrag.token);
    // Ordner nicht mehr erreichbar (gelöscht/umbenannt, Laufwerk nicht
    // eingebunden, Bookmark ungültig) – auf den Standardordner
    // zurückfallen, statt die App gar nicht erst starten zu lassen.
    if (resolved == null) {
      return (wurzel: await _anchorDir(), unerreichbar: eintrag);
    }
    return (wurzel: Directory(resolved), unerreichbar: null);
  }

  /// Ein Ordner im eigenen Datenordner der App braucht kein Lesezeichen:
  /// Unter macOS gehört er zum Behälter der App, anderswo ohnehin nicht.
  /// So liegen die Kopien verbundener Bibliotheken (`verbunden/…`).
  static Future<String?> _imEigenenOrdner(Bibliothekseintrag eintrag) async {
    if (eintrag.token != null && eintrag.token!.isNotEmpty) return null;
    final daten = await datenordner();
    if (!p.isWithin(daten.path, eintrag.path)) return null;
    return await Directory(eintrag.path).exists() ? eintrag.path : null;
  }

  /// Nimmt einen Ordner im eigenen Datenordner der App in die Liste auf –
  /// ohne Auswahl und ohne Lesezeichen (siehe [_imEigenenOrdner]).
  static Future<Bibliothekseintrag> fuegeEigenenOrdnerHinzu(
    Directory ordner, {
    required String name,
  }) async {
    final konfig = await _leseKonfig();
    final eintrag = Bibliothekseintrag(path: ordner.path, name: name);
    final liste = [
      ...konfig.liste.where((e) => !p.equals(e.path, ordner.path)),
      eintrag,
    ];
    await _schreibeKonfig(konfig.aktiv, liste);
    return eintrag;
  }

  /// Alle bekannten Bibliotheken samt Auskunft, ob sie gerade erreichbar
  /// sind und welche die aktive ist. Der Standardordner ist immer dabei,
  /// auch wenn er nie ausdrücklich hinzugefügt wurde – sonst liesse sich
  /// aus einer externen Bibliothek nicht mehr zurückwechseln.
  static Future<List<BibliothekMitZustand>> bekannte({
    bool fehlerMelden = false,
  }) async {
    final konfig = await _leseKonfig(fehlerMelden: fehlerMelden);
    final standard = await _anchorDir();
    final aktiv = konfig.aktiv ?? standard.path;

    final eintraege = <Bibliothekseintrag>[
      Bibliothekseintrag(path: standard.path, token: null, name: 'Standard'),
      ...konfig.liste.where((e) => !p.equals(e.path, standard.path)),
    ];

    final ergebnis = <BibliothekMitZustand>[];
    for (final e in eintraege) {
      String? aufgeloest;
      try {
        aufgeloest = p.equals(e.path, standard.path)
            ? standard.path
            : await _imEigenenOrdner(e) ??
                  await _access.resolveRoot(path: e.path, token: e.token);
      } on Object {
        aufgeloest = null;
      }
      final erreichbar = aufgeloest != null;
      ergebnis.add(
        BibliothekMitZustand(
          eintrag: e,
          erreichbar: erreichbar,
          istAktiv: p.equals(e.path, aktiv),
          istStandard: p.equals(e.path, standard.path),
          aufgeloesterPfad: aufgeloest,
        ),
      );
    }
    return ergebnis;
  }

  /// Wechselt die aktive Bibliothek – und **verschiebt dabei nichts**. Es
  /// wird ausschliesslich der Zeiger umgebogen; beide Ordner bleiben Byte
  /// für Byte, wie sie sind.
  ///
  /// Das ist der entscheidende Unterschied zu [applyRoot], das die Daten
  /// tatsächlich umkopiert. Wer die beiden verwechselt, schiebt eine
  /// mehrere Gigabyte grosse Bibliothek um, statt in einer Sekunde
  /// umzuschalten – die Beschriftung in der Oberfläche muss das
  /// unmissverständlich trennen.
  ///
  /// Die App muss danach neu starten: Datenbankverbindung, [StoragePaths]
  /// und sämtliche Zwischenspeicher hängen am alten Ort.
  static Future<void> wechsleZu(Bibliothekseintrag ziel) async {
    final konfig = await _leseKonfig();
    final standard = await _anchorDir();

    final liste = [...konfig.liste];
    if (!p.equals(ziel.path, standard.path) &&
        !liste.any((e) => p.equals(e.path, ziel.path))) {
      liste.add(ziel);
    }
    await _schreibeKonfig(ziel.path, liste);
  }

  /// Nimmt einen Ordner in die Liste auf, ohne ihn zu öffnen oder etwas zu
  /// verschieben. Enthält er bereits eine `library.sqlite`, ist es eine
  /// bestehende Bibliothek; ist er leer, entsteht beim ersten Öffnen eine
  /// neue (siehe [AppDatabase.open], das die Datei anlegt).
  static Future<Bibliothekseintrag> fuegeHinzu(
    PickedFolder picked, {
    String? name,
    bool fehlerMelden = false,
  }) async {
    final konfig = await _leseKonfig(fehlerMelden: fehlerMelden);
    final eintrag = Bibliothekseintrag(
      path: picked.path,
      token: picked.token,
      name: name ?? p.basename(picked.path),
    );
    final liste = [
      ...konfig.liste.where((e) => !p.equals(e.path, picked.path)),
      eintrag,
    ];
    if (fehlerMelden && liste.length > 2000) {
      throw const FormatException('pv_bibliotheksliste_umfang');
    }
    await _schreibeKonfig(konfig.aktiv, liste);
    return eintrag;
  }

  /// Streicht einen Eintrag aus der Liste. **Löscht keine Daten** – die
  /// Fotos bleiben, wo sie sind, die Bibliothek lässt sich jederzeit
  /// wieder hinzufügen.
  ///
  /// Liefert `false`, wenn nichts zu entfernen war: bei der aktiven
  /// Bibliothek (der Zeiger zeigte sonst ins Leere) und beim
  /// Standardordner, den [bekannte] erzeugt statt ihn zu speichern. Ohne
  /// diese Rückmeldung zeigte die Oberfläche einen Knopf, der
  /// stillschweigend nichts tut (Fehlerbericht).
  static Future<bool> entferneAusListe(String pfad) async {
    final konfig = await _leseKonfig();
    if (konfig.aktiv != null && p.equals(konfig.aktiv!, pfad)) return false;
    final rest = konfig.liste.where((e) => !p.equals(e.path, pfad)).toList();
    if (rest.length == konfig.liste.length) return false;
    await _schreibeKonfig(konfig.aktiv, rest);
    return true;
  }

  /// Ob die aktive Bibliothek woanders liegt als im Standardordner – nur
  /// dann gibt es etwas zurückzusetzen.
  ///
  /// Nicht mehr „ob location.json existiert“: Die Datei hält auch die Liste
  /// der Bibliotheken und bleibt deshalb nach dem Zurückwechseln auf den
  /// Standard liegen. „Zurücksetzen“ stand dann bei aktiver
  /// Standardbibliothek da, schloss die Datenbank und verlangte einen
  /// Neustart, ohne etwas zu verschieben (GRU-104).
  static Future<bool> get isCustom async =>
      !p.equals((await currentRoot()).path, (await _anchorDir()).path);

  /// Zeigt einen Ordnerauswahl-Dialog. Unter macOS entsteht dabei atomar im
  /// selben nativen Aufruf ein dauerhaftes Security-Scoped-Bookmark, unter
  /// Linux/Windows genügt der gewählte Pfad (siehe
  /// services/platform/folder_access.dart). Gibt `null` zurück, falls der
  /// Nutzer abgebrochen hat. Bewusst von [applyRoot] getrennt: die
  /// eigentliche UI (z.B. eine Ladeanzeige) soll erst nach der Ordnerauswahl
  /// erscheinen, nicht schon währenddessen.
  static Future<PickedFolder?> pickFolder({String? dialogMessage}) {
    return _access.pickFolder(message: dialogMessage);
  }

  /// Legt einen zuvor per [pickFolder] gewählten Ordner als neuen
  /// Speicherort fest und verschiebt die vorhandenen Bibliotheksdaten
  /// dorthin. Wirft eine [Exception] mit einer für die UI verständlichen
  /// Meldung, falls das Verschieben fehlschlägt – die bisherigen Daten
  /// bleiben in diesem Fall unangetastet (siehe [_moveLibraryData]).
  ///
  /// [beforeMove] wird erst aufgerufen, nachdem feststeht, dass tatsächlich
  /// verschoben wird (also nicht bei einem No-Op, falls [picked] bereits der
  /// aktuelle Ort ist) – so schließt z.B. [LibraryState] darüber die
  /// Datenbankverbindung erst kurz bevor `library.sqlite` wirklich
  /// verschoben wird, statt vorschnell und ggf. für nichts.
  static Future<String> applyRoot(
    PickedFolder picked, {
    Future<void> Function()? beforeMove,
    ValueChanged<BibliotheksVerschiebefortschritt>? onProgress,
  }) async {
    final oldRoot = await currentRoot();
    final newRoot = Directory(picked.path);
    if (p.equals(oldRoot.path, newRoot.path)) return picked.path;
    final hindernis = await verschiebehindernis(oldRoot, newRoot);
    if (hindernis != null) throw VerschiebenVerhindert(hindernis);

    if (beforeMove != null) await beforeMove();

    await newRoot.create(recursive: true);
    await _moveLibraryData(oldRoot, newRoot, onProgress: onProgress);

    // Die aktive Bibliothek ist umgezogen: Ihr alter Eintrag zeigt ins
    // Leere und wird durch den neuen Ort ersetzt. Andere Einträge der
    // Liste bleiben unberührt – sie wurden ja nicht verschoben.
    final konfig = await _leseKonfig();
    final neuerEintrag = Bibliothekseintrag(
      path: picked.path,
      token: picked.token,
      name:
          konfig.liste
              .where((e) => p.equals(e.path, oldRoot.path))
              .map((e) => e.name)
              .firstOrNull ??
          p.basename(picked.path),
    );
    await _schreibeKonfig(picked.path, [
      ...konfig.liste.where(
        (e) =>
            !p.equals(e.path, oldRoot.path) && !p.equals(e.path, picked.path),
      ),
      neuerEintrag,
    ]);
    return picked.path;
  }

  /// Setzt den Speicherort zurück auf den Standard-App-Support-Ordner.
  static Future<void> resetToDefault({
    ValueChanged<BibliotheksVerschiebefortschritt>? onProgress,
  }) async {
    final oldRoot = await currentRoot();
    final defaultRoot = await _anchorDir();
    if (p.equals(oldRoot.path, defaultRoot.path)) return;
    final hindernis = await verschiebehindernis(oldRoot, defaultRoot);
    if (hindernis != null) throw VerschiebenVerhindert(hindernis);

    await _moveLibraryData(oldRoot, defaultRoot, onProgress: onProgress);

    // Der bisherige Ort ist jetzt leer – seinen Eintrag streichen und den
    // Standard aktiv setzen. Übrige Einträge bleiben erhalten, sonst ginge
    // die Liste bei einem Zurücksetzen verloren.
    final konfig = await _leseKonfig();
    await _schreibeKonfig(
      defaultRoot.path,
      konfig.liste.where((e) => !p.equals(e.path, oldRoot.path)).toList(),
    );
  }

  /// Was gegen [to] als neuen Ort der Bibliothek in [from] spricht – `null`,
  /// wenn nichts. Die Einstellungen zeigen `<Ort>/library` als Speicherort;
  /// wer genau diesen Ordner wählte, verlor bis 3.58 die ganze Bibliothek:
  /// Die Kopie landete darin, und danach wurde er gelöscht.
  static Future<Verschiebehindernis?> verschiebehindernis(
    Directory from,
    Directory to,
  ) async {
    final alt = p.canonicalize(p.join(from.path, 'library'));
    final neu = p.canonicalize(p.join(to.path, 'library'));
    if (p.equals(alt, neu) || p.isWithin(alt, neu) || p.isWithin(neu, alt)) {
      return Verschiebehindernis.inDerBibliothek;
    }
    if (await File(p.join(to.path, 'library.sqlite')).exists()) {
      return Verschiebehindernis.belegt;
    }
    final ablage = Directory(neu);
    if (await ablage.exists() && !await ablage.list().isEmpty) {
      return Verschiebehindernis.belegt;
    }
    return null;
  }

  /// Was gegen das Zurücksetzen auf den Standardordner spricht.
  static Future<Verschiebehindernis?> hindernisBeimZuruecksetzen() async {
    final alt = await currentRoot();
    final standard = await _anchorDir();
    return p.equals(alt.path, standard.path)
        ? null
        : verschiebehindernis(alt, standard);
  }

  /// [_moveLibraryData] für Tests.
  @visibleForTesting
  static Future<void> verschiebe(Directory from, Directory to) =>
      _moveLibraryData(from, to);

  /// Kopiert `library.sqlite` (+ evtl. WAL/SHM-Nebendateien) und den
  /// `library/`-Ordner von [from] nach [to] und löscht die Originale erst,
  /// wenn das vollständig geklappt hat – bei einem Fehler mitten im Kopieren
  /// (z.B. Speicherplatz voll) bleibt die bisherige Bibliothek so
  /// unverändert erhalten, statt in einem halb verschobenen Zustand zu enden.
  static Future<void> _moveLibraryData(
    Directory from,
    Directory to, {
    ValueChanged<BibliotheksVerschiebefortschritt>? onProgress,
  }) async {
    if (p.equals(from.path, to.path)) return;

    final dbFrom = File(p.join(from.path, 'library.sqlite'));
    final dbTo = File(p.join(to.path, 'library.sqlite'));
    final libFrom = Directory(p.join(from.path, 'library'));
    final libTo = Directory(p.join(to.path, 'library'));

    final dateien = <({File quelle, File ziel, int bytes})>[];

    Future<void> nimmAuf(File quelle, File ziel) async {
      if (!await quelle.exists()) return;
      dateien.add((quelle: quelle, ziel: ziel, bytes: await quelle.length()));
    }

    await nimmAuf(dbFrom, dbTo);
    for (final suffix in ['-wal', '-shm']) {
      await nimmAuf(File('${dbFrom.path}$suffix'), File('${dbTo.path}$suffix'));
    }
    // Die Kopien vor dem Umstufen (#789) gehören zur Bibliothek.
    for (final k in Umstufungskopie.vorhandene(dbFrom)) {
      await nimmAuf(k.datei, File(p.join(to.path, p.basename(k.datei.path))));
    }
    // Ohne sie öffnete sich die Kopie einer Server-Bibliothek danach als
    // eigenständige Bibliothek und glich nicht mehr ab.
    final verbindungFrom = File(p.join(from.path, 'verbindung.json'));
    await nimmAuf(verbindungFrom, File(p.join(to.path, 'verbindung.json')));
    // Der Familienkalender einer Bibliothek ohne Server (#763) liegt
    // daneben und nicht in der Datenbank – er zieht mit.
    final kalenderFrom = File(p.join(from.path, Kalenderablage.dateiname));
    await nimmAuf(
      kalenderFrom,
      File(p.join(to.path, Kalenderablage.dateiname)),
    );
    if (await libFrom.exists()) {
      await for (final entity in libFrom.list(recursive: true)) {
        if (entity is! File) continue;
        final relativ = p.relative(entity.path, from: libFrom.path);
        await nimmAuf(entity, File(p.join(libTo.path, relativ)));
      }
    }

    final gesamtBytes = dateien.fold<int>(0, (summe, d) => summe + d.bytes);
    var kopierteBytes = 0;
    var kopierteDateien = 0;
    var zuletztGemeldet = 0;

    void melde({bool erzwingen = false}) {
      if (!erzwingen && kopierteBytes - zuletztGemeldet < 1024 * 1024) return;
      zuletztGemeldet = kopierteBytes;
      onProgress?.call(
        BibliotheksVerschiebefortschritt(
          kopierteBytes: kopierteBytes,
          gesamtBytes: gesamtBytes,
          kopierteDateien: kopierteDateien,
          gesamtDateien: dateien.length,
        ),
      );
    }

    // Was hier entsteht, geht wieder weg, wenn das Kopieren scheitert
    // (#433). Bis hierher blieb alles bis dahin Kopierte liegen – zuerst die
    // ganze library.sqlite. Das Ziel war danach belegt: Jeder neue Versuch
    // scheiterte mit „belegt“, beim Zurücksetzen lag die halbe Kopie im
    // versteckten Ordner des Systemlaufwerks, und ein Wechsel auf den
    // Standard öffnete sie mit fehlenden Dateien.
    final angelegteDateien = <File>[];
    final angelegteOrdner = <Directory>[];
    Future<void> legeOrdnerAn(Directory ordner) async {
      final fehlend = <Directory>[];
      for (
        var o = ordner;
        !await o.exists() && o.parent.path != o.path;
        o = o.parent
      ) {
        fehlend.add(o);
      }
      await ordner.create(recursive: true);
      angelegteOrdner.addAll(fehlend.reversed);
    }

    melde(erzwingen: true);
    try {
      for (final datei in dateien) {
        await legeOrdnerAn(datei.ziel.parent);
        if (!await datei.ziel.exists()) angelegteDateien.add(datei.ziel);
        final ausgabe = await datei.ziel.open(mode: FileMode.write);
        try {
          await for (final block in datei.quelle.openRead()) {
            await ausgabe.writeFrom(block);
            kopierteBytes += block.length;
            melde();
          }
          // Auf die Platte, bevor die Quelle gelöscht wird: Ein Absturz
          // oder Stromausfall danach liesse sonst weder Quelle noch Kopie.
          await ausgabe.flush();
        } finally {
          await ausgabe.close();
        }
        if (await datei.ziel.length() != datei.bytes) {
          throw FileSystemException('pv_verschieben_kopie', datei.ziel.path);
        }
        kopierteDateien++;
        melde(erzwingen: true);
      }
    } catch (fehler, stapel) {
      for (final f in angelegteDateien) {
        try {
          await f.delete();
        } on FileSystemException {
          // Schon weg, oder nie angelegt.
        }
      }
      // Die tiefsten zuerst; einer, in dem noch etwas liegt, bleibt.
      for (final o in angelegteOrdner.reversed) {
        try {
          await o.delete();
        } on FileSystemException {
          // Nicht leer oder schon weg.
        }
      }
      if (fehler is! FileSystemException) rethrow;
      Error.throwWithStackTrace(
        BibliotheksVerschiebefehler.aus(to.path, fehler),
        stapel,
      );
    }

    // Erst nach erfolgreichem Kopieren die Originale löschen.
    if (await verbindungFrom.exists()) await verbindungFrom.delete();
    if (await kalenderFrom.exists()) await kalenderFrom.delete();
    if (await dbFrom.exists()) {
      await dbFrom.delete();
      for (final suffix in ['-wal', '-shm']) {
        final side = File('${dbFrom.path}$suffix');
        if (await side.exists()) await side.delete();
      }
    }
    await Umstufungskopie.loescheAlle(dbFrom);
    if (await libFrom.exists()) {
      await libFrom.delete(recursive: true);
    }
  }
}
