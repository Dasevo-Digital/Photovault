import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:kern/abgleich/protokoll.dart';
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/herkunft.dart';
import 'package:kern/auswertung/kopienstapeln.dart';
import 'package:kern/auswertung/rechenhilfe.dart' show Vergabe;
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/auswertung/nachbearbeitung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/bearbeitung_speichern.dart';
import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/model_processing_state.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:onnxruntime_api/onnxruntime_api.dart';
import 'package:path/path.dart' as p;

import 'onnx_ffi.dart';

/// Eine Bibliothek auf dem Server: dieselbe Ablage wie in der App
/// (`library.sqlite` und darunter `library/`), nur ohne Oberfläche.
/// Wie lange sich der Server merkt, dass ein Befehl eines Geräts
/// ausgeführt ist (`pv_erledigt`). Nur ein Gerät, dessen Antwort verloren
/// ging, schickt ihn noch einmal – beim nächsten Abgleich, nicht nach einem
/// halben Jahr.
const erledigtAufheben = Duration(days: 180);

class Bibliothek {
  Bibliothek._(
    this.ordner,
    this.db,
    this.pfade,
    this.importe,
    this.modelle,
    this.bildwerkzeuge,
    ReverseGeocoder? ortsverzeichnis,
    this.protokoll,
    Vergabe? vergabe,
  ) {
    // Gelöschte Erkennungen: Die Zeile nimmt der Befehl, den Ausschnitt
    // räumt der Server hier auf – Geräte schicken nur den Befehl (#191).
    // Den Pfad liefert der Befehl: Ein neu gezeichneter Ausschnitt heisst
    // anders als `faces/<id>.jpg` (#459) und blieb sonst liegen.
    db.befehlsbeobachter.add((befehl, ergebnis) {
      final weg = switch ((befehl, ergebnis)) {
        (GesichtLoeschen(), final String pfad) => [pfad],
        (GesichterLoeschen(), final List<String> liste) => liste,
        _ => const <String>[],
      };
      for (final pfad in weg) {
        pfade.deletePermanently(pfad).catchError((Object _) {});
      }
      // Eingeschaltete Formatstapel: Die Messenger-Kopien (#513) erkennt
      // erst, wer die Bilddateien hat – der Befehl selbst stapelt nur die
      // Formate.
      if (befehl case FormateStapelnSetzen(an: true)) {
        _stapleKopienNebenher();
      }
    });
    final modellstand = ModelProcessingState(pfade.modelProcessingStateFile);
    auswertungen = Auswertungen(
      db: db,
      paths: pfade,
      modelle: modelle,
      bildwerkzeuge: bildwerkzeuge,
      abgebrochen: () => auswertungAbbrechen,
      vergabe: vergabe,
      // Die Herkunft jedes Ergebnisses: der Server, und je Modell, ob es
      // auf dem Beschleuniger rechnete (siehe FfiOnnxPlattform).
      rechner: Rechner.server(
        (datei) => switch (OnnxRuntimePlatform.instance) {
          final FfiOnnxPlattform f => f.anbieterFuer(datei),
          _ => 'CPU',
        },
      ),
      pipelineAktuell: (pipeline) async {
        final abdruck = ModelProcessingState.currentFingerprints()[pipeline];
        if (abdruck != null) await modellstand.markCurrent(pipeline, abdruck);
      },
    );
    nachbearbeitung = Nachbearbeitung(
      db: db,
      paths: pfade,
      importe: () => importe,
      auswertungen: auswertungen,
      ortsverzeichnis: () => ortsverzeichnis,
    );
  }

