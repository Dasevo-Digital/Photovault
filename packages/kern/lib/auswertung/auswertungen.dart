import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../berechne.dart';
import '../db/database.dart';
import '../protokoll.dart';
import '../services/ai_tagging_service.dart';
import '../services/asset_display_path.dart';
import '../services/bild_lesen.dart';
import '../services/bildwerkzeuge.dart';
import '../services/blur_detection.dart';
import '../services/clip_service.dart';
import '../services/embedding_codec.dart';
import '../services/eye_state_service.dart';
import '../services/face_clustering_service.dart';
import '../services/face_engine_service.dart';
import '../services/florence_captioning_service.dart';
import '../services/import_service.dart';
import '../services/jpeg_ohne_angaben.dart';
import '../services/regelpruefung.dart';
import '../services/search_filters.dart' show Aufnahmeherkunft;
import '../services/modell_halter.dart';
import '../services/ocr_service.dart';
import '../services/personenvorschlag.dart';
import '../services/storage_paths.dart';
import '../services/textstellen.dart';
import '../services/tiererkennung.dart';
import '../services/translation_service.dart';
import '../services/tresorreihe.dart';
import '../services/videostandbilder.dart';
import '../services/whisper_service.dart';
import 'fortschritt.dart';
import 'modelle.dart';
import 'herkunft.dart';
import 'kopienstapeln.dart';
import 'rechenhilfe.dart';

/// Die Stufen der Hintergrundanalyse nach dem Import – **in der
/// Reihenfolge ihres Ablaufs** (siehe [Auswertungen.stufe]). Jede
/// überspringt selbst die Aufnahmen, die sie schon hat, und tut nichts,
/// wenn ihr Modell fehlt; ein erneuter Durchgang ist deshalb gefahrlos.
///
/// Reihenfolge nach steigendem Aufwand: Zuerst das, was schnell fertig ist
/// und sofort nutzbar, zuletzt die Bildbeschreibung – die erzeugt ihren
/// Satz Wort für Wort und ist damit mit Abstand die teuerste Stufe.
///
/// Unschärfe, Gesichter und CLIP brauchen DASSELBE dekodierte Bild und
/// laufen deshalb als ein gemeinsamer Durchlauf ([bildanalyse]), der je
/// Foto nur einmal dekodiert. Die Bildbeschreibung bleibt eine eigene,
/// späte Stufe, obwohl sie dasselbe Bild bräuchte: Sie ist um ein
/// Vielfaches teurer als die anderen drei zusammen, und ein Abbruch nach
/// der halben Zeit soll die Bibliothek vollständig bis auf die
/// Bildbeschreibung ausgewertet zurücklassen, nicht zur Hälfte gar nicht.
///
/// Eine Aufzählung statt eines fertigen Namens: Der Kern kennt keine
/// Oberflächensprache. Den Namen gibt die App dazu.
enum Analysestufe {
  bildanalyse,

  /// Weitere Standbilder je Video, für Bildsuche und Gesichter – nach der
  /// Bildanalyse, weil sie dieselben Modelle braucht, und als eigene Stufe,
  /// weil ein langes Video so viel kostet wie viele Fotos.
  videobilder,
  texterkennung,

  /// Kein eigener CLIP-Schritt davor – die Einbettungen entstehen bereits
  /// in der Bildanalyse.
  schlagwoerter,

  /// Hunde, Katzen und Pferde (#542). Nach der Bildanalyse, weil die
  /// Vorauswahl ihre CLIP-Einbettungen liest, und vor der Bildbeschreibung,
  /// weil sie je Foto billiger ist: Den Erkenner sehen nur die Fotos, auf
  /// denen CLIP ein Tier vermutet.
  tiere,
  bildbeschreibung,

  /// Nach der Bildbeschreibung: Sie ist je Aufnahme billiger als ein Video
  /// mit Ton, und es gibt mehr Fotos als Videos.
  spracherkennung,

  /// Zuletzt, und das ist keine Nebensache: Die Gesichter entstehen erst in
  /// der Bildanalyse ganz oben. Wer früher fragt, fragt nach Gesichtern,
  /// die es noch nicht gibt.
  wiedererkennung,
}

/// Die Auswertungen einer Bibliothek: Gesichter, Bildinhalt (CLIP),
/// Schärfe, Text im Bild, Bildbeschreibung, Schlagwörter, Gesprochenes in
/// Videos und die Wiedererkennung benannter Personen – jede als Lauf über
/// die Aufnahmen, die noch offen sind, mit Fortschritt als Strom.
///
/// Dieselben Läufe in der App (über `LibraryState`) und auf dem Server
/// (Issue #86): Hier steht nichts, was eine Oberfläche braucht. Was von
/// der App abhängt, kommt herein – die Bildwerkzeuge der Plattform, die
/// allgemeine Schwelle der Gesichtserkennung, ein Abbruch und was nach
/// einem vollständigen Lauf mit neuen Modellen geschehen soll.
class Auswertungen {
  Auswertungen({
    required this.db,
    required this.paths,
    required this.modelle,
    Bildwerkzeuge? bildwerkzeuge,
    AiTaggingService? aiTaggingService,
    this._gesichtsschwelle,
    bool Function()? abgebrochen,
    this.pipelineAktuell,
    Rechner? rechner,
    this.vergabe,
  }) : rechner = rechner ?? Rechner.hier(),
       bildwerkzeuge = bildwerkzeuge ?? Bildwerkzeuge.standard,
       aiTaggingService = aiTaggingService ?? AiTaggingService(),
       abgebrochen = abgebrochen ?? (() => false);

  /// Die allgemeine Schwelle, solange niemand eine andere einstellt.
  static const standardGesichtsschwelle = 0.363;

  final AppDatabase db;
  final StoragePaths paths;
  final Modelle modelle;
  final Bildwerkzeuge bildwerkzeuge;
  final AiTaggingService aiTaggingService;

  /// Die allgemeine Schwelle der Gesichtserkennung, wie sie gerade gilt:
  /// die mitgegebene, sonst die der Bibliothek, wie sie der letzte Lauf
  /// gelesen hat (siehe [_schwelleLesen]).
  double gesichtsschwelle() =>
      _gesichtsschwelle?.call() ?? _gelesen ?? standardGesichtsschwelle;

  final double Function()? _gesichtsschwelle;
  double? _gelesen;

  /// Liest die eingestellte Schwelle aus der Bibliothek, wenn keine
  /// mitgegeben wurde (#626).
  ///
  /// Der Server gibt keine mit, und dort galt deshalb immer 0,363 – gleich,
  /// was eingestellt war. An der echten Bibliothek stand der Regler auf
  /// 0,55, und der Server schlug für ein Kleinkind 122 Gesichter vor, die
  /// tiefsten bei 0,385.
  Future<void> _schwelleLesen() async {
    if (_gesichtsschwelle == null) {
      _gelesen = await db.faceSimilarityThresholdWert();
    }
  }

  /// Ob ein laufender Durchgang aufhören soll.
  final bool Function() abgebrochen;

  /// Was geschieht, wenn ein Lauf über alle Aufnahmen mit den aktuellen
  /// Modellen fertig ist (siehe ModelProcessingState).
  final Future<void> Function(String pipeline)? pipelineAktuell;

  /// Wer rechnet – für die Herkunft jedes Ergebnisses (siehe
  /// [Ergebnisart]).
  final Rechner rechner;

  /// Auf dem Server: wer gerade an welcher Aufnahme rechnet (siehe
  /// [Vergabe]). Die eigenen Läufe nehmen eine Aufnahme wie ein Rechner,
  /// damit nie beide dieselbe rechnen.
  final Vergabe? vergabe;

  bool _nimm(Rechenart art, String aufnahme) =>
      vergabe?.nimm(art, aufnahme) ?? true;

  void _gib(Rechenart art, String aufnahme) => vergabe?.gib(art, aufnahme);

  /// [modell] und [beschleuniger] nur, wenn nicht die Modelle der Art
  /// rechneten – die Texterkennung auf dem Mac etwa macht Apples Vision.
  Future<void> _vermerke(
    String assetId,
    Ergebnisart art, {
    String? modell,
    String? beschleuniger,
  }) => db.vermerkeHerkunft(
    assetId,
    art.name,
    modell: modell ?? art.modell,
    geraet: rechner.geraet,
    beschleuniger: beschleuniger ?? rechner.beschleuniger(art),
  );

  Future<void> _pipelineAktuell(String pipeline) async =>
      pipelineAktuell?.call(pipeline);