  /// Öffnet die Bibliothek in [ordner] oder legt sie an.
  ///
  /// Anders als die App mit Write-Ahead-Log: Auf dem Server lesen mehrere
  /// Anfragen, während eine schreibt, und im WAL warten Lesende nicht auf
  /// den Schreiber.
  ///
  /// [modelle] teilen sich alle Bibliotheken eines Servers – ein Modell
  /// liegt nur einmal im Speicher, gleich für wen es rechnet. Ohne Angabe
  /// sind keine eingerichtet, und die Auswertungen überspringen alles, was
  /// ein Modell braucht.
  static Future<Bibliothek> oeffne(
    Directory ordner, {
    Bildwerkzeuge bildwerkzeuge = const WerkzeugBildwerkzeuge(),
    Modelle? modelle,
    ReverseGeocoder? ortsverzeichnis,
    Vergabe? vergabe,
  }) async {
    await ordner.create(recursive: true);
    final datei = File(p.join(ordner.path, 'library.sqlite'));
    // Vor dem Umstufen eines älteren Schemas eine geprüfte Kopie (#789).
    // Scheitert sie, bleibt die Bibliothek zu, und der Grund steht im
    // Protokoll und unter „nichtGeoeffnet“ der Gesundheit.
    final db = await AppDatabase.oeffneMitKopie(
      datei,
      () => AppDatabase(
        AppDatabase.mitSperrwartezeit(
          NativeDatabase.createInBackground(
            datei,
            // Eigene Verbindungen zum Lesen: Mit nur einer wartete eine
            // Seite der Zeitleiste hinter jeder grossen Abfrage und bis zu
            // 5 Sekunden hinter dem Abzug für ein neues Gerät.
            readPool: 4,
            setup: (verbindung) {
              AppDatabase.bereiteVerbindungVor(verbindung);
              verbindung.execute('PRAGMA journal_mode = WAL');
            },
          ),
        ),
      ),
      beiKopie: (stufe) => stderr.writeln(
        'Kopie vor dem Umstufen von Schema $stufe: ${datei.path}',
      ),
    );
    final pfade = await StoragePaths.oeffne(
      Directory(p.join(ordner.path, 'library')),
    );
    // Jede Änderung mitschreiben – für die verbundenen Geräte (Stufe 2).
    // Neu bei jedem Öffnen: Eine Migration kann Tabellen neu angelegt und
    // ihre Trigger mitgenommen haben.
    final protokoll = Protokoll(db);
    await protokoll.richteEin(mitschreiben: -1);
    await protokoll.verdichte();
    // Welche Befehle schon ausgeführt sind – damit ein Gerät, dessen
    // Antwort verloren ging, denselben Befehl gefahrlos noch einmal
    // schicken kann.
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS pv_erledigt ('
      'kennung TEXT PRIMARY KEY, stand INTEGER NOT NULL, am INTEGER NOT NULL)',
    );
    final erledigtSpalten = await db
        .customSelect('PRAGMA table_info(pv_erledigt)')
        .get();
    if (!erledigtSpalten.any((r) => r.read<String>('name') == 'antwort')) {
      await db.customStatement(
        'ALTER TABLE pv_erledigt ADD COLUMN antwort TEXT',
      );
    }
    // Welche Fassung eines Videos vom Telefon schon über ihrem Clip liegt
    // (#769): Clip und Kennzeichen der Fotos-App, dazu die Prüfsumme der
    // Fassung. Neben dem Schema wie pv_erledigt; geht nicht an die Geräte.
    await db.customStatement(
      'CREATE TABLE IF NOT EXISTS pv_videofassung ('
      'clip TEXT NOT NULL, kennzeichen TEXT NOT NULL, '
      'fassung TEXT NOT NULL, am INTEGER NOT NULL, '
      'PRIMARY KEY (clip, kennzeichen))',
    );
    // Was älter ist als [erledigtAufheben], wiederholt kein Gerät mehr
    // (#594). Bis 3.84 blieb jede Zeile samt Antwort für immer – die Tabelle
    // wuchs mit jeder Bearbeitung und reiste in jedem Abzug und jeder
    // Sicherung mit.
    await db.customStatement('DELETE FROM pv_erledigt WHERE am < ?', [
      DateTime.now().subtract(erledigtAufheben).millisecondsSinceEpoch,
    ]);
    // Was eine neue Fassung zusätzlich als dieselbe Aufnahme erkennt, käme
    // sonst erst zusammen, wenn eine der Dateien neu hereinkommt (#365).
    // Ein zweiter Lauf ändert nichts. Nach dem Protokoll, damit die Geräte
    // es erfahren; ein Fehler darf das Öffnen nicht verhindern.
    if (await db.formateStapeln()) {
      try {
        await db.stapleFormate();
      } on Object catch (e) {
        stderr.writeln('Formatstapel beim Öffnen: $e');
      }
    }
    final bibliothek = Bibliothek._(
      ordner,
      db,
      pfade,
      // Grosse JPEG mit Ansichtsbild: Handy und Browser holen jedes Foto
      // über das Netz (#333).
      ImportService(
        db,
        pfade,
        bildwerkzeuge: bildwerkzeuge,
        ansichtsbilder: true,
      ),
      modelle ?? Modelle(),
      bildwerkzeuge,
      ortsverzeichnis,
      protokoll,
      vergabe,
    );
    // Was beim letzten Mal mitten im Tausch einer Bearbeitung endete
    // (#766): vorwärts oder zurück, bevor eine Anfrage die Aufnahme sieht.
    try {
      final n = await schliesseBearbeitungenAb(
        db: db,
        paths: pfade,
        importe: bibliothek.importe,
      );
      if (n > 0) stderr.writeln('$n unterbrochene Bearbeitungen abgeschlossen');
    } on Object catch (e) {
      stderr.writeln('Unterbrochene Bearbeitungen: $e');
    }
    // Messenger-Kopien (#513) aus demselben Grund, aber nebenher: Sie
    // brauchen Bildeinbettungen und Miniaturen, und der Server soll gleich
    // antworten. Geprüft wird nur, was seit dem letzten Lauf dazukam (#536).
    if (await db.formateStapeln()) bibliothek._stapleKopienNebenher();
    return bibliothek;
  }