  /// Legt ab, was für [assetId] errechnet wurde – nur, solange die
  /// Aufnahme offen ist: weder gesperrt noch gelöscht noch im Papierkorb.
  /// Gibt zurück, ob [ablegen] lief.
  ///
  /// **Mit dem Stand von jetzt, nicht vom Beginn des Laufs (#430).** Ein
  /// Lauf rechnet mit der Liste, die er zu Beginn abfragte, und das
  /// Dekodieren und Rechnen dauert. Wurde ein Foto in der Zwischenzeit
  /// gesperrt, legte die Gesichtserkennung ihre Ausschnitte im Klartext in
  /// das gesperrte Foto, und jedes spätere Entsperren scheiterte an ihnen;
  /// Einbettungen, erkannter Text und Beschreibungen standen wieder in der
  /// Datenbank, die das Sperren gerade geleert hatte. Für den Papierkorb gilt
  /// dieselbe Regel wie bei der Auswahl jeder Stufe: Was dort liegt, wird
  /// nicht ausgewertet. Verworfen wird nur, nichts vermerkt – kommt das Foto
  /// zurück, sieht der nächste Lauf es wieder.
  ///
  /// Prüfen und Ablegen laufen in der [inTresorreihe], damit kein Sperren
  /// dazwischenkommt. Am Server gibt es kein Sperren; dort kostet es eine
  /// Abfrage je Ergebnis.
  Future<bool> inOffeneAufnahme(
    String assetId,
    Future<void> Function() ablegen,
  ) => inTresorreihe(paths, () async {
    final a = await db.assetById(assetId);
    if (a == null || a.isLocked || a.isTrashed) return false;
    await ablegen();
    return true;
  });

  ModellHalter<FaceEngineService> get faceEngineHalter =>
      modelle.faceEngineHalter;
  ModellHalter<EyeStateService> get eyeStateHalter => modelle.eyeStateHalter;
  ModellHalter<ClipService> get clipBildHalter => modelle.clipBildHalter;
  ModellHalter<ClipService> get clipTextHalter => modelle.clipTextHalter;
  ModellHalter<FlorenceCaptioningService> get captioningHalter =>
      modelle.captioningHalter;
  ModellHalter<WhisperService> get spracherkennungHalter =>
      modelle.spracherkennungHalter;
  ModellHalter<TranslationService> get uebersetzungEnDeHalter =>
      modelle.uebersetzungEnDeHalter;
  ModellHalter<TranslationService> get uebersetzungDeEnHalter =>
      modelle.uebersetzungDeEnHalter;
  ModellHalter<OcrService> get ocrHalter => modelle.ocrHalter;
  ModellHalter<Tiererkennung> get tierHalter => modelle.tierHalter;

  /// Der Lauf einer Stufe der Hintergrundanalyse (siehe [Analysestufe]).
  /// [backfillClipEmbeddings] gehört nicht dazu – es bleibt für den Aufruf
  /// von Hand.
  ///
  /// Nach jeder Stufe prüft sie, ob eine Aufnahme mit neuer Bildeinbettung
  /// eine Messenger-Kopie ist ([kopienNachpruefen]) – auch nach einer Stufe,
  /// die selbst nichts zu tun hatte: Am Server liefern die Einbettungen oft
  /// verbundene Rechner.
  Stream<ImportProgress> stufe(Analysestufe stufe) async* {
    yield* switch (stufe) {
      Analysestufe.bildanalyse => bildinhaltsAnalyse(),
      Analysestufe.videobilder => backfillVideobilder(),
      Analysestufe.texterkennung => backfillOcrText(),
      Analysestufe.schlagwoerter => backfillAiTags(onlyUntagged: true),
      Analysestufe.tiere => backfillTiere(),
      Analysestufe.bildbeschreibung => _beschreibungenUndUebersetzung(),
      Analysestufe.spracherkennung => transkribiereVideos(),
      Analysestufe.wiedererkennung => backfillWiedererkennung(),
    };
    await kopienNachpruefen();
  }

  /// Die Bildbeschreibung und danach, wenn eingeschaltet, die deutsche
  /// Fassung der schon vorhandenen Sätze (#520). Ohne den zweiten Schritt
  /// blieben auf einem Server alle Beschreibungen englisch, die vor dem
  /// Einschalten entstanden sind: Die Übersetzung von Hand anzustossen geht
  /// nur am Rechner. Ist alles übersetzt, kostet der Schritt eine Abfrage.
  Stream<ImportProgress> _beschreibungenUndUebersetzung() async* {
    yield* backfillCaptions();
    if (await db.uebersetzeBeschreibungen()) {
      yield* uebersetzeBildbeschreibungen();
    }
  }

  /// Prüft die Aufnahmen, die seit dem letzten Mal eine Bildeinbettung
  /// bekommen haben, auf Messenger-Kopien und stapelt sie (#513, siehe
  /// [stapleMessengerKopien]). Ein Fehler darf die Auswertung nicht
  /// aufhalten.
  Future<void> kopienNachpruefen() async {
    final neu = db.nimmNeueEinbettungen();
    if (neu.isEmpty) return;
    try {
      await stapleMessengerKopien(db, paths, nur: neu);
    } on Object catch (e) {
      protokoll('Messenger-Kopien nicht geprüft: $e');
    }
  }

  /// Datei, die tatsächlich dekodiert werden kann: die konvertierte
  /// Vorschau, falls das Originalformat (HEIC/DNG & Co.) von Flutter bzw.
  /// dem `image`-Paket nicht direkt gelesen werden kann – sonst das
  /// Original selbst, auch neben dem Ansichtsbild eines JPEG (#333, siehe
  /// [lesbarerPfad]).
  File decodableFile(AssetData asset) => paths.absolute(lesbarerPfad(asset));

  /// Lädt und dekodiert das Bild eines Assets einmalig – wird sowohl für
  /// die Gesichtserkennung als auch für die CLIP-Einbettung wiederverwendet
  /// (siehe `LibraryState._postProcessNewAsset`), statt dieselbe JPEG/HEIC-Vorschau für
  /// jeden Verarbeitungsschritt erneut von der Platte zu lesen und zu
  /// dekodieren. Gibt `null` zurück, wenn die Datei fehlt oder nicht
  /// dekodierbar ist (z.B. beschädigt).
  ///
  /// Liess sich die Datei lesen, aber nicht dekodieren, wird das vermerkt
  /// (#523): Danach übergehen alle Stufen die Aufnahme, bis eine neue
  /// Vorschau entsteht – statt bei jedem Lauf erneut daran zu scheitern.
  /// Eine Datei, die gerade fehlt (Laufwerk nicht da, noch nicht geladen),
  /// sagt dagegen nichts über das Bild und wird nicht vermerkt.
  Future<img.Image?> decodeAsset(AssetData asset) async {
    final Uint8List bytes;
    try {
      bytes = await decodableFile(asset).readAsBytes();
    } catch (_) {
      return null;
    }
    try {
      final bild = await berechne(decodeImageBytes, bytes);
      if (bild != null) return bild;
    } catch (_) {
      // Ein Fehler beim Dekodieren selbst (etwa zu wenig Speicher) kann
      // vorübergehend sein – nicht vermerken.
      return null;
    }
    final pfad = lesbarerPfad(asset);
    protokoll(
      '${asset.originalFileName} lässt sich nicht als Bild lesen ($pfad); '
      'die Auswertungen übergehen es bis zu einer neuen Vorschau.',
    );
    try {
      await db.vermerkeNichtDekodierbar(
        asset.id,
        pfad: pfad,
        geraet: rechner.geraet,
      );
    } catch (_) {
      // Ohne Vermerk wird es beim nächsten Lauf eben noch einmal versucht.
    }
    return null;
  }

  /// Führt die Gesichtserkennung für ein Asset aus, dessen Bild bereits
  /// dekodiert vorliegt (siehe `LibraryState._postProcessNewAsset`, wo dasselbe Bild auch
  /// für die CLIP-Einbettung dekodiert wird), und markiert es als gescannt.
  ///
  /// [decoded] darf `null` sein (z.B. wenn die Datei beschädigt ist) – dann
  /// werden schlicht keine Gesichter gefunden, das Asset aber trotzdem als
  /// gescannt markiert (kein endloses Wiederholen bei kaputten Dateien).
  ///
  /// [deleteExistingUnassigned] löscht vorher alle noch nicht einer Person
  /// zugeordneten Gesichter dieses Assets (relevant beim "alle Fotos erneut
  /// scannen", damit sich Erkennungen nicht endlos aufsummieren) – bereits
  /// manuell zugeordnete Gesichter bleiben davon unberührt.
  Future<void> scanFacesForDecodedAsset(
    AssetData asset,
    img.Image? decoded, {
    required FaceEngineService engine,
    EyeStateService? eyeState,
    required bool deleteExistingUnassigned,
  }) async {
    // **Ohne Bild wird gar nichts angefasst.** Nicht die vorhandenen
    // Gesichter gelöscht, und vor allem nicht der Vermerk „gescannt"
    // gesetzt. Bis Fassung 2.5 stand dieser Vermerk am Ende des Rumpfes,
    // ausserhalb der `decoded != null`-Prüfung: Liess sich ein Foto nicht
    // dekodieren, galt es danach trotzdem als gescannt – und der Modus
    // „nur Fehlende" ging für immer daran vorbei, auch bei der
    // Hintergrundanalyse. Ein Lauf, der an beschädigten Dateien
    // vorbeirauscht und „fertig" meldet, ist genau die Art Ergebnis, der
    // man nicht ansieht, dass sie keines ist.
    //
    // (An der Prüfbibliothek hatte der Fehler noch nichts angerichtet:
    // Kein Foto war als gescannt vermerkt, ohne dass Unschärfe und
    // Einbettung – die dasselbe dekodierte Bild brauchen – dastanden.)
    //
    // Die Videohälfte eines Live Photos zeigt dieselben Gesichter wie ihr
    // Standbild (#226). Vor der Prüfung auf das Bild: Als durchsucht
    // vermerkt wird sie auch dann, wenn sich ihr Vorschaubild nicht lesen
    // lässt – sonst bliebe sie als offene Arbeit stehen, die nie erledigt
    // wird. Gefunden wird ohnehin nichts.
    if (istLivePhotoVideo(asset)) {
      await db.markFacesScanned([asset.id]);
      return;
    }

    // „Nicht mehr nach Gesichtern durchsuchen“ gilt für jeden Weg hierher,
    // nicht nur für die Auswahl der Gesichtssuche (assetsForFaceScan). Die
    // Stufe Videobilder kam früher daran vorbei und suchte auf jedem
    // Standbild eines ausgenommenen Videos nach Gesichtern.
    if (asset.faceScanExcluded) return;

    // Ein früher Ausstieg und keine Bedingung um den Vermerk herum, damit
    // die Regel baulich gilt und nicht an einer Stelle hängt, die beim
    // nächsten Umbau mitwandern muss.
    if (decoded == null) return;

    if (deleteExistingUnassigned) {
      // Die Ausschnitte der gelöschten Zeilen müssen mit weg. Sonst
      // hinterlässt jedes „alle Fotos erneut scannen" den kompletten alten
      // Bestand als Dateien ohne Datenbankzeile – siehe
      // [AppDatabase.deleteUnassignedFacesForAsset].
      for (final pfad in await db.deleteUnassignedFacesForAsset(asset.id)) {
        await paths.deletePermanently(pfad);
      }
    }

    // Wo schon ein Gesicht steht, entsteht kein zweites – siehe
    // [GesichterSpeichern.belegteGesichtsstellen]. Das Löschen oben
    // verschont benannte und beiseitegelegte Gesichter, die Erkennung
    // findet ihre Stellen aber wieder.
    final belegteBoxen = await belegteGesichtsstellen(asset.id);

    // Erkennen und Eintragen in zwei Schritten – dieselben, mit denen ein
    // Rechner für den Server rechnet und der Server einträgt (siehe
    // rechenhilfe.dart). So entsteht ein Gesicht auf beiden Wegen gleich.
    try {
      final funde = await erkenneGesichter(
        decoded,
        engine,
        eyeState,
        auslassen: belegteBoxen,
      );
      if (await speichereGesichter(asset, funde)) {
        await _vermerke(asset.id, Ergebnisart.gesichter);
      }
    } catch (e) {
      protokoll(
        'Gesichtserkennung fehlgeschlagen für ${asset.originalFileName}: $e',
      );
    }
  }

  /// Dekodiert das Bild eines Assets und führt die Gesichtserkennung aus –
  /// für Aufrufer, die (anders als `LibraryState._postProcessNewAsset`) noch kein
  /// dekodiertes Bild vorliegen haben (manueller Rescan über die Werkzeuge).
  Future<void> _scanFacesForAsset(
    AssetData asset, {
    required FaceEngineService engine,
    EyeStateService? eyeState,
    required bool deleteExistingUnassigned,
  }) async {
    final decoded = await decodeAsset(asset);
    await scanFacesForDecodedAsset(
      asset,
      decoded,
      engine: engine,
      eyeState: eyeState,
      deleteExistingUnassigned: deleteExistingUnassigned,
    );
  }

  /// Manueller (Re-)Scan der Gesichtserkennung, z.B. nachdem das YuNet-Modell
  /// erst nachträglich installiert wurde oder ein Erkennungs-Bug (wie die
  /// BGR/RGB-Verwechslung) behoben wurde.
  ///
  /// [onlyNewPhotos] = true: nur Fotos, die noch nie gescannt wurden.
  /// [onlyNewPhotos] = false: ALLE Fotos erneut scannen (dauert entsprechend
  /// länger bei großen Bibliotheken).
  Stream<ImportProgress> rescanFaces({required bool onlyNewPhotos}) async* {
    // Erst die Arbeit ermitteln, dann die Modelle holen – siehe
    // [bildinhaltsAnalyse].
    final assets = await db.assetsForFaceScan(onlyNew: onlyNewPhotos);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final engine = await faceEngineHalter.leihen();
    if (engine == null) {
      yield ImportProgress(0, 0);
      return;
    }
    var failed = false;
    try {
      final eyeState = await eyeStateHalter.leihen();
      try {
        var done = 0;
        yield ImportProgress(0, assets.length);
        for (final asset in assets) {
          try {
            await _scanFacesForAsset(
              asset,
              engine: engine,
              eyeState: eyeState,
              deleteExistingUnassigned: !onlyNewPhotos,
            );
          } catch (e) {
            failed = true;
            protokoll(
              'Gesichtserkennung fehlgeschlagen für '
              '${asset.originalFileName}: $e',
            );
          }
          done++;
          yield ImportProgress(
            done,
            assets.length,
            currentFile: asset.originalFileName,
          );
        }
      } finally {
        if (eyeState != null) eyeStateHalter.zurueckgeben();
      }
    } finally {
      faceEngineHalter.zurueckgeben();
    }
    if (!onlyNewPhotos && !failed) {
      await _pipelineAktuell('faces');
    }
  }

  /// Wertet **weitere Standbilder** eines Videos aus – bisher war ein
  /// Video ein einziges Bild.
  ///
  /// **Was daran fehlte.** Seit der 6. Vergleichsauflage haben 428 von 429
  /// Videos eine Einbettung für die Suche und Schlagwörter. Alles davon
  /// stammt aus dem einen Standbild, das seit dem Import auf der Platte
  /// liegt. Bei einem Live-Photo-Fetzen von zwei Sekunden ist das das
  /// ganze Video; bei neun Minuten – so lang ist das längste in der
  /// echten Bibliothek – ist es eine Stichprobe von 0,2 Promille.
  ///
  /// ```
  /// 429 Videos, 186 Minuten
  ///   unter 10 s     208   ein Bild reicht
  ///   ab 10 s        219   ein Bild reicht nicht
  /// ```
  ///
  /// Die Bilder werden **nicht aufgehoben**. Sie entstehen, gehen durch
  /// die Modelle und werden verworfen; was bleibt, sind die Einbettungen,
  /// die Schlagwörter und die Gesichtsausschnitte, die die
  /// Gesichtserkennung ohnehin selbst schreibt. Fünf Bilder je Video auf
  /// der Platte wären an dieser Bibliothek rund 340 MB für nichts.
  ///
  /// Die zusätzlichen Einbettungen gehen in eine **eigene** Tabelle: Die
  /// Duplikatsuche und die Serienerkennung fragen „welche Aufnahme sieht
  /// wem ähnlich" und fänden bei fünf Zeilen je Video fünfmal dasselbe
  /// Video (siehe [Videoeinbettungen]).
  /// Sucht zu jedem noch namenlosen Gesicht die Person, die es sein
  /// koennte – und **schlaegt sie nur vor**.
  ///
  /// **Warum es diesen Lauf braucht.** Die Rechnung dafuer gibt es seit
  /// langem ([personenvorschlag]), aufgerufen wurde sie an genau drei
  /// Stellen: Vollbild, Info-Blatt, Gesichter-Durchsicht. Alle drei
  /// setzen voraus, dass jemand ein Gesicht **anschaut**. Nach einem
  /// Import lagen die neuen Gesichter deshalb einfach da. An der echten
  /// Bibliothek endete das damit, dass 14.065 Gesichter von Hand
  /// beiseitegelegt wurden – die Warteschlange war nicht abgearbeitet,
  /// sondern weggeraeumt.
  ///
  /// **Und warum nur vorschlagen.** Ein falscher Vorschlag, den jemand
  /// wegklickt, kostet Zeit; einer, den jemand uebersieht und bestaetigt,
  /// kostet eine falsche Zuordnung – und die faellt spaeter niemandem
  /// mehr auf. Zugeordnet wird deshalb erst nach Zustimmung.
  ///
  /// Gerechnet wird gegen die Kerne der benannten Personen, mit der
  /// **persoenlichen** Schwelle jeder Person: Darin steckt, was aus
  /// frueheren Zustimmungen und Ablehnungen gelernt wurde.
  Stream<ImportProgress> backfillWiedererkennung({
    bool alle = false,
    bool beiseite = false,
  }) async* {
    await _schwelleLesen();
    // Was ein früherer Lauf mit einer tieferen Schwelle vorgeschlagen hat,
    // gilt nicht mehr, sobald sie höher steht – es stünde sonst weiter in
    // der Warteschlange, als hätte die Erkennung es eben gefunden.
    await db.verwirfVorschlaegeUnterSchwelle(gesichtsschwelle());
    final gesichter = await db.gesichterFuerWiedererkennung(
      alle: alle,
      beiseite: beiseite,
    );
    if (gesichter.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }

    // Die Kerne einmal fuer den ganzen Lauf. Sie je Gesicht neu zu
    // bilden hiesse, 2366 Einbettungen zehntausendfach zu mitteln.
    final roh = await db.einbettungenZugeordneterGesichter();
    final leute = {for (final p in await db.select(db.people).get()) p.id: p};
    final kerne = personenkerne([
      for (final e in roh)
        if (leute.containsKey(e.personId))
          (personId: e.personId, vektor: floatsFromEmbeddingBlob(e.vektor)),
    ]);
    if (kerne.isEmpty) {
      // Ohne eine einzige benannte Person gibt es nichts zu vergleichen.
      // Die Marke trotzdem zu setzen waere falsch: Sobald die erste
      // Person benannt ist, gehoeren diese Gesichter wieder in den Lauf.
      yield ImportProgress(0, 0);
      return;
    }

    var done = 0;
    var gefunden = 0;
    yield ImportProgress(0, gesichter.length);
    final ergebnisse = <({String faceId, String? personId, double? wert})>[];
    for (final gesicht in gesichter) {
      final einbettung = gesicht.embedding;
      if (einbettung != null) {
        final treffer = besterTreffer(
          floatsFromEmbeddingBlob(einbettung),
          kerne,
          schwelleFuer: (id) {
            final person = leute[id];
            return person == null
                ? gesichtsschwelle()
                : schwelleFuerPerson(person);
          },
        );
        if (treffer != null) gefunden++;
        ergebnisse.add((
          faceId: gesicht.id,
          personId: treffer?.personId,
          wert: treffer?.aehnlichkeit,
        ));
      }
      done++;
      // Blockweise sichern statt erst am Ende: Wer den Lauf nach der
      // Haelfte abbricht, soll die Haelfte behalten – und ein Abbruch
      // geschieht hier ueber das Abbestellen des Stroms, mitten in der
      // Schleife.
      if (done % 200 == 0) {
        await db.merkeVorschlaege(ergebnisse, uebernehmen: false);
        ergebnisse.clear();
        yield ImportProgress(done, gesichter.length, getan: gefunden);
      }
    }
    await db.merkeVorschlaege(ergebnisse, uebernehmen: false);
    await _uebernimmVonSelbst();
    yield ImportProgress(done, gesichter.length, getan: gefunden);
  }