  /// Sucht Messenger-Kopien und stapelt sie ([stapleMessengerKopien]),
  /// ohne darauf zu warten: was seit dem letzten Lauf dazukam, nach dem
  /// Umlegen des Schalters in der ganzen Bibliothek. Läufe kommen
  /// nacheinander, und [schliesse] wartet auf den laufenden.
  ///
  /// Ohne vorherigen Lauf beginnt er sofort, nicht erst in einer späteren
  /// Runde: Sonst setzte ein gleich folgendes [schliesse] erst
  /// [wirdGeschlossen], und der Lauf fiele still aus.
  ///
  /// Er läuft in der Zone, in der die Bibliothek geöffnet wurde, nicht in
  /// der des Befehls, der ihn anstösst: Befehle eines Geräts kommen im
  /// Stapel, jeder in einer Transaktion (`Abgleichsapi.befehle`), und drift
  /// schickt jede Abfrage aus deren Zone in diese Transaktion. Der Lauf
  /// schrieb so in eine längst abgeschlossene Transaktion, und die Kopien
  /// blieben trotz „gestapelt“ im Protokoll einzeln (#536).
  void _stapleKopienNebenher() {
    final vorher = _kopienlauf;
    _kopienlauf = _zone.run(() async {
      if (vorher != null) await vorher;
      if (wirdGeschlossen) return;
      try {
        // Erst, wenn der auslösende Befehl abgeschlossen ist: Im Stapel
        // eines Geräts steckt er beim Melden noch in dessen Transaktion.
        // Gelesen wird ausserhalb über den Lesepool, und der sieht nur
        // Abgeschlossenes – der Lauf las den Schalter noch als aus und
        // endete still. Eine leere Transaktion wartet auf die
        // Schreibverbindung.
        await db.transaction(() async {});
        await stapleMessengerKopien(db, pfade);
      } on Object catch (e) {
        if (!wirdGeschlossen) stderr.writeln('Messenger-Kopien: $e');
      }
    });
  }

  /// Die Zone, in der die Bibliothek geöffnet wurde – ausserhalb jeder
  /// Transaktion (siehe [_stapleKopienNebenher]).
  final Zone _zone = Zone.current;

  Future<void>? _kopienlauf;

  final Directory ordner;
  final AppDatabase db;
  final StoragePaths pfade;
  final ImportService importe;
  final Modelle modelle;

  /// Wandelt Bilder – für Vorschauen, die Auswertungen und das Herunterladen
  /// als JPEG (#210).
  final Bildwerkzeuge bildwerkzeuge;
  final Protokoll protokoll;
  late final Auswertungen auswertungen;
  late final Nachbearbeitung nachbearbeitung;