  /// Was die Bibliothek von selbst übernehmen lässt (`vorschlaegeAutomatisch
  /// Ab`): erst ganze Gruppen, in denen jeder Treffer auf dieselbe Person
  /// zeigt (#282, siehe [AppDatabase.uebernimmEinigeGruppen]), dann die
  /// sicheren einzelnen. In dieser Reihenfolge, weil ein sicheres Gesicht
  /// die Gruppe trägt – einzeln vorab übernommen, fehlte es ihr.
  ///
  /// Über alle offenen Vorschläge, nicht nur die dieses Laufs: Brach ein
  /// früherer Lauf ab, holt der nächste das Übernehmen nach. Gruppiert
  /// wird nur, was einen Vorschlag hat – meist ein paar Hundert Gesichter,
  /// nicht die Tausende ohne –, mit der allgemeinen Schwelle.
  Future<void> _uebernimmVonSelbst() async {
    if (await db.vorschlaegeAutomatischAbWert() == null) return;
    final offen = await db.offeneVorschlaegeMitEinbettung();
    if (offen.isEmpty) return;
    if (offen.length >= 2) {
      final gruppen = await berechne(
        clusterFaces,
        FaceClusterInput({
          for (final f in offen) f.id: floatsFromEmbeddingBlob(f.embedding!),
        }, gesichtsschwelle()),
      );
      await db.uebernimmEinigeGruppen(gruppen);
    }
    await db.uebernimmSichereVorschlaege([for (final f in offen) f.id]);
  }

  /// Wie viele Aufnahmen die Tiersuche auf einmal lädt (#596).
  static const tiersucheSeite = 200;

  /// Wie lange die Tiersuche auf die Bildeinbettung eines Fotos wartet,
  /// bevor sie es ohne Vorauswahl durchsucht (#596).
  static const clipWartezeit = Duration(days: 3);

  /// Sucht auf den Fotos, die noch niemand nach Tieren durchsucht hat,
  /// nach Hunden, Katzen und Pferden (#542) und legt je Tier einen Fund
  /// an: Kasten, Ausschnitt, Einbettung. Benannt wird von Hand (siehe
  /// befehle/tiere.dart); vorgeschlagen wird in der Oberfläche aus den
  /// Einbettungen.
  ///
  /// **Zuerst die Vorauswahl** ([Tierschranke]): Wo CLIP kein Tier
  /// vermutet, wird das Foto nicht einmal dekodiert, nur als durchsucht
  /// vermerkt. Fehlt die Bildeinbettung noch, obwohl CLIP da ist (am
  /// Server rechnet sie vielleicht gerade ein Rechner), bleibt das Foto für
  /// den nächsten Lauf liegen. Ohne CLIP sieht der Erkenner jedes Foto.
  ///
  /// **Benannte und beiseitegelegte Funde bleiben.** Wird ein Foto noch
  /// einmal durchsucht (neues Modell, zurückgeholte Sicherung), gehen nur
  /// die offenen Funde, und wo schon ein Fund steht, entsteht kein zweiter.
  ///
  /// **Seitenweise (#596):** zuerst nur die Kennungen, dann je
  /// [tiersucheSeite] Aufnahmen mit Zeile und Einbettung.
  Stream<ImportProgress> backfillTiere() async* {
    final kennungen = await db.kennungenFuerTiersuche();
    if (kennungen.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final erkennung = await tierHalter.leihen();
    if (erkennung == null) {
      yield ImportProgress(0, 0);
      return;
    }
    final clipDa = clipBildHalter.installiert;
    Tierschranke? schranke;
    if (clipTextHalter.installiert) {
      try {
        final text = await clipTextHalter.leihen();
        if (text != null) {
          try {
            schranke = await Tierschranke.aus(text.embedText);
          } finally {
            clipTextHalter.zurueckgeben();
          }
        }
      } catch (e) {
        // Ohne Vorauswahl ist es nur langsamer, nicht falsch.
        protokoll('Tiersuche ohne Vorauswahl: $e');
      }
    }
    try {
      var done = 0;
      var gefunden = 0;
      yield ImportProgress(0, kennungen.length);
      seiten:
      for (var i = 0; i < kennungen.length; i += tiersucheSeite) {
        if (abgebrochen()) break;
        final seite = kennungen.sublist(
          i,
          math.min(i + tiersucheSeite, kennungen.length),
        );
        final kandidaten = await db.aufnahmenFuerTiersuche(nur: seite);
        // Inzwischen erledigt, gelöscht oder gesperrt: zählt als getan.
        done += seite.length - kandidaten.length;
        for (final (:asset, :bildvektor) in kandidaten) {
          if (abgebrochen()) break seiten;
          try {
            gefunden += await _tierkandidat(
              asset,
              bildvektor,
              erkennung,
              schranke: schranke,
              clipDa: clipDa,
            );
          } catch (e) {
            protokoll(
              'Tiersuche fehlgeschlagen für ${asset.originalFileName}: $e',
            );
          }
          done++;
          yield ImportProgress(
            done,
            kennungen.length,
            currentFile: asset.originalFileName,
            getan: gefunden,
          );
        }
      }
    } finally {
      tierHalter.zurueckgeben();
    }
  }

  /// Ein Foto der Tiersuche: Vorauswahl, Dekodieren, Suchen. Gibt zurück,
  /// wie viele Tiere neu dazukamen.
  Future<int> _tierkandidat(
    AssetData asset,
    Float32List? bildvektor,
    Tiererkennung erkennung, {
    required Tierschranke? schranke,
    required bool clipDa,
  }) async {
    if (schranke != null && bildvektor != null) {
      if (!schranke.laesstDurch(bildvektor)) {
        await inOffeneAufnahme(
          asset.id,
          () => _vermerke(asset.id, Ergebnisart.tiere),
        );
        return 0;
      }
    } else if (clipDa &&
        bildvektor == null &&
        DateTime.now().difference(asset.importedAt) < clipWartezeit) {
      // Die Einbettung kommt wohl noch (am Server rechnet sie vielleicht
      // gerade ein Rechner). Länger als [clipWartezeit] nicht (#596): Ein
      // Foto, an dem CLIP scheitert, blieb sonst für immer offen und der
      // Zähler der Tiersuche nie bei null. Dann sieht der Erkenner es eben
      // ohne Vorauswahl.
      return 0;
    }
    final bild = await decodeAsset(asset);
    if (bild == null) return 0;
    return _sucheTiere(asset, bild, erkennung);
  }

  /// Sucht auf [bild] (dem dekodierten Bild von [asset]) nach Tieren und
  /// legt die neuen Funde ab. Gibt zurück, wie viele es sind.
  Future<int> _sucheTiere(
    AssetData asset,
    img.Image bild,
    Tiererkennung erkennung,
  ) async {
    final boxen = await erkennung.erkenne(bild);
    final bleiben = [
      for (final f in await db.tierfundeAufAufnahme(asset.id))
        if (f.tierId != null || f.beiseite) f,
    ];
    final neu = <({String id, Tierbox box, img.Image bild, Float32List v})>[];
    for (final box in boxen) {
      if (bleiben.any(
        (f) => box.ueberlappung(f.boxX, f.boxY, f.boxW, f.boxH) > 0.5,
      )) {
        continue;
      }
      final ausschnitt = tierAusschnitt(bild, box);
      neu.add((
        id: const Uuid().v4(),
        box: box,
        bild: tierausschnittZumAblegen(ausschnitt),
        v: await erkennung.einbetten(ausschnitt),
      ));
    }
    await inOffeneAufnahme(asset.id, () async {
      for (final pfad in await db.loescheOffeneTierfunde(asset.id)) {
        try {
          await paths.deletePermanently(pfad);
        } catch (_) {
          // Ein Rest bleibt liegen; die Integritätsprüfung findet ihn.
        }
      }
      final zeilen = <TierfundeCompanion>[];
      for (final n in neu) {
        final pfad = paths.tierRelativePath(n.id);
        final datei = paths.absolute(pfad);
        await datei.parent.create(recursive: true);
        await datei.writeAsBytes(jpegOhneAngaben(n.bild, quality: 85));
        zeilen.add(
          TierfundeCompanion.insert(
            id: n.id,
            assetId: asset.id,
            art: n.box.art.name,
            sicherheit: n.box.sicherheit,
            boxX: n.box.x,
            boxY: n.box.y,
            boxW: n.box.w,
            boxH: n.box.h,
            ausschnitt: Value(pfad),
            einbettung: Value(blobFromEmbeddingFloats(n.v)),
          ),
        );
      }
      await db.legeTierfundeAn(zeilen);
      await _vermerke(asset.id, Ergebnisart.tiere);
    });
    return neu.length;
  }

  Stream<ImportProgress> backfillVideobilder({bool alle = false}) async* {
    final videos = await db.assetsFuerVideobilder(alle: alle);
    if (videos.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    // Erst die Arbeit ermitteln, dann die Modelle holen – siehe
    // [bildinhaltsAnalyse].
    final clipBild = await clipBildHalter.leihen();
    final clipText = await clipTextHalter.leihen();
    try {
      final gesichter = await faceEngineHalter.leihen();
      try {
        final augenzustand = gesichter != null
            ? await eyeStateHalter.leihen()
            : null;
        try {
          final vokabular = await db.aiTagVocabularyTerms();
          var done = 0;
          var bilder = 0;
          yield ImportProgress(0, videos.length);
          final ohneArbeit = <String>[];

          for (final video in videos) {
            final stellen = videostandbildstellen(video.durationSeconds);
            if (stellen.isEmpty) {
              // Zu kurz – und das ist ein Ergebnis, kein offener Posten.
              ohneArbeit.add(video.id);
            } else {
              try {
                final neue = <({double stelle, Uint8List vector})>[];
                // Erst am Ende abgelegt, und nur in ein offenes Video
                // (#430): Die Standbilder kosten Sekunden je Stelle.
                final kiBegriffe = <String>{};
                for (final stelle in stellen) {
                  final bild = await bildwerkzeuge.generateVideoThumbnail(
                    (await paths.bereit(video.relativePath)),
                    maxDimension: videoStandbildKante,
                    anteil: stelle,
                  );
                  if (bild == null) continue;
                  final dekodiert = await berechne(
                    img.decodeJpg,
                    bild.jpegBytes,
                  );
                  if (dekodiert == null) continue;
                  bilder++;

                  if (clipBild != null) {
                    final vektor = await clipBild.embedImage(dekodiert);
                    neue.add((
                      stelle: stelle,
                      vector: blobFromEmbeddingFloats(vektor),
                    ));
                    if (clipText != null) {
                      kiBegriffe.addAll(
                        await aiTaggingService.suggestTags(
                          clipText,
                          vektor,
                          vokabular,
                          insEnglische: insEnglische,
                        ),
                      );
                    }
                  }
                  if (gesichter != null) {
                    // Wer im Video stillsteht, ist auf jedem Standbild an
                    // derselben Stelle und soll trotzdem einmal in der
                    // Bibliothek stehen – belegte Stellen lässt der Scan
                    // aus. Wer sich bewegt hat, bekommt eine zweite Zeile.
                    await scanFacesForDecodedAsset(
                      video,
                      dekodiert,
                      engine: gesichter,
                      eyeState: augenzustand,
                      deleteExistingUnassigned: false,
                    );
                  }
                }
                await inOffeneAufnahme(video.id, () async {
                  for (final tag in kiBegriffe) {
                    await db.fuehreAus(
                      SchlagwortAnheften([video.id], tag, quelle: Tagquelle.ki),
                    );
                  }
                  // Auch mit leerer Liste vermerken: Ein Video, aus dem sich
                  // kein Standbild greifen lässt, ist angesehen worden.
                  await db.setzeVideoeinbettungen(video.id, neue);
                  await _vermerke(video.id, Ergebnisart.clip);
                });
              } catch (e) {
                protokoll(
                  'Standbilder fehlgeschlagen für ${video.originalFileName}: $e',
                );
              }
            }
            done++;
            yield ImportProgress(
              done,
              videos.length,
              currentFile: video.originalFileName,
            );
          }
          if (ohneArbeit.isNotEmpty) {
            await db.markVideobilderGeprueft(ohneArbeit);
          }
          protokoll('Videostandbilder: $bilder aus ${videos.length} Videos');
        } finally {
          if (augenzustand != null) eyeStateHalter.zurueckgeben();
        }
      } finally {
        if (gesichter != null) faceEngineHalter.zurueckgeben();
      }
    } finally {
      if (clipBild != null) clipBildHalter.zurueckgeben();
      if (clipText != null) clipTextHalter.zurueckgeben();
    }
  }

  Stream<ImportProgress> backfillOcrText({bool alle = false}) async* {
    final stand = texterkennungsstand(bildwerkzeuge);
    final assets = await db.assetsForOcrBackfill(alle: alle, stand: stand);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }

    // Auf macOS erledigt das Vision-Framework die Arbeit ohne Modell und
    // ohne Download; überall sonst braucht es die beiden ONNX-Modelle.
    // Das Modell wird für den ganzen Lauf EINMAL geliehen, nicht je Foto –
    // dasselbe Muster wie bei den Bildbeschreibungen.
    final ueberSystem = bildwerkzeuge.liestTextSelbst;
    OcrService? modell;
    if (!ueberSystem) {
      modell = await ocrHalter.leihen();
      if (modell == null) {
        yield ImportProgress(0, 0);
        return;
      }
    }

    var failed = false;
    try {
      var done = 0;
      yield ImportProgress(0, assets.length);
      for (final asset in assets) {
        if (!_nimm(Rechenart.texterkennung, asset.id)) {
          done++;
          yield ImportProgress(
            done,
            assets.length,
            currentFile: asset.originalFileName,
          );
          continue;
        }
        // Pro Foto abgesichert: Ein einzelner Fehlschlag (beschädigte
        // Datei, Fehler im nativen Aufruf) darf nicht den ganzen Lauf
        // abbrechen.
        try {
          List<Textstelle>? stellen;
          if (ueberSystem) {
            stellen = await bildwerkzeuge.recognizeText(decodableFile(asset));
          } else {
            final bild = await decodeAsset(asset);
            if (bild != null) stellen = await modell!.erkenne(bild);
          }
          if (stellen != null) {
            // Kein Text im Bild: Nur das Ergebnis merken, keine leere Liste
            // als „Stellen" ablegen – sonst käme das Foto beim nächsten Lauf
            // nicht mehr dran, obwohl nichts zu holen war. Genau das
            // unterscheidet die beiden Fälle in `_ocrOffen` in der Datenbank.
            final gefunden = stellen;
            await inOffeneAufnahme(asset.id, () async {
              await db.setOcrResult(
                asset.id,
                textAusStellen(gefunden),
                boxen: gefunden.isEmpty ? null : textstellenNachJson(gefunden),
              );
              await _vermerke(
                asset.id,
                Ergebnisart.texterkennung,
                modell: ueberSystem ? 'Apple Vision' : null,
                beschleuniger: ueberSystem ? 'System' : null,
              );
            });
          }
        } on LesungLiefertNichts catch (e) {
          // NICHT als leeres Ergebnis speichern: Das Foto würde als
          // durchsucht vermerkt und nach einer Reparatur nie wieder
          // drankommen. Es bleibt offen – aber erst für einen neuen Stand,
          // nicht für jeden Lauf (#270).
          protokoll(
            'Texterkennung: ${e.stellen} Stellen mit Schrift in '
            '${asset.originalFileName}, keine lesbar – erst mit neuem '
            'Modell wieder.',
          );
          // Als Ergebnis dieses Stands vermerkt – kein Grund mehr, einen
          // vollen Lauf nach einem Modellwechsel als gescheitert zu werten.
          await db.vermerkeUnlesbar(
            asset.id,
            stand: stand,
            geraet: rechner.geraet,
          );
        } catch (e) {
          failed = true;
          protokoll(
            'Texterkennung fehlgeschlagen für ${asset.originalFileName}: $e',
          );
        }
        _gib(Rechenart.texterkennung, asset.id);
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      if (!ueberSystem) ocrHalter.zurueckgeben();
    }
    if (alle && !failed) await _pipelineAktuell('ocr');
  }

  /// Erzeugt KI-Bildbeschreibungen nachträglich für Fotos, die vor
  /// Installation des Modells importiert wurden (Captions entstehen sonst
  /// nur automatisch beim Import, siehe `LibraryState._postProcessNewAsset`).
  /// [alle] beschreibt auch Fotos neu, die schon eine Beschreibung haben –
  /// nach dem Modellwechsel der sinnvolle Weg, siehe
  /// [AppDatabase.assetsForCaptionBackfill].
  Stream<ImportProgress> backfillCaptions({bool alle = false}) async* {
    // Erst die Arbeit ermitteln, dann das Modell holen – siehe
    // [bildinhaltsAnalyse]. Das Bildbeschreibungs-Modell ist mit 275 MB
    // das zweitgrösste; es für eine leere Liste zu laden war der teuerste
    // Einzelposten des Fehlers.
    final assets = await db.assetsForCaptionBackfill(alle: alle);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final service = await captioningHalter.leihen();
    if (service == null) {
      yield ImportProgress(0, 0);
      return;
    }
    // Der Übersetzer wird für den ganzen Lauf einmal geliehen, nicht je
    // Foto – sonst würde ein 100-MB-Modell pro Bild geladen und wieder
    // freigegeben. Null heisst schlicht: nicht installiert oder
    // abgeschaltet, dann bleibt es bei der englischen Beschreibung.
    final uebersetzer = await db.uebersetzeBeschreibungen()
        ? await uebersetzungEnDeHalter.leihen()
        : null;

    var failed = false;
    try {
      var done = 0;
      yield ImportProgress(0, assets.length);
      for (final asset in assets) {
        if (!_nimm(Rechenart.bildbeschreibung, asset.id)) {
          done++;
          yield ImportProgress(
            done,
            assets.length,
            currentFile: asset.originalFileName,
          );
          continue;
        }
        try {
          final decoded = await decodeAsset(asset);
          if (decoded == null) {
            throw Exception('Bild konnte nicht dekodiert werden.');
          }
          final caption = await service.generateCaption(decoded);
          String? deutsch;
          if (uebersetzer != null && caption.isNotEmpty) {
            try {
              deutsch = await uebersetzer.translate(caption);
            } catch (e) {
              // Eine fehlgeschlagene Übersetzung darf die Beschreibung
              // nicht mitreissen – das englische Original ist brauchbar.
              protokoll(
                'Übersetzung fehlgeschlagen für ${asset.originalFileName}: $e',
              );
            }
          }
          await inOffeneAufnahme(asset.id, () async {
            await db.setAiCaption(asset.id, caption, deutsch: deutsch);
            await _vermerke(asset.id, Ergebnisart.bildbeschreibung);
          });
        } catch (e) {
          failed = true;
          protokoll(
            'KI-Bildbeschreibung fehlgeschlagen für ${asset.originalFileName}: $e',
          );
        }
        _gib(Rechenart.bildbeschreibung, asset.id);
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      if (uebersetzer != null) uebersetzungEnDeHalter.zurueckgeben();
      captioningHalter.zurueckgeben();
    }
    if (alle && !failed) await _pipelineAktuell('captions');
  }

  /// Wie lang ein Video höchstens gehört wird. Darüber nur der Anfang:
  /// Eine Stunde Ton wären 120 Durchgänge des Modells, und für die Suche
  /// genügt meist, was in der ersten halben Stunde gesagt wird.
  static const transkriptHoechstensSekunden = 30 * 60;

  /// Hört die Videos ab, die die Spracherkennung noch nicht kennt, und
  /// hält fest, was gesagt wird – auch, dass nichts gesagt wird.
  ///
  /// [alle] hört auch die schon gehörten noch einmal, nach einem
  /// Modellwechsel der sinnvolle Weg.
  Stream<ImportProgress> transkribiereVideos({bool alle = false}) async* {
    // Erst die Arbeit ermitteln, dann das Modell holen – siehe
    // [bildinhaltsAnalyse].
    final videos = await db.assetsForTranskription(alle: alle);
    if (videos.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final service = await spracherkennungHalter.leihen();
    if (service == null) {
      yield ImportProgress(0, 0);
      return;
    }
    var failed = false;
    try {
      var done = 0;
      yield ImportProgress(0, videos.length);
      for (final video in videos) {
        try {
          // Der Ton aus dem Video, das man sieht: ein gekürztes, wenn es
          // eines gibt.
          final datei = paths.absolute(displayRelativePath(video));
          final ton = await bildwerkzeuge.videoTon(
            datei,
            hoechstensSekunden: transkriptHoechstensSekunden,
          );
          if (ton == null) {
            // Keine Tonspur ist ein Ergebnis; eine unlesbare Datei auch –
            // sonst käme sie bei jedem Durchgang wieder.
            await db.setTranskript(video.id);
          } else {
            final gehoert = await service.transkribiere(
              ton,
              abbruch: abgebrochen,
            );
            if (abgebrochen()) break;
            await inOffeneAufnahme(video.id, () async {
              await db.setTranskript(
                video.id,
                text: gehoert?.text,
                sprache: gehoert?.sprache,
              );
              await _vermerke(video.id, Ergebnisart.spracherkennung);
            });
          }
        } catch (e) {
          failed = true;
          protokoll(
            'Spracherkennung fehlgeschlagen für ${video.originalFileName}: $e',
          );
        }
        done++;
        yield ImportProgress(
          done,
          videos.length,
          currentFile: video.originalFileName,
        );
      }
    } finally {
      spracherkennungHalter.zurueckgeben();
    }
    if (failed) {
      protokoll('Spracherkennung: nicht jedes Video liess sich hören.');
    }
  }

  /// Gemeinsamer Durchlauf für die drei Auswertungen, die dasselbe
  /// dekodierte Bild brauchen: Unschärfe, Gesichter und CLIP-Embedding.
  /// Jedes Foto wird EINMAL dekodiert (gemessen ~85 ms) statt bis zu
  /// dreimal – siehe [starteHintergrundanalyse].
  ///
  /// Je Foto wird nur nachgeholt, was tatsächlich fehlt, und nur, wenn das
  /// zugehörige Modell da ist. Ein Foto, dem keine der drei Auswertungen
  /// mehr fehlt, wird gar nicht erst dekodiert.
  ///
  /// Fehler bleiben pro Foto UND pro Auswertung eingegrenzt: Ein
  /// fehlschlagendes CLIP-Modell darf weder die Unschärfe desselben Fotos
  /// noch die folgenden Fotos verhindern.
  Stream<ImportProgress> bildinhaltsAnalyse() async* {
    final kandidaten = await db.assetsForCombinedImageAnalysis();
    // Nichts zu tun? Dann auch nichts laden. Ohne diese Abkürzung lieh sich
    // die Stufe ihre Modelle, sah danach eine leere Liste und gab sie
    // ungenutzt wieder frei – bei jedem Programmstart, weil die Analyse dort
    // automatisch anläuft. Gemessen belegte die App so 1076 MB statt 214 MB,
    // ohne ein einziges Foto anzufassen; der ganze Zweck des bedarfsweisen
    // Ladens war damit für den Normalfall aufgehoben (Audit-Fund).
    if (kandidaten.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    // Einmal für den ganzen Durchlauf geliehen (siehe ModellHalter.leihen)
    // statt bei tausenden Fotos das Modell implizit ständig neu zu laden.
    // Nur der Bild-Encoder: Hier entstehen ausschliesslich Bild-Embeddings.
    final clip = await clipBildHalter.leihen();
    try {
      final gesichter = await faceEngineHalter.leihen();
      try {
        final augenzustand = gesichter != null
            ? await eyeStateHalter.leihen()
            : null;
        try {
          var done = 0;
          yield ImportProgress(0, kandidaten.length);

          for (final k in kandidaten) {
            final asset = k.asset;
            if (!_nimm(Rechenart.bildanalyse, asset.id)) {
              done++;
              yield ImportProgress(
                done,
                kandidaten.length,
                currentFile: asset.originalFileName,
              );
              continue;
            }
            final brauchtUnschaerfe = asset.sharpnessScore == null;
            final brauchtGesichter = !asset.facesScanned && gesichter != null;
            final brauchtEmbedding = !k.hatEmbedding && clip != null;

            if (brauchtUnschaerfe || brauchtGesichter || brauchtEmbedding) {
              final decoded = await decodeAsset(asset);
              if (decoded != null) {
                if (brauchtUnschaerfe) {
                  try {
                    await db.setSharpnessScore(
                      asset.id,
                      await berechne(computeBlurScore, decoded),
                    );
                  } catch (e) {
                    protokoll(
                      'Unschärfe fehlgeschlagen für ${asset.originalFileName}: $e',
                    );
                  }
                }
                if (brauchtGesichter) {
                  try {
                    await scanFacesForDecodedAsset(
                      asset,
                      decoded,
                      engine: gesichter,
                      eyeState: augenzustand,
                      deleteExistingUnassigned: false,
                    );
                  } catch (e) {
                    protokoll(
                      'Gesichtserkennung fehlgeschlagen für ${asset.originalFileName}: $e',
                    );
                  }
                }
                if (brauchtEmbedding) {
                  try {
                    final vektor = await clip.embedImage(decoded);
                    await inOffeneAufnahme(asset.id, () async {
                      await db.saveEmbedding(asset.id, vektor);
                      await _vermerke(asset.id, Ergebnisart.clip);
                    });
                  } catch (e) {
                    protokoll(
                      'CLIP-Embedding fehlgeschlagen für ${asset.originalFileName}: $e',
                    );
                  }
                }
              }
            }

            _gib(Rechenart.bildanalyse, asset.id);
            done++;
            yield ImportProgress(
              done,
              kandidaten.length,
              currentFile: asset.originalFileName,
            );
          }
        } finally {
          if (augenzustand != null) eyeStateHalter.zurueckgeben();
        }
      } finally {
        if (gesichter != null) faceEngineHalter.zurueckgeben();
      }
    } finally {
      if (clip != null) clipBildHalter.zurueckgeben();
    }
  }

  /// Berechnet Unschärfe-Scores nachträglich für Fotos, die vor Einführung
  /// dieses Features importiert wurden (siehe `LibraryState._postProcessNewAsset`).
  /// Wird von der Hintergrundanalyse nicht mehr direkt aufgerufen (dort
  /// erledigt das [bildinhaltsAnalyse] mit), bleibt aber für den manuellen
  /// Lauf in den Werkzeugen erhalten.
  Stream<ImportProgress> backfillBlurScores() async* {
    final assets = await db.assetsForBlurBackfill();
    var done = 0;
    yield ImportProgress(0, assets.length);
    for (final asset in assets) {
      // Pro Foto abgesichert, analog zu [backfillOcrText].
      try {
        final decoded = await decodeAsset(asset);
        if (decoded != null) {
          await db.setSharpnessScore(
            asset.id,
            await berechne(computeBlurScore, decoded),
          );
        }
      } catch (e) {
        protokoll(
          'Unschärfe-Berechnung fehlgeschlagen für ${asset.originalFileName}: $e',
        );
      }
      done++;
      yield ImportProgress(
        done,
        assets.length,
        currentFile: asset.originalFileName,
      );
    }
  }

  /// Holt die Gesichtsschärfe für Gesichter nach, die vor Schema 61
  /// erkannt wurden.
  ///
  /// **Aus den gespeicherten Ausschnitten, nicht aus den Fotos.** Der
  /// 160x160-Ausschnitt liegt für jedes erkannte Gesicht auf der Platte.
  /// Ihn zu lesen kostet rund zwei Millisekunden; das zugehörige Foto neu zu
  /// dekodieren kostet je nach Format das Hundertfache – bei 17.867
  /// Gesichtern der Unterschied zwischen einer halben Minute und einer
  /// halben Stunde.
  ///
  /// Ein Gesicht ohne Ausschnitt (von Hand eingezeichnet, oder die Datei
  /// fehlt) bleibt ohne Wert stehen, statt den Lauf abzubrechen.
  Stream<ImportProgress> backfillGesichtsschaerfe() async* {
    final offen = await db.gesichterOhneSchaerfe();
    var done = 0;
    yield ImportProgress(0, offen.length);
    for (final gesicht in offen) {
      try {
        final pfad = gesicht.cropRelativePath;
        if (pfad != null) {
          final datei = paths.absolute(pfad);
          if (await datei.exists()) {
            final bild = img.decodeImage(await datei.readAsBytes());
            if (bild != null) {
              await db.setzeGesichtsschaerfe(
                gesicht.id,
                gesichtsschaerfe(bild),
              );
            }
          }
        }
      } catch (e) {
        protokoll('Gesichtsschärfe fehlgeschlagen für ${gesicht.id}: $e');
      }
      done++;
      yield ImportProgress(done, offen.length);
    }
  }

  /// Berechnet CLIP-Bild-Embeddings nachträglich für Fotos, die vor
  /// Installation des CLIP-Modells importiert wurden (Embeddings entstehen
  /// sonst nur automatisch beim Import, siehe `LibraryState._postProcessNewAsset`) –
  /// ohne dieses Werkzeug bliebe die KI-Bildsuche/Duplikatsuche auf die
  /// wenigen danach importierten Fotos beschränkt.
  /// [alle] rechnet auch bereits vorhandene Einbettungen neu – für den
  /// Fall, dass sich die Bildvorverarbeitung geändert hat.
  Stream<ImportProgress> backfillClipEmbeddings({bool alle = false}) async* {
    // Erst die Arbeit ermitteln, dann das Modell holen – siehe
    // [bildinhaltsAnalyse].
    final assets = await db.assetsForEmbeddingBackfill(alle: alle);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final service = await clipBildHalter.leihen();
    if (service == null) {
      yield ImportProgress(0, 0);
      return;
    }
    var failed = false;
    try {
      var done = 0;
      yield ImportProgress(0, assets.length);
      for (final asset in assets) {
        try {
          final decoded = await decodeAsset(asset);
          if (decoded == null) {
            throw Exception('Bild konnte nicht dekodiert werden.');
          }
          final embedding = await service.embedImage(decoded);
          await inOffeneAufnahme(asset.id, () async {
            await db.saveEmbedding(asset.id, embedding);
            await _vermerke(asset.id, Ergebnisart.clip);
          });
        } catch (e) {
          failed = true;
          protokoll(
            'CLIP-Embedding fehlgeschlagen für ${asset.originalFileName}: $e',
          );
        }
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      clipBildHalter.zurueckgeben();
    }
    if (alle && !failed) await _pipelineAktuell('clip');
    await kopienNachpruefen();
  }

  /// Berechnet automatische KI-Tags nachträglich (siehe [AiTaggingService])
  /// – für Fotos, die vor Einführung dieser Funktion importiert wurden oder
  /// wenn das CLIP-Modell erst nachträglich installiert wurde. Nutzt ein
  /// bereits gespeichertes CLIP-Embedding weiter, falls vorhanden, statt es
  /// neu zu berechnen.
  Stream<ImportProgress> backfillAiTags({required bool onlyUntagged}) async* {
    // Erst nachsehen, ob es Arbeit gibt – Modelle zu leihen kostet hier
    // besonders viel (beide CLIP-Encoder, 577 MB), und bei einer fertig
    // ausgewerteten Bibliothek wäre es reine Verschwendung. Siehe
    // [bildinhaltsAnalyse] für den gemessenen Effekt.
    final assets = await db.assetsForAiTagging(onlyUntagged: onlyUntagged);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    // Die einzige Stelle, die BEIDE CLIP-Encoder braucht: das Foto wird
    // als Bild eingebettet, die Vokabelbegriffe als Text (siehe
    // AiTaggingService.suggestTags). Hier fällt die Aufteilung also nicht
    // ins Gewicht – die übrigen Stellen sparen dafür je die Hälfte.
    final clipBild = await clipBildHalter.leihen();
    final clipText = clipBild == null ? null : await clipTextHalter.leihen();
    if (clipBild == null || clipText == null) {
      if (clipBild != null) clipBildHalter.zurueckgeben();
      yield ImportProgress(0, 0);
      return;
    }
    try {
      // Einmal pro Lauf statt pro Asset gelesen – das Vokabular ändert sich
      // während eines laufenden Backfills nicht, ein SELECT pro Foto wäre
      // gegenüber der ohnehin pro Foto anfallenden CLIP-Inferenz reine Verschwendung.
      final vocabulary = await db.aiTagVocabularyTerms();
      // Aus demselben Grund wie das Vokabular einmal pro Lauf statt pro
      // Foto geladen (siehe applyAutomationRules' `rules`-Parameter).
      final automationRules = await db.allAutomationRules();
      var done = 0;
      yield ImportProgress(0, assets.length);
      for (final asset in assets) {
        try {
          final vorhanden = await db.embeddingForAsset(asset.id);
          final Float32List embedding;
          if (vorhanden == null) {
            final decoded = await decodeAsset(asset);
            if (decoded == null) {
              throw Exception('Bild konnte nicht dekodiert werden.');
            }
            embedding = await clipBild.embedImage(decoded);
          } else {
            embedding = vorhanden;
          }
          final tags = await aiTaggingService.suggestTags(
            clipText,
            embedding,
            vocabulary,
            insEnglische: insEnglische,
          );
          // Erst gerechnet, dann alles auf einmal abgelegt – und nur in
          // eine offene Aufnahme (#430).
          await inOffeneAufnahme(asset.id, () async {
            if (vorhanden == null) {
              await db.saveEmbedding(asset.id, embedding);
              await _vermerke(asset.id, Ergebnisart.clip);
            }
            for (final tag in tags) {
              // Als Vorschlag der Bilderkennung gekennzeichnet – damit er
              // beim Sperren verschwindet und nach dem Entsperren neu
              // berechnet wird (siehe [Tagquelle]). Eine bereits von Hand
              // vergebene Zuordnung lässt `tagAsset` dabei unangetastet.
              await db.fuehreAus(
                SchlagwortAnheften([asset.id], tag, quelle: Tagquelle.ki),
              );
            }
            if (tags.isNotEmpty) {
              await applyAutomationRules(
                asset.id,
                aiTags: tags,
                rules: automationRules,
              );
            }
            // Auch bei LEERER Trefferliste vermerken: "kein Begriff passt"
            // ist ein Ergebnis, kein offener Posten. Ohne diesen Vermerk
            // bliebe das Foto für immer Kandidat und die Stufe lüde bei
            // jedem Start erneut beide CLIP-Encoder, um wieder nichts zu
            // finden (Audit-Fund). Bewusst NUR im Erfolgsfall – ein
            // abgebrochener Durchlauf (siehe catch) soll erneut versucht
            // werden.
            await db.markAiTagsScanned([asset.id]);
          });
        } catch (e) {
          protokoll(
            'KI-Tagging fehlgeschlagen für ${asset.originalFileName}: $e',
          );
        }
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      clipTextHalter.zurueckgeben();
      clipBildHalter.zurueckgeben();
    }
  }

  /// Übersetzt vorhandene englische Bildunterschriften ins Deutsche, ohne
  /// das Beschreibungsmodell zu bemühen.
  ///
  /// Das ist der Weg für alle, die die Übersetzung erst später einschalten:
  /// Die englischen Sätze stehen längst in der Datenbank, es fehlt nur ihre
  /// Übertragung. Der Umweg über [backfillCaptions] mit `alle: true` würde
  /// dafür das 275-MB-Modell über die gesamte Bibliothek laufen lassen und
  /// dabei ausgerechnet die vorhandenen Sätze wegwerfen.
  ///
  /// [alle] übersetzt auch das, was schon eine deutsche Fassung hat – nach
  /// einem Modellwechsel der sinnvolle Weg.
  Stream<ImportProgress> uebersetzeBildbeschreibungen({
    bool alle = false,
  }) async* {
    // Erst die Arbeit ermitteln, dann das Modell holen – siehe
    // [bildinhaltsAnalyse].
    final assets = await db.assetsForCaptionTranslation(alle: alle);
    if (assets.isEmpty) {
      yield ImportProgress(0, 0);
      return;
    }
    final uebersetzer = await uebersetzungEnDeHalter.leihen();
    if (uebersetzer == null) {
      yield ImportProgress(0, 0);
      return;
    }

    try {
      var done = 0;
      yield ImportProgress(0, assets.length);
      for (final asset in assets) {
        final englisch = asset.aiCaption?.trim() ?? '';
        if (englisch.isNotEmpty) {
          try {
            final deutsch = await uebersetzer.translate(englisch);
            if (deutsch.trim().isNotEmpty) {
              await inOffeneAufnahme(
                asset.id,
                () => db.setAiCaptionDe(asset.id, deutsch.trim()),
              );
            }
          } catch (e) {
            // Ein Satz, an dem sich das Modell verschluckt, darf den Lauf
            // über die ganze Bibliothek nicht beenden.
            protokoll(
              'Übersetzung fehlgeschlagen für ${asset.originalFileName}: $e',
            );
          }
        }
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      uebersetzungEnDeHalter.zurueckgeben();
    }
  }

  /// Übersetzt [text] ins Englische, sofern das Modell installiert und die
  /// Einstellung eingeschaltet ist – sonst kommt [text] unverändert zurück.
  ///
  /// Gebraucht, weil der CLIP-Text-Encoder nur Englisch versteht, das
  /// Tag-Vokabular aber deutsch ist und die Suche in einer deutschen
  /// Oberfläche stattfindet. An 103 Fotos gemessen trennt die übersetzte
  /// Fassung bei 33 von 56 Vokabelbegriffen schärfer, bei 19 schlechter –
  /// ein realer, aber weder grosser noch durchgängiger Gewinn. Deshalb
  /// eine Einstellung und keine stille Umstellung.
  ///
  /// Schlägt die Übersetzung fehl, gilt der Ausgangstext: Eine Suche, die
  /// mittelmässige Treffer liefert, ist besser als eine, die eine
  /// Fehlermeldung liefert.
  Future<String> insEnglische(String text) async {
    if (text.trim().isEmpty) return text;
    if (!uebersetzungDeEnHalter.installiert) return text;
    if (!await db.uebersetzeSucheUndTags()) return text;
    try {
      // `mit` gibt null zurück, wenn das Modell doch nicht ladbar war.
      final uebersetzt = await uebersetzungDeEnHalter.mit(
        (s) => s.translate(text),
      );
      if (uebersetzt == null || uebersetzt.trim().isEmpty) return text;
      return uebersetzt;
    } catch (e) {
      protokoll('Übersetzung der Anfrage fehlgeschlagen: $e');
      return text;
    }
  }

  /// Die für [personId] geltende Schwelle: die persönliche, sonst die
  /// allgemeine.
  double schwelleFuerPerson(PersonData person) =>
      person.similarityThreshold ?? gesichtsschwelle();

  /// Wendet passende Automatisierungsregeln an (Zielalbum, Tags, automatisch
  /// favorisieren) – Verallgemeinerung von `applyCameraPreset` der App auf Orts-/
  /// Datums-/KI-Tag-Bedingungen statt nur Kamera, siehe AutomationRules in
  /// database.dart. Zwei Aufrufstellen, je nachdem, wann die jeweilige
  /// Bedingung überhaupt geprüft werden kann:
  ///
  /// - [latitude]/[longitude]/[fileCreatedAt] liegen schon beim Import vor
  ///   (Nachbearbeitung des Imports) – werten `location`-/`dateRange`-Regeln aus.
  /// - [aiTags] liegen erst nach der KI-Tagging-Stufe der Hintergrundanalyse
  ///   vor ([backfillAiTags]) – wertet `aiTag`-Regeln aus.
  ///
  /// Ein Aufruf mit nur einem Teil der Parameter überspringt die jeweils
  /// nicht auswertbaren Regeltypen folgerichtig (kein Fehler) – so ruft
  /// jede Aufrufstelle dieselbe Methode auf, ohne die andere Bedingungsart
  /// zu kennen.
  ///
  /// [rules] erlaubt Stapelverarbeitungen, die Regeln EINMAL pro Lauf statt
  /// pro Foto zu laden (siehe [backfillAiTags]) – dieselbe Überlegung wie
  /// beim dortigen Vokabular-Laden. Ohne den Parameter werden sie pro
  /// Aufruf frisch geholt, was für den Einzelaufruf beim Import richtig ist
  /// (eine zwischenzeitlich geänderte Regel soll sofort greifen).
  ///
  /// [herkunft] gibt nur der Import mit (`herkunftVon`): Regeln auf die
  /// Herkunft greifen einmal, beim Hereinkommen (#722). Wer ein
  /// archiviertes Bildschirmfoto zurückholt, bekommt es nach der
  /// Bilderkennung nicht wieder ins Archiv.
  Future<void> applyAutomationRules(
    String assetId, {
    double? latitude,
    double? longitude,
    DateTime? fileCreatedAt,
    List<String>? aiTags,
    List<AutomationRuleData>? rules,
    Aufnahmeherkunft? herkunft,
  }) async {
    final alle = rules ?? await db.allAutomationRules();
    final brauchtDateiname = alle.any(
      (r) => const {'dateiname', 'dateiendung'}.contains(r.triggerType),
    );
    final dateiname = brauchtDateiname
        ? (await db.assetById(assetId))?.originalFileName
        : null;
    for (final rule in alle) {
      if (!regelTrifftZu(
        rule,
        breite: latitude,
        laenge: longitude,
        datum: fileCreatedAt,
        kiTags: aiTags,
        dateiname: dateiname,
        herkunft: herkunft,
      )) {
        continue;
      }

      // Ein gelöschtes Zielalbum fällt weg, der Rest gilt (IMP-024).
      if (rule.targetAlbumId case final album?
          when await db.albumVorhanden(album)) {
        await db.fuehreAus(AlbumFuellen(album, [assetId]));
      }
      if (rule.autoFavorite) {
        await db.fuehreAus(FavoritSetzen([assetId], true));
      }
      final tagIds = await db.tagIdsForAutomationRule(rule.id);
      for (final tagId in tagIds) {
        await db.fuehreAus(SchlagwortAnheftenPerKennung(assetId, tagId));
      }
      // Als Befehl wie alles andere: Die Geräte erfahren davon, und
      // „Aus dem Archiv holen“ nimmt es zurück (#722).
      if (rule.autoArchive ?? false) {
        await db.fuehreAus(ArchivSetzen([assetId], true));
      }
    }
  }
}