  /// Gesetzt, wenn die laufende Auswertung nach der aktuellen Aufnahme
  /// aufhören soll (siehe Auswertungsdienst).
  bool auswertungAbbrechen = false;

  /// Ab diesem Moment darf eine noch wartende Anfrage keinen weiteren
  /// Datenbankzugriff beginnen. Das ist insbesondere beim Long-Poll wichtig:
  /// der HTTP-Client kann schon fort sein, während dessen Handler noch lebt.
  bool wirdGeschlossen = false;

  /// Die Kennung der Aufnahme mit dieser Prüfsumme – für Dubletten, bei
  /// denen der Import nur „schon da“ meldet.
  Future<String?> kennungFuer(String pruefsumme) async =>
      (await (db.select(db.assets)
                ..where((t) => t.checksum.equals(pruefsumme))
                ..limit(1))
              .getSingleOrNull())
          ?.id;

  /// Ob die Aufnahme [id] verborgen ist: gesperrt oder im Papierkorb.
  ///
  /// Für Beiträge anderer, die als Dublette einer solchen Aufnahme
  /// ankommen (#426): Sie kommt dann nicht ins Album, und wer beigetragen
  /// hat, erfährt ihre Kennung nicht. Sonst stünde ein gesperrtes Foto
  /// des Besitzers im geteilten Album, ohne dass er es hineingelegt hat,
  /// und wäre nach dem Entsperren für alle Empfänger und Links zu sehen.
  Future<bool> verborgen(String id) async {
    final a = await db.assetById(id);
    return a != null && (a.isLocked || a.isTrashed);
  }

  /// Die Prüfsumme der Fassung [kennzeichen] des Clips [clip], die schon
  /// vom Telefon kam (#769); `null`, wenn keine.
  Future<String?> videofassung(String clip, String kennzeichen) async =>
      (await db
              .customSelect(
                'SELECT fassung FROM pv_videofassung '
                'WHERE clip = ? AND kennzeichen = ?',
                variables: [Variable(clip), Variable(kennzeichen)],
              )
              .getSingleOrNull())
          ?.read<String>('fassung');

  /// Merkt sich, dass die Fassung [fassung] (Prüfsumme) mit [kennzeichen]
  /// über dem Clip [clip] liegt (#769).
  Future<void> merkeVideofassung(
    String clip,
    String kennzeichen,
    String fassung,
  ) => db.customStatement(
    'INSERT OR REPLACE INTO pv_videofassung (clip, kennzeichen, fassung, am) '
    'VALUES (?, ?, ?, ?)',
    [clip, kennzeichen, fassung, DateTime.now().millisecondsSinceEpoch],
  );

  /// Zu jedem Clip in [clips] die zuletzt gemerkte Fassung, die noch in der
  /// Bibliothek liegt (#769): Kennzeichen, Prüfsumme und die Aufnahme, die
  /// sie trägt.
  Future<
    Map<String, ({String kennzeichen, String pruefsumme, String aufnahme})>
  >
  videofassungen(List<String> clips) async {
    final aus =
        <String, ({String kennzeichen, String pruefsumme, String aufnahme})>{};
    if (clips.isEmpty) return aus;
    final zeilen = await db
        .customSelect(
          'SELECT v.clip, v.kennzeichen, v.fassung, a.id FROM pv_videofassung v '
          'JOIN assets a ON a.checksum = v.fassung '
          'WHERE v.clip IN (${List.filled(clips.length, '?').join(', ')}) '
          'ORDER BY v.am',
          variables: [for (final c in clips) Variable(c)],
        )
        .get();
    for (final z in zeilen) {
      aus[z.read<String>('clip')] = (
        kennzeichen: z.read<String>('kennzeichen'),
        pruefsumme: z.read<String>('fassung'),
        aufnahme: z.read<String>('id'),
      );
    }
    return aus;
  }

  Future<void> schliesse() async {
    wirdGeschlossen = true;
    await _kopienlauf;
    await db.close();
  }
}
