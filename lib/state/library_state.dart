import '../services/objektivprofile.dart';
import '../services/referenz_abgleich.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:kern/services/bearbeitung_speichern.dart';
import 'package:kern/services/aufnahmedatum.dart';
import 'package:kern/abgleich/fallschluessel.dart';
import 'package:kern/services/import_plan.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show TableUpdateQuery, Value;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:kern/db/database.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/ai_tagging_service.dart';
import 'package:kern/services/bildnachlauf.dart';
import 'package:kern/services/gesichtsausschnitte.dart';
import 'package:kern/services/bildsuche.dart';
import '../services/xmp_reader.dart';
import '../services/automasken.dart';
import '../services/backup_service.dart';
import '../services/backup_koordinator.dart';
export '../services/backup_koordinator.dart'
    show Backuphindernis, Backupwarnung;
import '../services/bibliothekssperre.dart';
import '../services/bibliotheksgeraetedaten.dart';
import '../services/bilddekodierung.dart';
import '../services/entwicklung_ablegen.dart';
import '../services/fotokammer_dienst.dart';
import 'package:kern/services/florence_captioning_service.dart';
import 'package:kern/services/whisper_service.dart';
import 'package:kern/services/clip_service.dart';
import 'package:kern/services/datumsvorschlag.dart' as datumsvorschlag;
import 'package:kern/services/speicher_rueckgabe.dart';
import 'package:kern/services/translation_service.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/eye_state_service.dart';
import 'package:kern/services/face_engine_service.dart';
import 'package:kern/services/cube_lut.dart';
import 'package:kern/services/farbtabellen.dart';
import '../services/geo_data_download_service.dart';
import 'package:kern/services/import_service.dart';
import 'package:kern/services/import_koordinator.dart';
import 'package:kern/services/raw_formats.dart';
import '../services/klartextstand.dart';
import '../services/kopie_neu_laden.dart';
import '../services/angaben_uebertragen.dart';
import '../services/library_location.dart';
import '../services/tokenablage.dart';
import '../services/ordner_gesehen.dart';
import '../services/rechnerzustand.dart';
import 'package:kern/services/model_catalog.dart';
import 'package:kern/services/model_download_service.dart';
import 'package:kern/services/model_processing_state.dart';
import 'package:kern/services/ocr_service.dart';
import 'package:kern/services/personenvorschlag.dart';
import 'package:kern/services/ortsvorschlag.dart';
import '../services/serienvorschlag.dart';
import 'package:kern/services/modell_halter.dart';
import '../services/platform/folder_access.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/datierung.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart';
import '../services/native_image_converter.dart';
import '../services/hochskalieren_ablegen.dart';
import '../services/restore_queue_service.dart';
import '../services/restore_service.dart';
import 'package:kern/services/reverse_geocoder.dart';
import '../widgets/mini_location_map.dart'
    show
        setzeCartoSchluessel,
        setzeEigeneKarte,
        setzeKachelserver,
        setzeKarteHochaufloesend;
import '../services/segmentation_service.dart';
import 'package:kern/abgleich/papierkorb.dart';
import 'package:kern/services/papierkorb_leeren.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/search_filters.dart' show Aufnahmeherkunft;
import 'package:kern/services/original_referenzen.dart';
import '../services/vault_crypto.dart';
import '../services/tresor_dateiwechsel.dart';
import '../services/tresorreihe.dart';
import '../services/xmp_writer.dart';
import 'package:kern/services/xmp_einmischen.dart';
import 'package:kern/services/pruefsumme.dart' show pruefsummeDerDatei;
import 'package:kern/services/urheberangaben.dart'
    show leseUrheberangabenNach, nachlaufUrheberangaben;
import 'package:kern/services/gain_map.dart'
    show leseGainMapsNach, nachlaufGainMaps;
import 'hintergrundlauf.dart';
import 'importlauf.dart';
import 'package:kern/abgleich/spuren_nachreichen.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/kachelumleitung.dart' show serverLiefertKacheln;
import 'package:kern/abgleich/dateibeschaffung.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/kalender.dart';
import 'package:kern/abgleich/rechenhilfe.dart';
import 'package:kern/abgleich/sicherung.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/tus.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/abgleich/zwischenspeicher.dart';
import 'package:kern/auswertung/auswertungen.dart';
import 'package:kern/auswertung/kopienstapeln.dart' as kopien;
import 'package:kern/auswertung/modelle.dart';
import 'package:kern/auswertung/nachbearbeitung.dart';
import 'package:kern/auswertung/ortsnamen.dart';
import 'package:kern/auswertung/rechenhilfe.dart'
    show Rechenfaehigkeit, Rechnen;
// [ImportProgress] steht seit der Warteschlange in hintergrundlauf.dart –
// der Lauf hält seinen eigenen Strom, und ein Feld vom Typ
// `Stream<ImportProgress>` in einer Datei, die library_state.dart nicht
// kennen darf, ginge sonst nicht. Von hier weitergereicht, damit die drei
// Dutzend Bildschirme, die den Typ benutzen, ihren Import behalten.
export 'package:kern/auswertung/auswertungen.dart' show Analysestufe;

export 'hintergrundlauf.dart' show ImportProgress;

/// Der Name einer Stufe in der Oberflächensprache.
String analysestufeName(AppTexte t, Analysestufe stufe) => switch (stufe) {
  Analysestufe.bildanalyse => t.stufeBildanalyse,
  Analysestufe.texterkennung => t.stufeTexterkennung,
  Analysestufe.schlagwoerter => t.stufeSchlagwoerter,
  Analysestufe.tiere => t.stufeTiere,
  Analysestufe.bildbeschreibung => t.stufeBildbeschreibung,
  Analysestufe.videobilder => t.stufeVideobilder,
  Analysestufe.spracherkennung => t.stufeSpracherkennung,
  Analysestufe.wiedererkennung => t.stufeWiedererkennung,
};

/// Fortschritt der Hintergrundanalyse (siehe
/// [LibraryState.starteHintergrundanalyse]).
class AnalyseFortschritt {
  final Analysestufe stufe;
  final int stufeNummer;
  final int stufenGesamt;
  final int erledigt;
  final int gesamt;
  const AnalyseFortschritt({
    required this.stufe,
    required this.stufeNummer,
    required this.stufenGesamt,
    required this.erledigt,
    required this.gesamt,
  });
}

/// Zentraler App-Zustand: hält Datenbank- und Service-Instanzen bereit und
/// bündelt zusammengesetzte Abläufe (Import inkl. Gesichtserkennung +
/// CLIP-Embedding). Alle KI-Modelle sind quelloffen und laufen komplett
/// lokal (siehe ModelCatalog) – ähnlich wie digiKam lädt die App sie bei
/// Bedarf von offiziellen Open-Source-Quellen herunter, statt sie
/// mitzuliefern oder auf proprietäre Betriebssystem-APIs zu setzen.
class LibraryState extends ChangeNotifier {
  // Ein fehlgeschlagener Start schließt bereits geöffnete Teile; ein neuer
  // Versuch legt sie anschließend frisch an.
  late AppDatabase db;
  late StoragePaths paths;
  late ImportService importService;
  late BackupService backupService;
  late ModelDownloadService modelDownloadService;
  ModelProcessingState? modelProcessingState;
  late GeoDataDownloadService geoDataDownloadService;

  /// Die Warteschlange der Restaurierung. Angelegt wird sie erst mitten in
  /// [initialize] – auf den Startbildschirmen davor (Bibliothek belegt,
  /// nicht erreichbar, Startfehler) gibt es sie noch nicht.
  RestoreQueueService get restoreQueue => _restoreQueue;
  set restoreQueue(RestoreQueueService warteschlange) {
    _restoreQueue = warteschlange;
    // Im Setter, nicht nur in [initialize]: Prüfstände setzen die
    // Warteschlange selbst, und auch dann muss das Beenden sie anhalten.
    _restoreQueueAngelegt = true;
  }

  late RestoreQueueService _restoreQueue;

  /// Ob [restoreQueue] schon angelegt ist.
  bool _restoreQueueAngelegt = false;

  /// Meldet eine Bedienung – die Restaurierung wartet, bis die App eine
  /// Weile unbenutzt ist.
  ///
  /// Darf jederzeit aufgerufen werden: Der Listener in main.dart liegt über
  /// jedem Bildschirm, auch über denen vor dem Öffnen der Bibliothek. Dort
  /// warf jeder Klick vorher „LateInitializationError: Field 'restoreQueue'
  /// has not been initialized“.
  void benutzungMelden() {
    if (_restoreQueueAngelegt) restoreQueue.noteUserInteraction();
  }

  Set<String> _outdatedModelPipelines = const {};

  /// KI-Ergebnisse, die zu einer anderen Modellfassung gehören. Die
  /// bestehenden Treffer bleiben sichtbar, bis die entsprechende Aufgabe
  /// bewusst vollständig neu ausgeführt wurde.
  Set<String> get outdatedModelPipelines => _outdatedModelPipelines;

  // Jedes KI-Modell wird erst beim ersten Gebrauch geladen und nach einer
  // Weile Leerlauf wieder freigegeben (siehe ModellHalter, _sweepIdleModels) –
  // vorher lagen hier eager beim App-Start alle sechs Modelle im Speicher
  // (gemessen 1538 MB gegen 213 MB ohne). Nicht `late`, sondern mit einem
  // "nichts installiert"-Platzhalter vorbelegt: Tests bauen LibraryState oft
  // ohne den vollen initialize()-Durchlauf zusammen (siehe
  // audit_optimierungen_test.dart) und dürfen dabei nicht auf ein
  // uninitialisiertes `late`-Feld treffen. _loadModelsIfPresent() ersetzt
  // die Platzhalter beim echten Start durch die tatsächlichen Halter.
  //
  // Die Modelle, mit denen auch der Server rechnet, hält der Kern
  // ([Modelle]); hier stehen nur noch Zugriffe unter den bisherigen Namen.
  final Modelle modelle = Modelle();

  ModellHalter<FaceEngineService> get faceEngineHalter =>
      modelle.faceEngineHalter;
  set faceEngineHalter(ModellHalter<FaceEngineService> h) =>
      modelle.faceEngineHalter = h;
  ModellHalter<EyeStateService> get eyeStateHalter => modelle.eyeStateHalter;
  set eyeStateHalter(ModellHalter<EyeStateService> h) =>
      modelle.eyeStateHalter = h;
  // CLIP getrennt nach Encoder: Der Bildteil (335 MB) arbeitet in der
  // Hintergrundanalyse, der Textteil (242 MB) nur, wenn jemand eine
  // Kontext-Suche eintippt. Zusammen wären es 577 MB, von denen die
  // jeweilige Aufgabe die Hälfte nie anfasst. Einzige Ausnahme ist das
  // KI-Tagging, das beide braucht (Bild-Embedding des Fotos gegen
  // Text-Embeddings der Vokabelbegriffe) und deshalb beide leiht.
  ModellHalter<ClipService> get clipBildHalter => modelle.clipBildHalter;
  set clipBildHalter(ModellHalter<ClipService> h) => modelle.clipBildHalter = h;
  ModellHalter<ClipService> get clipTextHalter => modelle.clipTextHalter;
  set clipTextHalter(ModellHalter<ClipService> h) => modelle.clipTextHalter = h;
  ModellHalter<FlorenceCaptioningService> get captioningHalter =>
      modelle.captioningHalter;
  set captioningHalter(ModellHalter<FlorenceCaptioningService> h) =>
      modelle.captioningHalter = h;

  /// Spracherkennung in Videos (Whisper, 249 MB) – nur während ihres
  /// Durchgangs geladen.
  ModellHalter<WhisperService> get spracherkennungHalter =>
      modelle.spracherkennungHalter;
  set spracherkennungHalter(ModellHalter<WhisperService> h) =>
      modelle.spracherkennungHalter = h;

  /// Die beiden Übersetzungsrichtungen – getrennte Halter, weil sie
  /// getrennt installierbar sind und selten gleichzeitig gebraucht werden.
  ModellHalter<TranslationService> get uebersetzungEnDeHalter =>
      modelle.uebersetzungEnDeHalter;
  set uebersetzungEnDeHalter(ModellHalter<TranslationService> h) =>
      modelle.uebersetzungEnDeHalter = h;
  ModellHalter<TranslationService> get uebersetzungDeEnHalter =>
      modelle.uebersetzungDeEnHalter;
  set uebersetzungDeEnHalter(ModellHalter<TranslationService> h) =>
      modelle.uebersetzungDeEnHalter = h;

  /// Texterkennung ohne Betriebssystem-Hilfe – nur ausserhalb von macOS
  /// gebraucht, wo Apples Vision-Framework die Arbeit besser und ohne
  /// Download erledigt.
  ModellHalter<OcrService> get ocrHalter => modelle.ocrHalter;
  set ocrHalter(ModellHalter<OcrService> h) => modelle.ocrHalter = h;

  /// Nur in der App: Objekte freistellen.
  ModellHalter<SegmentationService> segmentationHalter = ModellHalter(
    name: 'Segmentierung',
    installiert: false,
    laden: () => throw StateError(
      'LibraryState.initialize() wurde noch nicht aufgerufen.',
    ),
    entsorgen: (_) async {},
  );

  /// Die Auswertungsläufe des Kerns für die geöffnete Bibliothek – neu
  /// angelegt, sobald eine andere Datenbank oder ein anderer Ort gilt
  /// (Wechsel der Bibliothek; Tests setzen beides selbst).
  Auswertungen get auswertungen {
    final a = _auswertungen;
    if (a != null && identical(a.db, db) && identical(a.paths, paths)) {
      return a;
    }
    return _auswertungen = Auswertungen(
      db: db,
      paths: paths,
      modelle: modelle,
      aiTaggingService: aiTaggingService,
      gesichtsschwelle: () => faceSimilarityThreshold,
      abgebrochen: () => _analyseAbbruch,
      pipelineAktuell: _markModelPipelineCurrent,
    );
  }

  Auswertungen? _auswertungen;

  /// Was gleich nach dem Import geschieht (Kern) – angelegt wie
  /// [auswertungen].
  Nachbearbeitung get nachbearbeitung {
    final n = _nachbearbeitung;
    final a = auswertungen;
    if (n != null && identical(n.auswertungen, a)) return n;
    return _nachbearbeitung = Nachbearbeitung(
      db: db,
      paths: paths,
      importe: () => importService,
      auswertungen: a,
      ortsverzeichnis: () => geocoder,
      ortsverzeichnisBereit: () => geoBereit,
    );
  }

  Nachbearbeitung? _nachbearbeitung;

  /// Halter, die gerade durch einen frischen ersetzt wurden, während sie
  /// noch in Benutzung waren (siehe _loadModelsIfPresent) – ohne diese Liste
  /// gäbe es keine Referenz mehr, über die sie je freigegeben würden. Wird
  /// vom selben Timer wie die übrigen Halter regelmäßig abgeräumt.
  final List<ModellHalter> _retiredHalters = [];
  Timer? _modellFreigabeTimer;

  List<ModellHalter> get _alleHalter => [
    ...modelle.alle,
    segmentationHalter,
    if (_restoreQueueAngelegt) ...[
      ?restoreQueue.restoreHalter,
      ?restoreQueue.entrauschHalter,
      ?restoreQueue.schaerfHalter,
    ],
  ];

  /// Kein eigenes ONNX-Modell (siehe ai_tagging_service.dart) – braucht nur
  /// eine bereits geladene [ClipService]-Sitzung als Parameter, deshalb ohne
  /// eigenen Halter und für die ganze App-Laufzeit unverändert nutzbar.
  final AiTaggingService aiTaggingService = AiTaggingService();

  /// Die geöffnete Bibliothek – nur gesetzt, wenn überhaupt mehr als eine
  /// bekannt ist. Sonst wäre die Anzeige in der Navigationsleiste ein
  /// Hinweis ohne Aussage. Den Namen gibt
  /// [BibliothekMitZustand.anzeigename] (der Standardordner heisst je nach
  /// Sprache anders).
  BibliothekMitZustand? aktiveBibliothek;

  ReverseGeocoder? geocoder;

  /// Läuft, solange der GeoNames-Datensatz noch gelesen wird.
  ///
  /// **Warum das nebenher läuft.** `cities1000.txt` ist 31 MB gross, und
  /// es zu lesen dauert an der echten Datei **376 ms** – gemessen. Das
  /// lag bis hierher vor `_ready`, also vor dem ersten Bild: Jeder Start
  /// begann mit einer reichlichen Drittelsekunde Ladeanzeige für etwas,
  /// das für das erste Bild niemand braucht.
  ///
  /// Wer die Ortsauflösung wirklich braucht (der Import und das
  /// Nachtragen), wartet hierauf. Die Ansichten fragen weiterhin nur
  /// [geocoder] ab und bekommen `null`, solange nichts da ist – nach dem
  /// Laden folgt ein [notifyListeners], damit sich das gerade richtet.
  Future<void> get geoBereit => _geoLaeuft;
  Future<void> _geoLaeuft = Future<void>.value();
  bool _ready = false;
  bool get isReady => _ready;

  String? _initialisierungsfehler;
  String? get initialisierungsfehler => _initialisierungsfehler;

  /// Die Stufe der Bibliothek, solange der Start vor dem Umstufen ihre
  /// Kopie anlegt (#789) – bei einer grossen Bibliothek dauert das, und der
  /// Ladekreis sagt dann, warum.
  int? get kopieVorUmstufung => _kopieVorUmstufung;
  int? _kopieVorUmstufung;

  /// Nur für den nächsten Start: ohne Kopie umstufen (siehe
  /// [ohneKopieUmstufen]).
  bool _ohneKopie = false;
  bool _initialisierungLaeuft = false;
  bool _datenbankGeoeffnet = false;

  /// Gesetzt, wenn eine andere Instanz dieselbe Bibliothek hält. [initialize]
  /// bricht dann ab, BEVOR die Datenbank geöffnet wird – die Oberfläche zeigt
  /// statt der Bibliothek den [BibliothekBelegtScreen]. Siehe
  /// [Bibliothekssperre]: Nur eine wirklich belegte Sperre führt hierher, ein
  /// unbeantwortbarer Fall wird durchgelassen.
  bool _bibliothekBelegt = false;
  bool get bibliothekBelegt => _bibliothekBelegt;

  /// Die eingestellte Bibliothek, wenn sie sich beim Start nicht öffnen
  /// liess (siehe [LibraryLocation.wurzelMitBefund]). Solange gesetzt,
  /// bleibt [isReady] falsch, und der Start fragt nach.
  Bibliothekseintrag? _unerreichbar;
  Bibliothekseintrag? get unerreichbar => _unerreichbar;

  /// Gesetzt, wenn die Daten einer früheren Kennung im Container der
  /// alten App liegen und macOS sie dieser Fassung nicht freigibt (#510,
  /// siehe [FruehereDatenGesperrt]). Der Start fragt dann im
  /// `FruehereDatenScreen`, statt am alten Ort hängen zu bleiben.
  FruehereDatenGesperrt? _fruehereGesperrt;
  FruehereDatenGesperrt? get fruehereGesperrt => _fruehereGesperrt;

  /// Nach der Freigabe im Ordnerdialog oder dem bewussten Neubeginn.
  ///
  /// Die Tokenablage holt [main] vor dem ersten Bild aus dem Datenordner;
  /// war der gesperrt, fehlt sie noch.
  Future<void> fruehereDatenGeklaert() async {
    _fruehereGesperrt = null;
    Verbindungsdatei.tokenablage ??= await AppTokenablage.imDatenordner();
    await initialize();
  }

  /// Für diese Sitzung bewusst den Standardordner nehmen, obwohl die
  /// eingestellte Bibliothek nicht erreichbar ist. Beim nächsten Start
  /// wird wieder gefragt – das Laufwerk kann bis dahin angeschlossen sein.
  bool _standardordnerHingenommen = false;

  Future<void> oeffneStandardordner() {
    _standardordnerHingenommen = true;
    return initialize();
  }

  /// Der Ort, an dem es klemmt – für die Meldung, damit erkennbar ist, um
  /// WELCHE Bibliothek es geht, wenn mehrere in der Liste stehen.
  String? _belegterOrt;
  String? get belegterOrt => _belegterOrt;

  // Die Einbettungen für KI-Suche, „Ähnliche Fotos“ und Duplikatsuche
  // liegen im Vorrat der Datenbank (AppDatabase.einbettungenImSpeicher):
  // einmal geladen, über den Stand der Einbettungen geprüft und nach drei
  // Minuten Ruhe freigegeben – derselbe Vorrat wie an Server und Telefon.

  @visibleForTesting
  void clearEmbeddingCaches() => db.einbettungsvorratLeeren();

  /// Die Datenbank, deren Vorrat diese Sitzung benutzt hat – damit der
  /// Abbau dessen Uhr anhalten kann, auch wenn [db] nie gesetzt wurde.
  AppDatabase? _vorratsDb;

  Future<Map<String, Float32List>> cachedEmbeddings() =>
      (_vorratsDb = db).einbettungenImSpeicher();

  /// Einmal je Bibliothek: echte Bildgrössen statt der Grösse der Vorschau,
  /// und unter Linux und Windows neue Vorschauen für ProRAW, die LibRaw zu
  /// dunkel entwickelt hatte (siehe bildnachlauf.dart). Unter macOS
  /// entwickelt Core Image richtig; dort nur die Grössen. Im verbundenen
  /// Betrieb erledigt beides der Server.
  Future<void> _bildnachlaeufe() async {
    final laeufe = <(String, Future<int> Function())>[
      if (!Platform.isMacOS)
        (
          nachlaufRohvorschau,
          () => erneuereRohvorschauen(db, paths, importService),
        ),
      (nachlaufOriginalmasse, () => berichtigeOriginalmasse(db, paths)),
      // Falsch verknüpfte Live Photos lösen und neu zuordnen (#213).
      (
        Nachbearbeitung.nachlaufLivePhotoPaare,
        nachbearbeitung.repariereLivePhotoPaare,
      ),
      // Doppelte Gesichter auf den Videohälften von Live Photos (#226).
      // Nach den Paaren: Erst danach steht fest, welches Video eine
      // Videohälfte ist.
      (
        Nachbearbeitung.nachlaufLivePhotoGesichter,
        nachbearbeitung.entferneLivePhotoVideoGesichter,
      ),
      // Urheber und Rechte aus den Dateien, die vor Schema 105 ohne sie
      // hereinkamen (#542). Sonst stünden sie erst da, wenn jemand in den
      // Einstellungen die Vorlage anwendet – und die nähme dann auch
      // Fotos, deren Datei einen anderen Urheber nennt.
      (nachlaufUrheberangaben, () => leseUrheberangabenNach(db, paths)),
      // Welche Fotos von vor Schema 112 eine Gain Map tragen (#669).
      (nachlaufGainMaps, () => leseGainMapsNach(db, paths)),
    ];
    for (final (schluessel, lauf) in laeufe) {
      try {
        if (await db.aufgabeFertigAm(schluessel) != null) continue;
        await lauf();
        await db.merkeAufgabenlauf(schluessel);
      } catch (_) {
        // Beim nächsten Start noch einmal.
      }
    }
  }

  /// Ob die grau abgelegten Gesichtsausschnitte (#459) noch farbig neu
  /// entstehen müssen. Die Oberfläche reiht dann die Aufgabe ein (siehe
  /// [erneuereGraueAusschnitteLauf]) – erst sie kennt die Sprache für die
  /// Zeile in der Aufgabenleiste.
  final ausschnitteFarbigFaellig = ValueNotifier<bool>(false);

  /// Ohne Server einmal je Bibliothek: die grau abgelegten
  /// Gesichtsausschnitte farbig neu (siehe [erneuereGraueAusschnitte]).
  /// Verbunden tut es der Server, und die Kopie bekommt sie über den
  /// Abgleich.
  ///
  /// Danach nur noch, was dabei warten musste (gesperrt, im Papierkorb,
  /// Original nicht da) – still und nur für diese Gesichter; solange sie
  /// weiter warten, kostet es einen Blick in die Datenbank.
  Future<void> _pruefeGraueAusschnitte() async {
    try {
      if (await db.aufgabeFertigAm(nachlaufFarbigeAusschnitte) == null) {
        ausschnitteFarbigFaellig.value = true;
        return;
      }
      final offen = await offeneAusschnitte(paths);
      if (offen.isEmpty) return;
      await erneuereGraueAusschnitte(
        db,
        paths,
        nur: offen,
        abbrechen: () => _beendet,
      );
    } catch (e) {
      debugPrint('Gesichtsausschnitte: $e');
    }
  }

  /// Der Lauf der Aufgabe [nachlaufFarbigeAusschnitte] für
  /// [reiheAufgabeEin]: im Hintergrund, mit Fortschritt in der
  /// Aufgabenleiste und dort abzubrechen. Erst ein ganzer Lauf vermerkt die
  /// Aufgabe als erledigt (siehe [_fuehreAus]); ein abgebrochener beginnt
  /// beim nächsten Start von vorn und übergeht, was schon neu ist.
  Stream<ImportProgress> erneuereGraueAusschnitteLauf() {
    var abgebrochen = false;
    var zuletzt = (0, 0);
    // Erfüllt, sobald die Arbeit steht – das Kündigen wartet darauf, nicht
    // auf das Schliessen des Stroms (das seinerseits aufs Kündigen wartet).
    final angehalten = Completer<void>();
    late final StreamController<ImportProgress> strom;
    strom = StreamController<ImportProgress>(
      onListen: () async {
        try {
          final r = await erneuereGraueAusschnitte(
            db,
            paths,
            abbrechen: () => abgebrochen || _beendet,
            fortschritt: (erledigt, gesamt) {
              zuletzt = (erledigt, gesamt);
              strom.add(ImportProgress(erledigt, gesamt));
            },
          );
          // Beim Beenden der App angehalten: nicht als erledigt vermerken.
          if (r.weiter != null) throw StateError('pv_abgebrochen');
          strom.add(ImportProgress(zuletzt.$1, zuletzt.$2, getan: r.neu));
        } catch (e, st) {
          strom.addError(e, st);
        } finally {
          angehalten.complete();
          await strom.close();
        }
      },
      onCancel: () {
        abgebrochen = true;
        return angehalten.future;
      },
    );
    return strom.stream;
  }

  /// Exakte Rangfolge auf allen Einbettungen – und warum hier kein
  /// Vorfilter steht.
  ///
  /// Zwischen 3.16.0 und 3.18.0 lag hier ein persistenter SimHash-Index
  /// (`EmbeddingAnnIndex`), der die Rangfolge auf rund 12 % der
  /// Bibliothek einschränkte. An rund 10 000 echten CLIP-Vektoren gemessen,
  /// gegen die exakte Kosinus-Rangfolge:
  ///
  /// ```
  /// Ähnliche Fotos (60 gezeigt)   58,6 % Trefferquote, schlechteste 23 %
  /// KI-Suche (200 gereiht)        39,7 % Trefferquote, schlechteste 14 %
  /// ```
  ///
  /// Der nächste Nachbar fehlte in 3 von 25 bzw. 8 von 25 Abfragen. Die
  /// Liste war trotzdem voll – nur falsch besetzt, und **genau deshalb
  /// fällt es niemandem auf**. Der eingebaute Rückfall griff nie: Die
  /// Kandidatenmenge lag bei 484…1802, also stets über dem verlangten
  /// Mindestmass.
  ///
  /// **Es liess sich nicht nachbessern.** CLIP-Vektoren liegen in einem
  /// engen Kegel, in dem Vorzeichen-Hashes kaum trennen. Gemessener
  /// Durchlauf der Stellschrauben
  /// (`tool/messe_ann_stellschrauben_test.dart`):
  ///
  /// ```
  /// Tabellen x Bits   Kandidaten   Trefferquote
  ///   8 x 8 (wie war)     11 %         52,6 %
  ///   8 x 8 + Nachbarn    50 %         93,4 %
  ///  16 x 8 + Nachbarn    72 %         99,4 %
  ///  32 x 6              66 %         97,9 %
  ///  64 x 6              88 %        100,0 %
  /// ```
  ///
  /// Es gibt keinen Punkt mit hoher Trefferquote UND kleiner
  /// Kandidatenmenge: Wer 99 % will, muss drei Viertel der Bibliothek
  /// laden – und spart damit nichts mehr.
  ///
  /// **Und der Handel lohnte ohnehin nicht.** Gespart wurden 27 ms
  /// **einmal** und 14,6 MB (der alte Kommentar sprach von „mehreren
  /// hundert MB"; gemessen sind es 2 kB je Aufnahme). Gekostet wurden je
  /// Suche 5–6 ms für die Kennungsabfrage – die lief unbedingt, auch bei
  /// längst geladenem Index – plus 3 ms für die Teilmenge. Ab der dritten
  /// Suche war die Bilanz negativ.
  ///
  /// [cachedEmbeddings] lädt einmal und liegt danach im Speicher; das ist
  /// der ganze Vorteil, den es hier zu holen gibt.

  /// Die zusätzlichen Einbettungen der Video-Standbilder – **nur für die
  /// Suche** (siehe [Videoeinbettungen]), aus demselben Vorrat wie
  /// [cachedEmbeddings].
  Future<Map<String, List<Float32List>>> cachedVideoEinbettungen() =>
      (_vorratsDb = db).videoeinbettungenImSpeicher();

  /// Die Kandidaten der Textsuche aus den Zwischenspeichern (siehe
  /// `suchkandidatenAus` im Kern).
  Future<Map<String, Float32List>> suchkandidaten() async => suchkandidatenAus(
    await cachedEmbeddings(),
    await cachedVideoEinbettungen(),
  );

  /// Die Serienvorschläge – einmal gerechnet, nicht bei jedem Blick.
  ///
  /// **Warum das einen Zwischenspeicher braucht.** Die Rechnung kostet an
  /// der gewachsenen Bibliothek 260 ms (7441 Einbettungen, 499 Gruppen),
  /// und der grössere Teil davon ist das Kopieren der Einbettungen über
  /// die Isolate-Grenze, das [compute] für jeden Aufruf erneut macht.
  /// Gelaufen ist sie bis hierher **zweimal je Rundgang**: einmal beim
  /// Öffnen des Serienbildschirms und noch einmal, wenn die Werkzeugliste
  /// nach der Rückkehr ihre Zahl auffrischte. Wer mehrere Serien
  /// nacheinander übernahm, zahlte das jedes Mal.
  ///
  /// Gültig bleibt der Vorrat, solange sich an den Einbettungen nichts
  /// ändert (Import, Papierkorb, Sperren – siehe
  /// [AppDatabase.embeddingsGeneration]). Was der Anwender selbst
  /// erledigt, nimmt [serieErledigt] heraus; ein Neuaufbau ist dafür
  /// nicht nötig, denn eine übernommene Gruppe ist genau das, was die
  /// nächste Rechnung ohnehin weglassen würde.
  List<List<AssetData>>? _serienCache;
  int? _serienCacheGeneration;

  Future<List<List<AssetData>>> serienvorschlaegeGecacht() async {
    if (_serienCache != null &&
        _serienCacheGeneration == db.embeddingsGeneration) {
      return _serienCache!;
    }
    final gruppen = await serienvorschlaege(db, await cachedEmbeddings());
    _serienCache = gruppen;
    _serienCacheGeneration = db.embeddingsGeneration;
    return gruppen;
  }

  /// Diese Gruppe ist übernommen oder verworfen – aus dem Vorrat damit.
  void serieErledigt(List<AssetData> gruppe) {
    _serienCache?.removeWhere((g) => identical(g, gruppe));
    notifyListeners();
  }

  /// Alle auf einmal erledigt.
  void serienGeleert() {
    _serienCache = const [];
    _serienCacheGeneration = db.embeddingsGeneration;
    notifyListeners();
  }

  /// Die Prüfung „Aufnahmedaten“ (#203): wo der Dateiname ein anderes
  /// Datum nennt als die Bibliothek, und was gelten sollte – dieselben
  /// Regeln wie auf dem Server (`GET /api/v1/aufnahmedaten`). [nur]
  /// beschränkt auf eine Aufnahme (Infoblatt).
  ///
  /// Gelesen wird die Datei nur, wo der Name widerspricht und das Datum
  /// nicht geschätzt ist (an der Prüfbibliothek 25 Dateien); in einer
  /// verbundenen Kopie kommt sie dafür vom Server.
  Future<List<datumsvorschlag.Datumsvorschlag>> pruefeAufnahmedaten({
    String? nur,
  }) => datumsvorschlag.datumsvorschlaege(
    db,
    nur: nur,
    leseDatei: (pfad) async {
      final datei = await paths.bereit(pfad);
      if (!await datei.exists()) return null;
      return importService.pruefeAufnahmedatum(datei);
    },
  );

  /// Die Ortsvorschläge – was unverortete Aufnahmen von ihren zeitlichen
  /// Nachbarn erben könnten (siehe `services/ortsvorschlag.dart`).
  ///
  /// **Ohne Zwischenspeicher, anders als bei den Serien.** Die Rechnung
  /// braucht keine Einbettungen und keinen Isolatwechsel; an der echten
  /// Bibliothek (5351 ohne Ort, 2092 mit) kostet sie **2 ms**. Ein
  /// Vorrat wäre hier nur eine zweite Wahrheit, die veralten kann.
  ///
  /// Abgelehnte Bündel bleiben abgelehnt: Der Vorschlag entsteht bei
  /// jedem Aufruf neu aus den Daten, und ohne das Gedächtnis stünde ein
  /// „nein" beim nächsten Öffnen wieder da.
  Future<List<Ortsbuendel>> ortsvorschlagsbuendel() async {
    final daten = await db.ortsvorschlagsdaten();
    final vorschlaege = ortsvorschlaege(daten.ohneOrt, daten.verortet);
    if (vorschlaege.isEmpty) return const [];
    final zeiten = {for (final o in daten.ohneOrt) o.id: o.wann};
    final verworfen = await db.verworfeneOrtsvorschlagsschluessel();
    return [
      for (final b in buendleOrtsvorschlaege(vorschlaege, zeiten))
        if (!verworfen.contains(b.schluessel)) b,
    ];
  }

  /// Übernimmt ein Bündel: Die Aufnahmen bekommen den Ort ihrer Nachbarn,
  /// gekennzeichnet als geerbt ([Assets.ortGeerbt]).
  ///
  /// Die ausgeschriebenen Ortsnamen gehen im selben Befehl mit – dieselbe
  /// Umkehr-Geokodierung, die auch beim Import läuft. Ohne sie stünde die
  /// Aufnahme mit einer Koordinate und ohne Ortsnamen da, und die
  /// Ortsgruppen der Übersicht sähen sie nicht. Im Befehl und nicht
  /// hinterher selbst geschrieben (#628): Eine mit dem Server verbundene
  /// Kopie darf nicht an ihm vorbei schreiben.
  Future<void> uebernimmOrtsbuendel(Ortsbuendel buendel) async {
    final ids = [for (final v in buendel.vorschlaege) v.assetId];
    final treffer = geocoder?.lookup(buendel.breite, buendel.laenge);
    await db.fuehreAus(
      OrtsvorschlagUebernehmen(
        ids,
        buendel.breite,
        buendel.laenge,
        land: treffer?.country,
        region: treffer?.state,
        stadt: treffer?.city,
      ),
    );
    notifyListeners();
  }

  Timer? _autoBackupTimer;
  Timer? _trashPurgeTimer;
  bool _trashPurgeRunning = false;

  /// Schwelle für "Ähnliche mit auswählen" (Personen-Tab) – zentral hier
  /// statt lokal im Screen gehalten, damit sie auch im "Werkzeuge"-Bereich
  /// eingestellt werden kann. 0.363 ist der von OpenCV Zoo für SFace
  /// dokumentierte Kosinus-Ähnlichkeits-Schwellwert für "gleiche Person"
  /// (gilt seit der Landmark-Ausrichtung vor dem Embedding, siehe
  /// FaceEngineService.alignFace – mit dem vorherigen reinen
  /// Bounding-Box-Crop lagen die Werte auf einer anderen, unkalibrierten
  /// Skala).
  ///
  /// Wird beim Start aus [AppSettings] geladen und beim Ändern dorthin
  /// zurückgeschrieben – vorher lag der Wert nur im Speicher und der
  /// Regler stand nach jedem Programmstart wieder auf dem Ausgangswert,
  /// ohne dass das irgendwo stand.
  double faceSimilarityThreshold = 0.363;

  Future<void> ladeGesichtsSchwelle() async {
    faceSimilarityThreshold = await db.faceSimilarityThresholdWert();
    vorschlaegeAutomatischAb = await db.vorschlaegeAutomatischAbWert();
    notifyListeners();
  }

  /// Ab welcher Sicherheit Vorschläge der Wiedererkennung von selbst
  /// übernommen werden; `null` = nie (Issue #135).
  double? vorschlaegeAutomatischAb;

  Future<void> setVorschlaegeAutomatischAb(double? ab) async {
    vorschlaegeAutomatischAb = ab;
    notifyListeners();
    await db.fuehreAus(VorschlaegeAutomatischSetzen(ab));
  }

  /// Setzt die allgemeine Schwelle. Die persönlichen Schwellen einzelner
  /// Personen werden dabei mitgezogen (siehe
  /// `AppDatabase.setFaceSimilarityThreshold`).
  Future<void> setFaceSimilarityThreshold(double value) async {
    faceSimilarityThreshold = value;
    notifyListeners();
    await db.fuehreAus(GesichtsschwelleSetzen(value));
  }

  /// Siehe [Auswertungen.schwelleFuerPerson].
  double schwelleFuerPerson(PersonData person) =>
      auswertungen.schwelleFuerPerson(person);

  /// Wer könnte auf [einbettung] zu sehen sein?
  ///
  /// Gibt `null` zurück, wenn nichts nahe genug ist – der Regelfall bei
  /// einem fremden Gesicht, und richtig so: Ein falscher Vorschlag, den
  /// jemand übersieht und bestätigt, kostet eine falsche Zuordnung.
  ///
  /// [ausser] lässt eine Person aus. Gebraucht beim Umbenennen: Dort ist
  /// die aktuelle Zuordnung bekannt, und sie sich selbst vorzuschlagen
  /// hilft niemandem.
  /// Die Kerne der benannten Personen, solange sich an den Zuordnungen
  /// nichts geaendert hat.
  ///
  /// **Warum das gemerkt gehoert.** Sie zu bilden heisst: 2366
  /// Einbettungen zu je 512 Zahlen laden und mitteln. An der echten
  /// Bibliothek kostet das **62 ms warm und 507 ms beim ersten Mal** –
  /// und [personenvorschlag] laeuft bei jedem Tippen auf ein Gesicht,
  /// beim Oeffnen des Infoblatts und bei jedem Schritt durch die
  /// Gesichter-Durchsicht. Gerechnet wurde dabei jedes Mal dasselbe.
  List<Personenkern>? _kerne;
  Map<String, double>? _schwellen;
  String? _abdruck;

  /// Woran erkannt wird, dass der Vorrat nicht mehr gilt – **eine
  /// Abfrage, 3,5 ms.**
  ///
  /// **Nicht ueber `tableUpdates`.** Der Weg gaebe es, und er waere
  /// billiger; er meldet aber ueber einen Strom, also **spaeter** als der
  /// naechste Aufruf. Wer ein Gesicht benennt und sofort das naechste
  /// antippt, bekaeme den Vorschlag von vorhin. Dass in der Bedienung
  /// meist ein Wimpernschlag dazwischenliegt, ist keine Zusicherung.
  ///
  /// Gezaehlt wird nicht nur, WIE VIELE Gesichter zugeordnet sind,
  /// sondern auch WEM: Die Summe aus Gesichts- und Personenzeile faengt
  /// das Umhaengen einer Zuordnung, das Zahl und Zeilenzahl unveraendert
  /// liesse. Und die Schwellen kommen mit, weil eine Ablehnung sie
  /// verschiebt, ohne ein einziges Gesicht anzufassen.
  ///
  /// Gezählt wird genau, was [einbettungenZugeordneterGesichter] liefert:
  /// ohne ungeprüfte automatische Zuordnungen (#626 – wer eine bestätigt,
  /// ändert damit den Abdruck), ohne gesperrte und gelöschte Fotos. Vorher zählte der Abdruck sie mit,
  /// das Sperren änderte ihn also nicht, und der Vorrat schlug weiter einen
  /// Namen aus Fotos vor, die eben weggeschlossen worden waren (#403).
  static const _abdruckSql =
      'SELECT count(*) AS n, coalesce(sum(f.rowid),0) AS a, '
      'coalesce(sum(p.rowid),0) AS b, coalesce(sum(f.rowid*p.rowid),0) AS c, '
      '(SELECT count(*) FROM people) AS pn, '
      '(SELECT coalesce(sum(coalesce(similarity_threshold,0)),0) FROM people) '
      '  AS ps '
      'FROM faces f JOIN people p ON p.id = f.person_id '
      'JOIN assets s ON s.id = f.asset_id '
      'WHERE f.embedding IS NOT NULL AND f.automatisch_zugeordnet = 0 '
      '  AND s.is_trashed = 0 AND s.is_locked = 0';

  Future<String> _zuordnungsabdruck() async {
    final z = await db.customSelect(_abdruckSql).getSingle();
    return [
      z.read<int>('n'),
      z.read<int>('a'),
      z.read<int>('b'),
      z.read<int>('c'),
      z.read<int>('pn'),
      z.read<double>('ps'),
    ].join('/');
  }

  Future<List<Personenkern>> _personenkerne() async {
    final abdruck = await _zuordnungsabdruck();
    final vorrat = _kerne;
    if (vorrat != null && abdruck == _abdruck) return vorrat;

    final roh = await db.einbettungenZugeordneterGesichter();
    final leute = {for (final p in await db.select(db.people).get()) p.id: p};
    final gebildet = personenkerne([
      for (final e in roh)
        if (leute.containsKey(e.personId))
          (personId: e.personId, vektor: floatsFromEmbeddingBlob(e.vektor)),
    ]);
    _kerne = gebildet;
    // Die Schwellen wandern mit in den Vorrat, der Name NICHT: Wer
    // umbenannt wird, soll beim naechsten Vorschlag seinen neuen Namen
    // tragen, und dafuer wird die Person unten frisch geladen.
    _schwellen = {
      for (final e in leute.entries)
        if (e.value.similarityThreshold != null)
          e.key: e.value.similarityThreshold!,
    };
    _abdruck = abdruck;
    return gebildet;
  }

  /// Wer [einbettung] sein könnte – für die Vorauswahl beim Benennen.
  ///
  /// [ausser] ist die Person, die das Gesicht schon hat. Mit [gesichtId]
  /// fallen auch die Personen heraus, für die dieses Gesicht abgelehnt
  /// oder von denen es gelöst wurde (#626): Wer ein Gesicht gerade von
  /// einer Person gelöst hat, soll beim Benennen nicht wieder sie
  /// vorausgewählt finden.
  Future<PersonData?> personenvorschlag(
    Uint8List? einbettung, {
    String? ausser,
    String? gesichtId,
  }) async {
    if (einbettung == null) return null;
    final alleKerne = await _personenkerne();
    // Erst hier, nicht im Vorrat: Der gilt fuer alle Aufrufer, und eine
    // Person auszulassen ist die Sache dieses einen.
    final ohne = {
      ?ausser,
      if (gesichtId != null)
        ...await db.abgelehntePersonenFuerGesicht(gesichtId),
    };
    final kerne = ohne.isEmpty
        ? alleKerne
        : [
            for (final k in alleKerne)
              if (!ohne.contains(k.personId)) k,
          ];
    final treffer = besterTreffer(
      floatsFromEmbeddingBlob(einbettung),
      kerne,
      schwelleFuer: (id) => _schwellen?[id] ?? faceSimilarityThreshold,
    );
    if (treffer == null) return null;
    return (db.select(
      db.people,
    )..where((t) => t.id.equals(treffer.personId))).getSingleOrNull();
  }

  /// Siehe [Auswertungen.insEnglische].
  Future<String> insEnglische(String text) => auswertungen.insEnglische(text);

  String? _modelsDir;
  String get modelsDir => _modelsDir!;

  /// Einmalige Anfrage von "Foto in der Timeline anzeigen" (Kontextmenü der
  /// Vollbildansicht): [HomeShell] wechselt beim nächsten Build auf den
  /// Timeline-Tab und reicht die ID an [MonthGroupedAssetGrid] weiter, das
  /// dorthin scrollt und das Foto kurz hervorhebt. Absichtlich ohne eigenen
  /// `notifyListeners()`-Aufruf beim Zurücksetzen (siehe
  /// [clearTimelineHighlightRequest]) – der einmalige Verbrauch reicht, ein
  /// zusätzlicher Rebuild dafür wäre unnötig.
  String? _timelineHighlightAssetId;
  String? get timelineHighlightAssetId => _timelineHighlightAssetId;

  void requestTimelineHighlight(String assetId) {
    _timelineHighlightAssetId = assetId;
    notifyListeners();
  }

  void clearTimelineHighlightRequest() {
    _timelineHighlightAssetId = null;
  }

  /// Einmalige Anfrage „zeig mir den Bereich mit dieser Nummer".
  ///
  /// Dieselbe Machart wie [requestTimelineHighlight] daneben, und aus
  /// demselben Grund: Ein Bildschirm tief im Arbeitsbereich kann die
  /// Menüleiste nicht selbst umschalten – sie liegt über ihm. Gebraucht
  /// wird das vom Gesundheitsbildschirm, der offene Arbeit meldet und den
  /// Weg dorthin anbieten will, ohne die Maschinerie dahinter ein zweites
  /// Mal zu bauen.
  ///
  /// Die Nummern stehen in [Hauptbereich]; hier steht bewusst nur ein
  /// `int`, damit die Zustandsklasse nichts von der Oberfläche wissen muss.
  int? _bereichswunsch;
  int? get bereichswunsch => _bereichswunsch;

  void zeigeBereich(int nummer) {
    _bereichswunsch = nummer;
    notifyListeners();
  }

  void bereichswunschErledigt() {
    _bereichswunsch = null;
  }

  Future<void> initialize() async {
    if (_initialisierungLaeuft) return;
    _initialisierungLaeuft = true;
    _initialisierungsfehler = null;
    _abgebrocheneUmstufung = null;
    _ready = false;
    try {
      await _initialize();
    } on FruehereDatenGesperrt catch (e) {
      // Vor allem anderen geworfen, beim ersten Blick in den Datenordner:
      // Es ist nichts geöffnet und nichts geschrieben.
      await _raeumeFehlgeschlagenenStartAuf();
      _fruehereGesperrt = e;
      notifyListeners();
    } catch (e, spur) {
      debugPrint('Photo Vault konnte nicht initialisiert werden: $e');
      debugPrintStack(stackTrace: spur);
      await _raeumeFehlgeschlagenenStartAuf();
      _bibliothekBelegt = false;
      _belegterOrt = null;
      _unerreichbar = null;
      _initialisierungsfehler = e.toString();
      _abgebrocheneUmstufung = await _kopieVorAbgebrochenerUmstufung();
      notifyListeners();
    } finally {
      _initialisierungLaeuft = false;
    }
  }

  /// Nach einem Startfehler: wann die Kopie vor einer Umstufung entstand,
  /// die nicht zu Ende kam (#789) – ihr Merker liegt noch neben der Datei.
  /// Dann bietet der Start an, sie zurückzuholen und neu umzustufen.
  DateTime? get abgebrocheneUmstufung => _abgebrocheneUmstufung;
  DateTime? _abgebrocheneUmstufung;

  Future<DateTime?> _kopieVorAbgebrochenerUmstufung() async {
    try {
      final root = await LibraryLocation.currentRoot();
      final datei = File(p.join(root.path, 'library.sqlite'));
      if (!await Umstufungskopie.merker(datei).exists()) return null;
      final k = Umstufungskopie.vorhandene(datei).firstOrNull;
      return k == null ? null : await k.datei.lastModified();
    } on Object {
      return null;
    }
  }

  /// Holt nach einer abgebrochenen Umstufung ([abgebrocheneUmstufung]) die
  /// Kopie von davor zurück und startet neu, was erneut umstuft.
  ///
  /// Anders als [stelleVorigeFassungWiederHer] auch in einer verbundenen
  /// Bibliothek: Seit der Kopie ließ sie sich nie öffnen, also weiss der
  /// Abgleich nichts, was in ihr fehlte.
  Future<void> umstufungNeuBeginnen() async {
    if (_initialisierungLaeuft) return;
    try {
      // Währenddessen darf keine zweite Instanz die Datei öffnen.
      final ort = await LibraryLocation.wurzelMitBefund();
      final befund = await Bibliothekssperre.nimm(ort.wurzel);
      if (befund.zustand == Sperrzustand.belegt) {
        throw StateError('pv_bibliothek_belegt');
      }
      try {
        final root = await LibraryLocation.currentRoot();
        await Umstufungskopie.stelleWiederHer(
          File(p.join(root.path, 'library.sqlite')),
        );
      } finally {
        await Bibliothekssperre.gib();
      }
    } catch (e) {
      _initialisierungsfehler = '$e';
      notifyListeners();
      return;
    }
    await initialize();
  }

  /// Nach [UmstufungOhneKopie], auf ausdrücklichen Wunsch: Der nächste
  /// Versuch stuft um, ohne vorher eine Kopie anzulegen.
  Future<void> ohneKopieUmstufen() {
    _ohneKopie = true;
    return initialize();
  }

  /// Vor dem Beenden der App (#215): Abgleich anhalten, Rechenhilfe
  /// beenden und die Datenbank schliessen – solange alle Isolate noch
  /// leben.
  ///
  /// **Warum.** Bisher endete die App, ohne irgendetwas zu schliessen. Die
  /// Verbindung im Hintergrund-Isolat räumte die Dart-Laufzeit erst beim
  /// Herunterfahren ab, über Finalizer und in beliebiger Reihenfolge. Am
  /// verbundenen Rechner stürzte die App dabei in `sqlite3_finalize` ab
  /// („Photo Vault wurde unerwartet beendet“, 3.46.0 und 3.47.2). Ein
  /// geschlossenes drift gibt seine Anweisungen und die Verbindung selbst
  /// frei; für die Finalizer bleibt nichts übrig.
  ///
  /// Jeder Schritt mit Frist: Hängt ein Schreibvorgang oder der Server,
  /// soll das Beenden nicht hängen.
  Future<void> vorDemBeenden() async {
    if (_beendet) return;
    _beendet = true;
    _backupKoordinator?.sperre();
    _autoBackupTimer?.cancel();
    _trashPurgeTimer?.cancel();
    _ordnerTimer?.cancel();
    _referenzAbgleich?.beende();
    _referenzAbgleich = null;
    _modellFreigabeTimer?.cancel();
    _speicherUhr?.cancel();
    _heimnetzUhr?.cancel();
    _kalenderUhr?.cancel();
    Future<void> mitFrist(String was, Future<void> Function() schritt) async {
      try {
        await schritt().timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('Beenden: $was – $e');
      }
    }

    for (final abo in _vorratAbos) {
      unawaited(abo.cancel());
    }
    await mitFrist('Import', () async => _importlauf?.verwerfe());
    await mitFrist('Abgleich', () async => abgleich?.beende());
    await mitFrist('Rechenhilfe', beendeRechenhilfe);
    if (_datenbankGeoeffnet) {
      // Das Ende einer begonnenen Restaurierung kann noch auf die
      // Datenbank zugreifen. Erst ihre Warteschlange anhalten – sofern es
      // sie schon gibt (die Startbildschirme schliessen auch vorher).
      if (_restoreQueueAngelegt) {
        await mitFrist('Restaurierung', () async => restoreQueue.beende());
      }
      // Geladene Modelle freigeben, solange ihre Halter noch leben; sonst
      // bleiben sie bis zum Prozessende im Speicher.
      await mitFrist('Modelle', _sweepIdleModels);
      await mitFrist('Datenbank', () => db.close());
      _datenbankGeoeffnet = false;
    }
  }

  var _beendet = false;

  /// Schliesst die Datenbank vor einem Vorgang, nach dem die App neu
  /// starten muss: Verlegen, Zurücksetzen, Wechseln der Bibliothek,
  /// Verbinden mit dem Server oder Trennen.
  ///
  /// Über diesen Weg und nicht über `db.close()`, damit
  /// [datenbankGeschlossen] stimmt: Scheitert der Vorgang danach, ist die
  /// App ohne Datenbank unbedienbar, und die Oberfläche muss zum Neustart
  /// auffordern, statt nur den Fehler zu melden (GRU-101).
  Future<void> schliesseDatenbank() async {
    _datenbankGeschlossen = true;
    // Die Restaurierung wartet auf Leerlauf und fragt danach die
    // Datenbank – nach dem Schliessen liefe das ins Leere (wie in
    // [vorDemBeenden]).
    if (_restoreQueueAngelegt) restoreQueue.beende();
    await db.close();
  }

  /// Ob [schliesseDatenbank] gelaufen ist – dann geht bis zum Neustart
  /// nichts mehr, was die Datenbank braucht.
  bool get datenbankGeschlossen => _datenbankGeschlossen;
  bool _datenbankGeschlossen = false;

  /// Für Prüfstände, die [db] selbst setzen: Die Datenbank gilt dann als
  /// geöffnet, und [vorDemBeenden] schliesst sie.
  @visibleForTesting
  void datenbankAlsGeoeffnet() => _datenbankGeoeffnet = true;

  Future<void> _raeumeFehlgeschlagenenStartAuf() async {
    _autoBackupTimer?.cancel();
    backupwarnung.value = null;
    laufendeSicherung.value = null;
    _trashPurgeTimer?.cancel();
    _ordnerTimer?.cancel();
    _referenzAbgleich?.beende();
    _referenzAbgleich = null;
    _modellFreigabeTimer?.cancel();
    _kalenderUhr?.cancel();
    _kalenderUhr = null;
    _vorratsDb?.einbettungsvorratLeeren();
    _autoBackupTimer = null;
    _trashPurgeTimer = null;
    _ordnerTimer = null;
    _modellFreigabeTimer = null;
    if (_datenbankGeoeffnet) {
      try {
        await db.close();
      } catch (_) {
        // Der ursprüngliche Startfehler bleibt die aussagekräftige Meldung.
      }
      _datenbankGeoeffnet = false;
    }
    await Bibliothekssperre.gib();
  }

  Future<void> _initialize() async {
    _backupKoordinator?.sperre();
    _backupKoordinator = null;
    // ERST die Bibliothek beanspruchen, DANN die Datenbank öffnen. Zwei
    // Instanzen auf derselben Datei zeigen verschiedene Stände, lassen
    // Hintergrundaufgaben doppelt laufen und schreiben abwechselnd
    // übereinander. Die Wartezeit aus AppDatabase.sperrwartezeitMs wendet
    // den Schaden ab, nicht die Verwirrung.
    final ort = await LibraryLocation.wurzelMitBefund();
    if (ort.unerreichbar != null && !_standardordnerHingenommen) {
      _unerreichbar = ort.unerreichbar;
      notifyListeners();
      return;
    }
    _unerreichbar = null;
    final wurzel = ort.wurzel;
    final befund = await Bibliothekssperre.nimm(wurzel);
    if (befund.zustand == Sperrzustand.belegt) {
      _bibliothekBelegt = true;
      _belegterOrt = wurzel.path;
      notifyListeners();
      return;
    }
    _bibliothekBelegt = false;
    _belegterOrt = null;

    final bibliothek = await LibraryLocation.currentRoot();
    final ohneKopie = _ohneKopie;
    _ohneKopie = false;
    try {
      db = await AppDatabase.open(
        bibliothek,
        kopieVorUmstufung: !ohneKopie,
        beiKopie: (stufe) {
          _kopieVorUmstufung = stufe;
          notifyListeners();
        },
      );
    } finally {
      _kopieVorUmstufung = null;
    }
    _datenbankGeoeffnet = true;
    paths = await StoragePaths.oeffne(
      Directory(p.join(bibliothek.path, 'library')),
    );
    final lokal = await LibraryLocation.datenordner();
    final ortKennung = await Bibliotheksgeraetedaten.kennung(paths);
    paths.referenzen = OriginalReferenzen(
      File(p.join(lokal.path, 'originalorte', '$ortKennung.json')),
    );
    ordnerGesehenDatei = File(
      p.join(lokal.path, 'ueberwachter_ordner', '$ortKennung.json'),
    );
    try {
      await paths.referenzen!.laden();
      for (final e in paths.referenzen!.ordner.entries) {
        await FolderAccess.forCurrentPlatform().resolveRoot(
          path: e.value,
          token: paths.referenzen!.zugriffe[e.key],
        );
      }
    } on Object {
      paths.referenzen = null;
      paths.referenzenLadefehler = true;
    }
    await erholeTresorDateiwechsel();
    // Die Kopie einer Bibliothek auf dem Server? Dann gleich hier den
    // Abgleich einrichten – vor allem anderen, das schreiben könnte.
    verbindung = await Verbindungsdatei.lies(bibliothek);
    // Bis der Server sich meldet, bleibt die Karte einer verbundenen
    // Bibliothek leer; nur eine lokale holt selbst (#180, IMP-122).
    setzeKachelserver(null, verbunden: verbunden);
    if (verbunden) await _verbinde();
    modelProcessingState = ModelProcessingState(paths.modelProcessingStateFile);
    _outdatedModelPipelines = await modelProcessingState!.initialize(
      ModelProcessingState.currentFingerprints(),
    );
    importService = ImportService(db, paths);
    // Was beim letzten Mal mitten im Tausch einer Bearbeitung endete
    // (#766): vorwärts oder zurück, bevor etwas die Aufnahme zeigt. Eine
    // verbundene Kopie tauscht nicht selbst (#250).
    if (!verbunden) {
      try {
        final n = await schliesseBearbeitungenAb(
          db: db,
          paths: paths,
          importe: importService,
        );
        if (n > 0) debugPrint('$n unterbrochene Bearbeitungen abgeschlossen');
      } on Object catch (e) {
        debugPrint('Unterbrochene Bearbeitungen: $e');
      }
    }
    backupService = BackupService(db, paths);
    restoreQueue = RestoreQueueService(db, paths, waitForIdle: true)
      ..hochskaliertAblegen = _legeHochskaliertAb;

    // Nicht mehr selbst aus dem App-Support-Ordner gebaut: Unter Windows
    // liegt der Datenordner im MSIX-Paket woanders als in der
    // ausgepackten Fassung, und diese Stelle hier hätte sonst weiter auf
    // den Paketbehälter gezeigt, während die Bibliothek am alten Ort
    // liegt - Modelle und Geodaten wären grundlos neu heruntergeladen
    // worden. LibraryLocation.datenordner() entscheidet das an einer
    // Stelle für alle.
    final datenordner = await LibraryLocation.datenordner();
    _modelsDir = p.join(datenordner.path, 'models');
    await Directory(_modelsDir!).create(recursive: true);
    modelDownloadService = ModelDownloadService(_modelsDir!);
    // Die Objektivprofile aus Lensfun (#792) liegen bei den Modellen.
    Objektivprofile.modellordner = _modelsDir;

    final geoDataDir = p.join(datenordner.path, 'geodata');
    await Directory(geoDataDir).create(recursive: true);
    geoDataDownloadService = GeoDataDownloadService(geoDataDir);

    // Reste abgebrochener Modell-Downloads wegräumen, bevor irgendetwas
    // den Modellordner ansieht – sie sind nutzlos und können mehrere
    // hundert MB belegen (Audit-Fund).
    unawaited(modelDownloadService.raeumeAbgebrocheneDownloads());
    unawaited(modelDownloadService.raeumeAbgeloesteModelle());
    // Welche Bibliothek ist offen? Nur anzeigen, wenn es eine Wahl gibt.
    try {
      final bekannt = await LibraryLocation.bekannte();
      if (bekannt.length > 1) {
        aktiveBibliothek = bekannt.where((b) => b.istAktiv).firstOrNull;
      }
    } catch (e) {
      debugPrint('Bibliotheksliste nicht lesbar: $e');
    }

    await ladeGesichtsSchwelle();
    // Vor dem ersten Bild und nicht erst über den Einstellungsstrom in
    // main.dart: Sonst zeichnete die erste Karte einen Atemzug lang die
    // schlüssellose Fassung und lüde ihre Kacheln zweimal.
    setzeCartoSchluessel(await db.cartoSchluesselWert());
    setzeEigeneKarte(await db.eigeneKarteWert());
    setzeKarteHochaufloesend(await db.karteHochaufloesendWert());
    _maxGleichzeitig = await db.maxGleichzeitigeAufgaben();
    await _loadModelsIfPresent();
    ladeOrtsverzeichnisBeimStart();
    // Was bis 3.49.8 hinter einer Hauptversion im Papierkorb oder neben
    // einem gelöschten Live-Photo-Foto unsichtbar blieb (#254). Verbunden
    // erledigt das der Server.
    if (!verbunden) {
      unawaited(
        db.repariereVerdeckteZugehoerige().then((n) {
          if (n > 0) debugPrint('$n verdeckte Aufnahmen in Ordnung gebracht');
        }, onError: (Object e) => debugPrint('Verdeckte Aufnahmen: $e')),
      );
    }
    if (!verbunden) unawaited(_bildnachlaeufe());
    if (!verbunden) unawaited(_pruefeGraueAusschnitte());
    await clearDecryptCache();

    // Crash-Safety: ein Restaurierungs-Auftrag, der beim letzten Beenden
    // noch "running" war (App wurde mitten in der Verarbeitung beendet/ist
    // abgestürzt), zurück auf "queued" setzen und die Warteschlange dann
    // fortsetzen – siehe AppDatabase.resetStuckRunningRestoreJobs.
    await db.resetStuckRunningRestoreJobs();
    if (!verbunden) unawaited(restoreQueue.resumeWhenIdle());

    // Automatisches Backup läuft nur, während die App offen ist (kein
    // Hintergrunddienst) – einmal direkt beim Start prüfen (falls das
    // Intervall während der App war geschlossen abgelaufen ist) und danach
    // regelmäßig, damit es auch bei einer lange offenen Sitzung nicht erst
    // beim nächsten Neustart nachgeholt wird.
    //
    // Auch verbunden (#206): Bis 3.46 startete der Zeitgeber dort gar nicht
    // erst, weil die Sicherung an der abgeglichenen Markierung scheiterte.
    unawaited(runAutoBackupIfDue());
    _autoBackupTimer = Timer.periodic(
      const Duration(minutes: 30),
      (_) => runAutoBackupIfDue(),
    );

    // Die Namen der Termine (#763) – im selben Takt wie die Sicherung.
    unawaited(ladeTermine());
    _kalenderUhr = Timer.periodic(
      const Duration(minutes: 30),
      (_) => unawaited(ladeTermine()),
    );

    // Automatischer Papierkorb-Ablauf – aus demselben Grund (kein
    // Hintergrunddienst) ebenfalls einmal direkt beim Start geprüft und
    // danach regelmäßig. Ein gröberes Intervall als beim Backup reicht hier,
    // da "nach N Tagen" ohnehin keine Sekundengenauigkeit braucht.
    if (!verbunden) {
      unawaited(purgeExpiredTrashIfDue());
      _trashPurgeTimer = Timer.periodic(
        const Duration(hours: 6),
        (_) => purgeExpiredTrashIfDue(),
      );
    }

    richteOrdnertaktEin();

    // Gibt KI-Modelle frei, die seit dem letzten Durchlauf nicht mehr in
    // Benutzung sind (siehe ModellHalter.freigebenWennUnbenutzt) – das ist
    // der Gegenpart zum bedarfsweisen Laden: ohne das hier bliebe ein einmal
    // benutztes Modell bis zum Beenden der App im Speicher.
    _modellFreigabeTimer = Timer.periodic(
      const Duration(minutes: 2),
      (_) => _sweepIdleModels(),
    );

    _ready = true;
    notifyListeners();

    // Erst jetzt: Vorher wüsste sie nicht, welche Modelle hier liegen.
    if (verbindung?.rechenhilfe ?? false) _starteRechenhilfe();

    // Eine beim letzten Beenden unfertige Hintergrundanalyse fortsetzen.
    // Sie ist nach einem Import mit mehreren tausend Fotos stundenlang
    // unterwegs – die App zwischendurch zu schließen ist der Normalfall,
    // und ohne diesen Aufruf bliebe die Bibliothek halb ausgewertet, bis
    // der nächste Import läuft oder jemand den Knopf in den Werkzeugen
    // findet (Audit-Fund). Ein eigener Fortschrittsstand ist dafür nicht
    // nötig: Jede Stufe ermittelt selbst, welche Fotos ihr noch fehlen,
    // und ist damit gefahrlos wiederholbar. Erst NACH `_ready`, damit der
    // Start der Oberfläche nicht darauf wartet.
    if (!verbunden && await db.autoAnalyzeAfterImportEnabled()) {
      unawaited(starteHintergrundanalyse());
    }

    // Ohne Server stapelt dieser Rechner selbst. Was eine neue Fassung
    // zusätzlich als dieselbe Aufnahme erkennt, käme sonst erst beim
    // nächsten Import dieser Datei zusammen (#365). Verbunden tut es der
    // Server, und die Kopie erfährt es über den Abgleich.
    if (!verbunden && await db.formateStapeln()) {
      unawaited(
        db.stapleFormate().then<void>(
          (_) {},
          onError: (Object e) => debugPrint('Formatstapel beim Start: $e'),
        ),
      );
      unawaited(stapleMessengerKopien());
    }
  }

  /// Sucht Messenger-Kopien und legt sie unter ihr Original (#513) – beim
  /// Start nur unter dem, was seit dem letzten Lauf dazukam, nach dem
  /// Einschalten der Formatstapel in der ganzen Bibliothek (#536, siehe
  /// [kopien.stapleMessengerKopien]). Verbunden tut es der Server. Ein
  /// Fehler bleibt im Protokoll: Es ist eine Aufräumarbeit, kein Auftrag
  /// des Nutzers.
  Future<void> stapleMessengerKopien() async {
    if (verbunden) return;
    try {
      await kopien.stapleMessengerKopien(db, paths);
    } on Object catch (e) {
      debugPrint('Messenger-Kopien: $e');
    }
  }

  // --- Verbundener Betrieb (Issue #86, Stufe 2) -------------------------

  /// Bricht ab, bevor etwas geschieht, wenn die Bibliothek verbunden ist:
  /// Was Dateien schreibt (Sperren, Entwickeln, endgültig Löschen …), geht
  /// in der Kopie noch nicht – der Server ist der einzige Schreiber, und
  /// Dateien wandern bisher nur von ihm her. Die Oberfläche macht aus dem
  /// Abbruch einen Hinweis (siehe serversperre.dart).
  void _nurOhneServer() {
    if (verbunden) throw StateError('pv_nur_ueber_server');
  }

  // --- Familienkalender (#763) ---------------------------------------------

  /// Wo die Kalender liegen: verbunden beim Konto auf dem Server, sonst in
  /// `kalender.json` neben der Datenbank (siehe kalenderquellen.dart, warum
  /// nicht in der Bibliothek).
  Kalenderverwaltung get kalender {
    final a = abgleich;
    if (a != null) return Serverkalender(a.verbindung);
    return LokalerKalender(Kalenderablage.neben(paths.root.parent), db);
  }

  /// Die Termine mit Fotos – eigene und, verbunden, die von Partnern, die
  /// sie mitgeben. Leer, solange kein Kalender eingerichtet ist.
  List<Termin> get termine => _termine;
  List<Termin> _termine = const [];

  /// Die Namen der Tage für die Zeitleiste; ändert sich mit [termine].
  final tagestitel = ValueNotifier<Tagestitel>(Tagestitel.leer);

  Timer? _kalenderUhr;
  Future<void>? _termineLaden;

  /// Liest die Termine neu – beim Öffnen, alle halbe Stunde (neue Fotos
  /// können einen Termin erst zu einem mit Fotos machen) und nach jeder
  /// Änderung an den Kalendern. Ein Fehler lässt die bisherigen stehen.
  Future<void> ladeTermine() =>
      _termineLaden ??= _ladeTermine().whenComplete(() => _termineLaden = null);

  Future<void> _ladeTermine() async {
    if (_datenbankGeschlossen || _beendet) return;
    final List<Termin> neu;
    try {
      neu = await kalender.termine();
    } on Object catch (e) {
      debugPrint('Termine nicht geladen: ${e.runtimeType}');
      return;
    }
    if (_beendet || listEquals(neu, _termine)) return;
    _termine = List.unmodifiable(neu);
    db.kalendertermine = _termine;
    tagestitel.value = Tagestitel(_termine);
    notifyListeners();
  }

  /// Gesetzt, wenn diese Bibliothek die Kopie einer Bibliothek auf einem
  /// Server ist (siehe `Verbindungsdatei`).
  Verbindungsdatei? verbindung;
  bool get verbunden => verbindung != null;

  /// Hält die Kopie mit dem Server gleich; nur im verbundenen Betrieb.
  Abgleich? abgleich;
  StreamSubscription<Abgleichszustand>? _abgleichsAbo;

  /// Wie es um den Abgleich steht – für die Anzeige.
  Abgleichszustand? get abgleichszustand => _abgleichszustand;
  Abgleichszustand? _abgleichszustand;

  /// Richtet den Abgleich ein: Befehle laufen ab jetzt über die
  /// Warteschlange zum Server, fehlende Dateien kommen bei Bedarf, und im
  /// Hintergrund füllt sich der Vorrat an Miniaturen.
  var _spurenGeprueft = false;

  /// Der Weg zum Server im Heimnetz (#699): Antwortet er dort, geht alles
  /// direkt zu ihm statt über die Adresse von aussen.
  Heimnetz? heimnetz;
  StreamSubscription<bool>? _heimnetzAbo;
  Timer? _heimnetzUhr;
  var _heimnetzGelernt = false;

  /// Ob die Anfragen gerade über das Heimnetz gehen; `null`, solange der
  /// Server keine Heimadresse meldet.
  bool? get imHeimnetz {
    final h = heimnetz;
    return h == null || h.heim == null ? null : h.imHeimnetz;
  }

  /// Fragt den Server nach seiner Heimadresse und merkt sie sich in
  /// `verbindung.json`.
  Future<void> _lerneHeimnetz(Serververbindung s) async {
    final h = heimnetz;
    try {
      if (h == null || !await h.lerne(s)) return;
      final v = verbindung;
      if (v == null || !identical(heimnetz, h)) return;
      verbindung = await v
          .mitHeimadresse(h.heim)
          .schreibe(await LibraryLocation.currentRoot());
      notifyListeners();
    } on Object catch (e) {
      _heimnetzGelernt = false;
      debugPrint('Heimadresse nicht gelernt: $e');
    }
  }

  Future<void> _verbinde() async {
    final v = verbindung!;
    final heim = heimnetz = Heimnetz(v.heimadresse);
    _heimnetzAbo = heim.wechsel.listen((_) => notifyListeners());
    if (v.heimadresse != null) unawaited(heim.pruefe());
    // Ein Rechner erfährt keinen Netzwechsel; er sieht alle fünf Minuten
    // nach und sonst, wenn eine der beiden Adressen nicht antwortet.
    _heimnetzUhr = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(heim.pruefe()),
    );
    final s = Serververbindung(v.server, v.token, heimnetz: heim);
    try {
      s.clientFassung = (await PackageInfo.fromPlatform()).version;
    } on Object {
      /* Alte oder nicht native Prüfumgebungen melden keine Fassung. */
    }

    final ablage = Verbindungsdatei.tokenablage;
    final a = Abgleich(
      db,
      s,
      fallschluessel: ablage == null
          ? null
          : await Fallschluessel.lade(db, ablage),
      ablage: paths,
    );
    await a.richteEin();
    final beschaffung = Dateibeschaffung(paths, s)..binde();
    _richteVorratEin(Vorrat(db, beschaffung), a.zustand);
    _abgleichsAbo = a.zustand.listen((z) {
      final vorher = _abgleichszustand;
      _abgleichszustand = z;
      if (vorher != null && z.faelle > vorher.faelle) {
        letzteNeueFaelle = z.faelle - vorher.faelle;
        neueFaelle.value++;
      }
      if (z.erreichbar && !z.schemaAnders && !_kammerGeprueft) {
        _kammerGeprueft = true;
        unawaited(_pruefeKammer());
      }
      if (z.erreichbar && !_karteGeprueft) {
        _karteGeprueft = true;
        unawaited(_pruefeKarte(s));
      }
      if (z.erreichbar && !_heimnetzGelernt) {
        _heimnetzGelernt = true;
        unawaited(_lerneHeimnetz(s));
      }
      if (z.erreichbar && !z.schemaAnders) {
        // Spuren, die bis 3.37 nur hier angelegt wurden, dem Server
        // nachreichen – erst nach dem Abholen und nur einmal je Kopie
        // (siehe spurenNachreichen).
        if (!_spurenGeprueft) {
          _spurenGeprueft = true;
          unawaited(
            spurenNachreichen(a).catchError((Object e) {
              _spurenGeprueft = false;
              debugPrint('Spuren nachreichen: $e');
              return 0;
            }),
          );
        }
      }
      if (vorher == null ||
          vorher.erreichbar != z.erreichbar ||
          vorher.ungeklaert != z.ungeklaert ||
          vorher.ausstehend != z.ausstehend ||
          vorher.faelle != z.faelle ||
          vorher.serverOhneKonfliktpruefung != z.serverOhneKonfliktpruefung ||
          vorher.abgemeldet != z.abgemeldet ||
          vorher.serverSchema != z.serverSchema ||
          vorher.abgelehnt.length != z.abgelehnt.length) {
        notifyListeners();
      }
    });
    abgleich = a;
    a.starte();
    unawaited(pruefeServerspeicher());
    unawaited(pruefeServersicherung());
    unawaited(pflegeZwischenspeicher());
    _speicherUhr = Timer.periodic(const Duration(minutes: 15), (_) {
      pruefeServerspeicher();
      pruefeServersicherung();
      pflegeZwischenspeicher();
    });
  }

  /// Hält, was die verbundene Kopie vom Server geholt hat (Vorschauen,
  /// Originale, Entwicklungen …), unter seiner Grenze – wie am Handy
  /// (#131, #432). Bis hierher blieb am Rechner jede geholte Datei für
  /// immer liegen; wer viele Vollbilder und Videos ansah, füllte damit das
  /// Systemlaufwerk. Was zuletzt gebraucht wurde, bleibt am längsten, und
  /// was gerade im Entwickeln offen ist, bleibt ganz.
  @visibleForTesting
  Future<void> pflegeZwischenspeicher() async {
    final mb = verbindung?.zwischenspeicherMb ?? Zwischenspeicher.vorgabeMb;
    if (mb <= 0 || abgleich == null) return;
    try {
      final behalten = <String>{};
      final offen = paths.offeneArbeitsvorschauen.toList();
      if (offen.isNotEmpty) {
        for (final a in await db.assetsByIds(offen)) {
          for (final pfad in [
            a.relativePath,
            a.previewRelativePath,
            a.developedRelativePath,
            a.restoredRelativePath,
            a.trimmedRelativePath,
          ]) {
            if (pfad != null) behalten.add(p.normalize(pfad));
          }
        }
      }
      await Zwischenspeicher(
        paths,
      ).begrenze(mb * 1024 * 1024, behalten: behalten);
    } on Object catch (e) {
      debugPrint('Zwischenspeicher nicht begrenzt: $e');
    }
  }

  /// Füllt den Vorrat an Miniaturen und Gesichtsausschnitten, wenn der
  /// Server erreichbar wird und wenn sich Aufnahmen, Gesichter oder
  /// Personen ändern – nicht bei jeder Zustandsmeldung (#434).
  ///
  /// Der Abgleich meldet seinen Zustand nach jeder Runde, im Leerlauf
  /// etwa alle 25 Sekunden. Bis hierher füllte jede Meldung: Bei 30 000
  /// Fotos und 60 000 Gesichtern las das jedes Mal die Tabellen und sah
  /// rund 90 000 Dateien auf der Platte nach – Dauerlast auf dem Faden der
  /// Oberfläche.
  void _richteVorratEin(Vorrat vorrat, Stream<Abgleichszustand> zustand) {
    var bereit = false;
    void fuelle() =>
        unawaited(vorrat.fuelle().then<void>((_) {}, onError: (Object _) {}));
    for (final abo in _vorratAbos) {
      unawaited(abo.cancel());
    }
    _vorratAbos = [
      zustand.listen((z) {
        final jetzt = z.erreichbar && !z.schemaAnders;
        if (jetzt && !bereit) fuelle();
        bereit = jetzt;
      }),
      db
          .tableUpdates(
            TableUpdateQuery.onAllTables([db.assets, db.faces, db.people]),
          )
          .listen((_) {
            if (bereit) fuelle();
          }),
    ];
  }

  List<StreamSubscription<Object?>> _vorratAbos = const [];

  @visibleForTesting
  void richteVorratEinFuerTests(
    Vorrat vorrat,
    Stream<Abgleichszustand> zustand,
  ) => _richteVorratEin(vorrat, zustand);

  /// Wie die Sicherung des Servers steht (Issue #125) – nur für
  /// Verwalter; sonst `null`.
  Serversicherungsstand? get serversicherung => _serversicherung;
  Serversicherungsstand? _serversicherung;
  @visibleForTesting
  set serversicherungFuerTests(Serversicherungsstand? s) =>
      _serversicherung = s;

  Future<void> pruefeServersicherung() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await Serversicherungsstand.hole(a.verbindung);
      final vorher = _serversicherung;
      _serversicherung = neu;
      if (vorher?.stufe != neu?.stufe ||
          vorher?.laeuft != neu?.laeuft ||
          vorher?.ende != neu?.ende) {
        notifyListeners();
      }
    } on KeineVerbindung {
      // Beim nächsten Mal.
    } on Serverfehler {
      // Ebenso.
    }
  }

  /// Wie es um den Speicher des Servers steht (Issue #123) – für die
  /// Statuszeile und die Einstellungen. `null`, solange es nicht bekannt
  /// ist oder der Server es nicht meldet.
  Serverspeicher? get serverspeicher => _serverspeicher;
  Serverspeicher? _serverspeicher;
  @visibleForTesting
  set serverspeicherFuerTests(Serverspeicher? s) => _serverspeicher = s;
  Timer? _speicherUhr;

  Future<void> pruefeServerspeicher() async {
    final a = abgleich;
    if (a == null) return;
    try {
      final neu = await Serverspeicher.hole(a.verbindung);
      final vorher = _serverspeicher;
      _serverspeicher = neu;
      if (Serverspeicher.anders(vorher, neu)) notifyListeners();
    } on KeineVerbindung {
      // Dann eben beim nächsten Mal.
    } on Serverfehler {
      // Ebenso.
    }
  }

  // --- Rechenhilfe (Issue #104) ------------------------------------------

  /// Rechnet für den Server mit, wenn das in `verbindung.json` steht.
  Rechenhilfe? _rechenhilfe;
  StreamSubscription<Rechenhilfestand>? _rechenhilfeAbo;

  /// Wie es um die Rechenhilfe steht – eigens gemeldet, nicht über den
  /// ganzen Zustand: Jeder gelieferte Auftrag zählt hoch.
  ValueListenable<Rechenhilfestand?> get rechenhilfestand => _rechenhilfestand;
  final _rechenhilfestand = ValueNotifier<Rechenhilfestand?>(null);

  bool get rechenhilfeAn => verbindung?.rechenhilfe ?? false;

  /// Wann die Rechenhilfe rechnen darf (#120).
  Rechenzeit get rechenzeit => verbindung?.rechenzeit ?? Rechenzeit.amNetz;

  /// Merkt sich [z] in `verbindung.json`; die Rechenhilfe fragt gleich neu,
  /// statt ihre Ruhe abzuwarten.
  Future<void> setzeRechenzeit(Rechenzeit z) async {
    final v = verbindung;
    if (v == null || v.rechenzeit == z) return;
    final neu = v.mitRechenzeit(z);
    await neu.schreibe(await LibraryLocation.currentRoot());
    verbindung = neu;
    _rechenhilfe?.wecke();
    notifyListeners();
  }

  void _starteRechenhilfe() {
    final a = abgleich;
    if (a == null || _rechenhilfe != null) return;
    final r = Rechenhilfe(
      a.verbindung,
      paths,
      arten: () => auswertungen.rechenarten,
      teile: () => auswertungen.bildanalyseteile,
      rechne: (auftrag, datei) => auswertungen.rechne(auftrag, datei),
      // Bei anderem Schema rechnete sie für einen Server, mit dem die
      // Kopie gar nicht abgleicht.
      darf: () => !(_abgleichszustand?.schemaAnders ?? false),
      pausiert: () => rechenpause(
        rechenzeit,
        amNetz: Rechnerzustand.amNetzteil(),
        ohneEingabe: Rechnerzustand.ohneEingabe(),
      ),
    );
    _rechenhilfeAbo = r.stand.listen((z) => _rechenhilfestand.value = z);
    _rechenhilfestand.value = r.standJetzt;
    _rechenhilfe = r..starte();
  }

  /// Hält die Rechenhilfe an; ein Auftrag, der gerade rechnet, wird noch
  /// fertig.
  Future<void> beendeRechenhilfe() async {
    final r = _rechenhilfe;
    _rechenhilfe = null;
    await _rechenhilfeAbo?.cancel();
    _rechenhilfeAbo = null;
    _rechenhilfestand.value = null;
    await r?.schliesse();
  }

  /// Schaltet die Rechenhilfe ein oder aus und merkt es sich in
  /// `verbindung.json`.
  Future<void> setzeRechenhilfe(bool an) async {
    final v = verbindung;
    if (v == null || v.rechenhilfe == an) return;
    final neu = v.mitRechenhilfe(an);
    await neu.schreibe(await LibraryLocation.currentRoot());
    verbindung = neu;
    if (an) {
      _starteRechenhilfe();
    } else {
      await beendeRechenhilfe();
    }
    notifyListeners();
  }

  /// Die Fotokammer des Servers (#336) – `null` ohne Server.
  Fotokammerdienst? get fotokammer {
    final a = abgleich;
    if (a == null) return null;
    final k = _fotokammer;
    if (k != null && identical(k.verbindung, a.verbindung)) return k;
    return _fotokammer = Fotokammerdienst(
      a.verbindung,
      abgleichen: () async {
        try {
          await a.empfange();
        } catch (e) {
          debugPrint('Abgleich nach der Fotokammer: $e');
        }
      },
    );
  }

  Fotokammerdienst? _fotokammer;

  /// Lädt [filePaths] zum Server hoch – der importiert sie wie die App
  /// (siehe dort `Hochladen`), und die neuen Aufnahmen kommen über den
  /// Abgleich zurück.
  Stream<ImportProgress> _ladeHoch(
    List<String> filePaths, {
    ImportPlan? plan,
  }) async* {
    final a = abgleich!;
    if (plan != null) {
      final zustand = await a.verbindung.hole('api/v1/zustand');
      final funktionen = zustand['funktionen'] as Map?;
      if ((plan.umzug && (funktionen?['umzug'] as int? ?? 0) < 1) ||
          (funktionen?['importplan'] as int? ?? 0) < 2 ||
          (plan.kammer && (funktionen?['fotokammer'] as int? ?? 0) < 1)) {
        throw const FormatException('pv_import_server_zu_alt');
      }
    }
    final tus = TusHochladen(a.verbindung);
    final pruefsummen = plan?.pruefsummen;
    final nachPfad = plan?.nachPfad;
    var done = 0;
    // Gesetzt, wenn eine Datei auch nach allen neuen Versuchen am Server
    // vorbeiging: Dann bekommt jede weitere nur noch einen, bis wieder eine
    // ankommt. Sonst kostete ein Server, der ganz weg ist, je Datei eine
    // Minute Warten.
    var gestoert = false;
    yield ImportProgress(0, filePaths.length);
    for (final filePath in filePaths) {
      final datei = File(filePath);
      String? ausgang, aufnahme, summe;
      Object? grund;
      try {
        final eintrag = nachPfad?[filePath];
        if (plan != null &&
            (eintrag == null || !pruefsummen!.containsKey(filePath))) {
          throw const FormatException('pv_import_auswahl');
        }
        if (eintrag != null &&
            ((await datei.stat()).size != eintrag.angaben!.bytes ||
                await datei.lastModified() != eintrag.angaben!.geaendert)) {
          throw const FormatException('pv_import_quelle_geaendert');
        }
        // Ohne Plan erst hier die Prüfsumme (#424): Was die Kopie schon
        // kennt – sie trägt die Prüfsummen des Servers –, braucht nicht
        // hochzugehen. Bis hierher ging jede Datei ganz zum Server, und
        // erst der verwarf sie als Dublette; der überwachte Ordner schickte
        // so nach jedem Start alles noch einmal.
        // In einem eigenen Isolat (#536): Ein Video mit 2 GB hielt die
        // Oberfläche sonst zehn Sekunden an. Auch mit Plan, wo der sie
        // nicht gerechnet hat (#677): Der Server will sie vor den Bytes.
        summe = pruefsummen?[filePath] ?? await pruefsummeDerDatei(filePath);
        if (plan == null && await db.checksumExists(summe)) {
          ausgang = 'duplicateSkipped';
        } else {
          final beilage = eintrag?.beilage ?? beilageNeben(filePath);
          final kopf = await tus.ladeBeharrlich(
            datei,
            'api/v1/hochladen',
            {
              'filename': p.basename(filePath),
              if (beilage != null) 'xmp': beilage.alsText(),
              'sha256': summe,
              // In der Fotokammer greifen die Regeln erst beim Freigeben.
              if (plan != null && !plan.kammer) 'regelstand': plan.regelstand,
              if (plan?.kammer ?? false) 'kammer': '1',
              'geaendert':
                  '${(eintrag?.angaben?.geaendert ?? await datei.lastModified()).millisecondsSinceEpoch}',
            },
            abstaende: gestoert
                ? const []
                : TusHochladen.wiederholungsabstaende,
          );
          gestoert = false;
          ausgang = kopf['pv-ausgang'];
          aufnahme = kopf['pv-aufnahme'];
          if (ausgang == 'failed') {
            // Als Ausnahme, damit die Oberfläche bekannte Gründe übersetzt.
            grund = switch (kopf['pv-fehler']) {
              final String f => FormatException(Uri.decodeComponent(f)),
              null => null,
            };
          }
        }
      } catch (e) {
        if (TusHochladen.voruebergehend(e)) gestoert = true;
        grund = e;
        debugPrint('Hochladen von $filePath fehlgeschlagen: $e');
      }
      done++;
      if (ausgang == 'imported' && aufnahme != null) {
        unawaited(_darktableBeilageHochladen(filePath, aufnahme));
      }
      yield ImportProgress(
        done,
        filePaths.length,
        currentFile: p.basename(filePath),
        pfad: filePath,
        assetId: ausgang == 'imported' ? aufnahme : null,
        duplikat: ausgang == 'duplicateSkipped',
        gescheitert: ausgang == null || ausgang == 'failed',
        kammer: ausgang == 'kammer',
        grund: grund,
        pruefsumme: summe,
      );
    }
    if (plan?.kammer ?? false) unawaited(fotokammer?.liste().then((_) {}));
    // Was dazukam, zählt auch beim Speicher des Servers.
    unawaited(pruefeServerspeicher());
    // Die neuen Aufnahmen gleich holen: Wer nach dem Import zu ihnen
    // springt, soll sie hier schon finden.
    try {
      await a.empfange();
    } catch (e) {
      debugPrint('Abgleich nach dem Hochladen: $e');
    }
  }

  /// Prüft, welche Modelldateien bereits im models-Ordner liegen, und legt
  /// dafür je einen [ModellHalter] an (der die eigentliche Engine erst beim
  /// ersten Gebrauch lädt). Wird auch nach einem Download in den
  /// Einstellungen erneut aufgerufen ([reloadModels]) – dann ersetzt ein
  /// frischer Halter den alten, weil `installiert` sich nur beim Anlegen
  /// ermittelt (siehe ModellHalter-Klassenkommentar). Ein alter Halter, der
  /// gerade noch in Benutzung ist, wird nicht zwangsweise entsorgt (das
  /// würde eine laufende Inferenz zum Absturz bringen), sondern in
  /// [_retiredHalters] geparkt und dort vom selben Timer wie die übrigen
  /// Halter abgeräumt, sobald er wieder frei ist – die frühere
  /// Sonderbehandlung von `restoreService` ("während eines Auftrags nicht
  /// ersetzen") ist dadurch nicht mehr nötig, siehe RestoreQueueService.
  Future<void> _loadModelsIfPresent() async {
    // Die Platzhalter aus den Feld-Initialisierern (nichts installiert,
    // nie geladen) landen hier harmlos: _sweepIdleModels() entfernt sie
    // beim nächsten Durchlauf sofort wieder aus _retiredHalters, da
    // `istGeladen` nie true war. _alleHalter liest dieselben (gleich
    // überschriebenen) Felder, daher identisch zu einer eigenen Liste hier.
    _retiredHalters.addAll(modelle.richteEin(_modelsDir!));
    _retiredHalters.add(segmentationHalter);
    if (restoreQueue.restoreHalter != null) {
      _retiredHalters.add(restoreQueue.restoreHalter!);
    }
    if (restoreQueue.entrauschHalter != null) {
      _retiredHalters.add(restoreQueue.entrauschHalter!);
    }
    if (restoreQueue.schaerfHalter != null) {
      _retiredHalters.add(restoreQueue.schaerfHalter!);
    }

    segmentationHalter = ModellHalter<SegmentationService>(
      name: 'Segmentierung',
      installiert: SegmentationService.isAvailable(_modelsDir!),
      laden: () => SegmentationService.load(_modelsDir!),
      entsorgen: (s) => s.dispose(),
    );
    restoreQueue.restoreHalter = ModellHalter<RestoreService>(
      name: 'KI-Restaurierung',
      installiert: RestoreService.isAvailable(_modelsDir!),
      laden: () => RestoreService.load(_modelsDir!),
      entsorgen: (s) => s.dispose(),
    );
    restoreQueue.entrauschHalter = ModellHalter<Entrauschdienst>(
      name: 'KI-Entrauschen',
      installiert: Entrauschdienst.isAvailable(_modelsDir!),
      laden: () => Entrauschdienst.load(_modelsDir!),
      entsorgen: (s) => s.dispose(),
    );
    restoreQueue.schaerfHalter = ModellHalter<Schaerfdienst>(
      name: 'KI-Schaerfen',
      installiert: Schaerfdienst.isAvailable(_modelsDir!),
      laden: () => Schaerfdienst.load(_modelsDir!),
      entsorgen: (s) => s.dispose(),
    );
  }

  /// Gibt alle aktuellen UND retirierten Halter frei, die gerade nicht in
  /// Benutzung sind (siehe ModellHalter.freigebenWennUnbenutzt) – regelmäßig
  /// per Timer aufgerufen, siehe [initialize].
  Future<void> _sweepIdleModels() async {
    var etwasFreigegeben = false;
    for (final halter in _alleHalter) {
      if (await halter.freigebenWennUnbenutzt()) etwasFreigegeben = true;
    }
    for (final halter in _retiredHalters) {
      if (await halter.freigebenWennUnbenutzt()) etwasFreigegeben = true;
    }
    _retiredHalters.removeWhere((h) => !h.istGeladen && !h.laedtGerade);

    // Eine geschlossene ONNX-Sitzung gibt ihren Speicher an die
    // C-Bibliothek zurück – die behält ihn aber. Gemessen auf einer
    // Linux-Instanz nach längerer Modellarbeit: 2,4 GB belegt, davon
    // 1,5 GB liegengebliebener Heap; ein `malloc_trim(0)` gab davon
    // 692 MB ans System zurück (siehe [SpeicherRueckgabe]).
    //
    // Bewusst nur nach einer tatsächlichen Freigabe und nicht bei jedem
    // Durchlauf: Der Aufruf geht alle Arenen durch, und während eines
    // laufenden Imports gäbe er Seiten zurück, die sofort wieder
    // angefordert werden.
    if (etwasFreigegeben) SpeicherRueckgabe.jetzt();
  }

  /// Wird nach einem Modell-Download/-Löschen in den Einstellungen
  /// aufgerufen (siehe settings_screen.dart) – legt frische Halter an, damit
  /// neu heruntergeladene Dateien als `installiert` erkannt werden.
  Future<void> reloadModels() async {
    // Neu geladene oder entfernte Objektivprofile (#792) gelten ab dem
    // nächsten Render.
    Objektivprofile.vergiss();
    await _loadModelsIfPresent();
    notifyListeners();
    unawaited(restoreQueue.resumeWhenIdle());
    // Ein neues Modell kann neue Arten von Aufträgen übernehmen.
    _rechenhilfe?.wecke();
  }

  /// Lädt den GeoNames-Datensatz (falls bereits heruntergeladen) in den
  /// Speicher – das Parsen der ca. 150.000 Städte kostet ein-, zweistellig
  /// viele hundert Millisekunden, läuft deshalb einmalig hier statt bei jeder
  /// einzelnen Umkehr-Geokodierung erneut.
  Future<void> _loadGeoDataIfPresent() async {
    if (!geoDataDownloadService.isInstalled) {
      geocoder = null;
      return;
    }
    try {
      geocoder = await ReverseGeocoder.loadFromFiles(
        citiesFile: geoDataDownloadService.citiesFile,
        admin1File: geoDataDownloadService.admin1File,
        countryFile: geoDataDownloadService.countryFile,
      );
    } catch (e) {
      debugPrint('GeoNames-Datensatz konnte nicht geladen werden: $e');
      geocoder = null;
    }
  }

  /// Lädt beim Start das Ortsverzeichnis und trägt danach die
  /// Ereignisorte nach.
  ///
  /// Ohne `await`: siehe [geoBereit]. Das Lesen des GeoNames-Datensatzes
  /// kostet 376 ms, und das erste Bild braucht ihn nicht.
  ///
  /// **Der Nachtrag erst, wenn das Verzeichnis da ist (#433).** Bis
  /// hierher lief er gleich nach dem Anstossen des Ladens, fand noch kein
  /// [geocoder] und kehrte sofort zurück – der zugesagte Nachtrag beim
  /// Start geschah nie. Auch er ohne `await`: Bei einem grossen Stammbaum
  /// sind das viele einzelne Schreibvorgänge, und der Start soll nicht
  /// darauf warten. Im verbundenen Betrieb schreibt nur der Server –
  /// Nachträge, Restaurierung, Sicherung, Papierkorb-Ablauf und der
  /// überwachte Ordner gehören dorthin oder kommen später als eigene Wege.
  @visibleForTesting
  void ladeOrtsverzeichnisBeimStart() {
    _geoLaeuft = _loadGeoDataIfPresent().then((_) {
      if (geocoder != null) notifyListeners();
    });
    if (verbunden) return;
    unawaited(
      _geoLaeuft
          .then((_) => trageEreignisorteNach())
          .catchError(
            (Object e) => debugPrint('Ereignisorte nicht nachgetragen: $e'),
          ),
    );
  }

  /// Wird nach einem Download/Löschen des GeoNames-Datensatzes in den
  /// Einstellungen aufgerufen.
  Future<void> reloadGeoData() async {
    _geoLaeuft = _loadGeoDataIfPresent();
    await _geoLaeuft;
    // Ein frisch eingespielter Datensatz ist der Augenblick, in dem
    // Ereignisorte zum ersten Mal auflösbar werden.
    await trageEreignisorteNach();
    notifyListeners();
  }

  /// Verortet ein eben angelegtes Lebensereignis mit dem Ort [ort], wenn
  /// das Ortsverzeichnis ihn kennt – sofort und nicht erst beim nächsten
  /// Start (PER-175). Als Befehl, damit es verbunden auch beim Server
  /// ankommt. Ein unbekannter Ort bleibt, wie bei [trageEreignisorteNach],
  /// als Text stehen.
  Future<void> verorteEreignis(String ereignisId, String? ort) async {
    if (ort == null || ort.trim().isEmpty) return;
    await geoBereit;
    final geo = geocoder;
    if (geo == null) return;
    final mitte = await db.schwerpunktVerorteterFotos();
    final treffer = geo.sucheOrt(
      ort,
      naheBreite: mitte?.breite,
      naheLaenge: mitte?.laenge,
    );
    if (treffer == null) return;
    await db.fuehreAus(
      EreignisortSetzen(
        ereignisId,
        breite: treffer.breite,
        laenge: treffer.laenge,
      ),
    );
  }

  /// Trägt Koordinaten für Lebensereignisse nach, die bisher nur einen
  /// Ortsnamen haben.
  ///
  /// Läuft beim Start und nach einem GeoNames-Download, nicht in der
  /// Migration: Ohne den – optionalen – Datensatz gäbe es nichts
  /// einzutragen, und eine Migration, die auf einen Download wartet,
  /// wäre eine Migration, die manchmal nicht fertig wird.
  ///
  /// Angefasst werden nur Ereignisse **ohne** Koordinate. Wer einen
  /// falsch geratenen Punkt von Hand berichtigt hat, findet ihn beim
  /// nächsten Start unverändert vor.
  Future<void> trageEreignisorteNach() async {
    final geo = geocoder;
    if (geo == null) return;
    final offen = await db.ereignisseOhneKoordinate();
    if (offen.isEmpty) return;

    // Der Schwerpunkt der verorteten Fotos als Anhaltspunkt bei
    // mehrdeutigen Namen: Wer seine Bilder überwiegend in einer Gegend
    // aufgenommen hat, meint mit „Springfield" eher das dortige.
    //
    // Als eine Zeile aus der Datenbank und nicht als 1091 – dieser Weg
    // läuft bei jedem Start, sobald auch nur ein Ereignis einen Ort
    // trägt, den die Ortsliste nicht kennt (der bleibt ohne Koordinate
    // und steht beim nächsten Mal wieder hier). Siehe
    // [AppDatabase.schwerpunktVerorteterFotos] für die Messung.
    final mitte = await db.schwerpunktVerorteterFotos();

    final gefunden = <String, ({double breite, double laenge})>{};
    for (final ereignis in offen) {
      final treffer = geo.sucheOrt(
        ereignis.ort!,
        naheBreite: mitte?.breite,
        naheLaenge: mitte?.laenge,
      );
      if (treffer == null) continue;
      gefunden[ereignis.id] = (breite: treffer.breite, laenge: treffer.laenge);
    }
    // Ein Schreibvorgang für alle, nicht einer je Ereignis.
    if (gefunden.isNotEmpty) await db.setzeEreignisorte(gefunden);
    debugPrint(
      'Ereignisorte nachgetragen: ${gefunden.length} von ${offen.length}',
    );
  }

  // Beide CLIP-Halter prüfen dieselben Dateien – einer genügt als Auskunft.
  bool get clipAvailable => clipBildHalter.installiert;
  bool get faceDetectionAvailable => faceEngineHalter.installiert;
  // Statische Dateiprüfung statt `faceEngine?.canEmbed`: Letzteres brauchte
  // eine dauerhaft geladene Instanz, die es jetzt nicht mehr gibt.
  bool get faceRecognitionAvailable =>
      FaceEngineService.isRecognitionAvailable(_modelsDir!);
  bool get segmentationAvailable => segmentationHalter.installiert;
  bool get captioningAvailable => captioningHalter.installiert;
  bool get spracherkennungAvailable => spracherkennungHalter.installiert;
  bool get uebersetzungEnDeAvailable => uebersetzungEnDeHalter.installiert;

  /// Ob Text erkannt werden kann – über das Betriebssystem (macOS) oder
  /// über das nachgeladene Modell (überall sonst).
  bool get ocrAvailable => Platform.isMacOS || ocrHalter.installiert;
  bool get geoDataAvailable => geocoder != null;

  bool isModelInstalled(ModelCatalogEntry entry) =>
      modelDownloadService.isEntryInstalled(entry);

  /// Importiert eine Liste von Dateipfaden und liefert währenddessen
  /// Fortschritts-Updates. Führt pro Bild zusätzlich Gesichtserkennung
  /// (falls Modell vorhanden), CLIP-Embedding (falls Modell vorhanden) und
  /// den Live-Photo-Abgleich (Foto <-> Video mit gleichem Dateinamen) aus.
  Stream<ImportProgress> importFiles(
    List<String> filePaths, {
    ImportPlan? plan,
  }) async* {
    if (verbunden) {
      yield* _ladeHoch(filePaths, plan: plan);
      return;
    }
    final laeufe = ImportKoordinator(
      db: db,
      importe: importService,
      nachbearbeiten: nachbearbeitung.neueAufnahme,
      starteAnalyse: starteHintergrundanalyse,
    ).importiere(filePaths, plan: plan);
    final nachPfad = plan?.nachPfad;
    await for (final f in laeufe) {
      if ((f.assetId, f.pfad) case (final id?, final pfad?)) {
        // Scheitert das, ist das Foto trotzdem da.
        try {
          if (nachPfad?[pfad]?.beilage == null) {
            await beilageNeben(pfad)?.wendeAn(db, id);
          }
        } on Object catch (e) {
          debugPrint('Beilage von $pfad nicht übernommen: $e');
        }
      }
      yield f;
    }
  }

  Future<void> _tryLinkLivePhoto(AssetData asset) =>
      nachbearbeitung.verknuepfeLivePhoto(asset);

  /// Siehe [Nachbearbeitung.applyCameraPreset]. Öffentlich nur für die
  /// Prüfstände: Ein Test über den vollen Importpfad bräuchte eine echte
  /// EXIF-tragende JPEG-Datei.
  @visibleForTesting
  Future<void> applyCameraPreset(
    String assetId, {
    required String? cameraMake,
    required String? cameraModel,
  }) => nachbearbeitung.applyCameraPreset(
    assetId,
    cameraMake: cameraMake,
    cameraModel: cameraModel,
  );

  /// Siehe [Auswertungen.applyAutomationRules].
  @visibleForTesting
  Future<void> applyAutomationRules(
    String assetId, {
    double? latitude,
    double? longitude,
    DateTime? fileCreatedAt,
    List<String>? aiTags,
    List<AutomationRuleData>? rules,
    Aufnahmeherkunft? herkunft,
  }) => auswertungen.applyAutomationRules(
    assetId,
    latitude: latitude,
    longitude: longitude,
    fileCreatedAt: fileCreatedAt,
    aiTags: aiTags,
    rules: rules,
    herkunft: herkunft,
  );

  // --- Hintergrundanalyse nach dem Import -------------------------------

  /// Beschreibt, was die Hintergrundanalyse gerade tut – für den Hinweis in
  /// [HomeShell].
  AnalyseFortschritt? _analyse;
  AnalyseFortschritt? get analyse => _analyse;

  /// Tickt bei jedem gemeldeten Zwischenstand laufender Arbeit – der
  /// Hintergrundanalyse ([analyse]) und der Aufgaben ([lauf]).
  ///
  /// **Getrennt von diesem ChangeNotifier**, weil an dem über den Consumer
  /// in `main.dart` die ganze App hängt: Jede Zahl, die weiterzählt, baute
  /// sonst alles neu auf, was auf dem Bildschirm steht. Hier hören nur die
  /// Anzeigen zu, die die Zahl wirklich zeigen. Beginn und Ende einer
  /// Arbeit melden weiter über [notifyListeners] – davon hängt ab, welche
  /// Knöpfe und Hinweise überhaupt zu sehen sind.
  Listenable get fortschritt => _fortschritt;
  final _fortschritt = ValueNotifier<int>(0);

  /// Ob die Hintergrundanalyse läuft – ab dem Aufruf, nicht erst ab ihrem
  /// ersten Stand (#433). Davor liegen die Kandidatenabfrage und das Laden
  /// der Modelle, also Sekunden. Bis hierher hing alles am ersten Stand:
  /// Ein zweiter Aufruf in dieser Zeit (ein kleiner Import gleich nach dem
  /// Start) liess einen zweiten Durchgang neben dem ersten laufen, jede
  /// Aufnahme wurde doppelt gerechnet, und schwere Aufgaben starteten
  /// daneben.
  bool get analyseLaeuft => _analyseInGang;
  bool _analyseInGang = false;

  /// Gesetzt, wenn während eines Durchgangs noch einer angefragt wurde: Er
  /// folgt, sobald der laufende durch ist. Was der laufende in einer schon
  /// abgefragten Stufe nicht mehr sah – die Fotos eines Imports, der eben
  /// zu Ende ging –, kommt so trotzdem dran.
  bool _analyseNochmal = false;
  bool _analyseAbbruch = false;

  /// Wie oft der Fortschritt einer Hintergrundstufe gemeldet wird.
  ///
  /// Nicht öfter, weil jede Meldung die Fortschrittsanzeigen neu aufbaut;
  /// nicht seltener, weil eine Anzeige, die nur alle paar Sekunden springt,
  /// wie ein Stillstand aussieht.
  @visibleForTesting
  static const meldeabstand = Duration(milliseconds: 100);

  /// Arbeitet die Stufen der Hintergrundanalyse nacheinander ab (siehe
  /// [Analysestufe]) und meldet ihren Fortschritt.
  Future<void> starteHintergrundanalyse() async {
    // Verbunden wertet der Server aus; die Ergebnisse kommen mit dem
    // Abgleich.
    if (verbunden) return;
    if (_analyseInGang) {
      _analyseNochmal = true;
      return;
    }

    // Nicht neben eine rechenintensive Aufgabe legen: Die Analyse arbeitet
    // genau deren Stufen ab – zwei Durchgänge gingen dann dieselbe Liste
    // durch, mit zwei Modellsitzungen im Speicher. Die Anfrage geht nicht
    // verloren, sie wird nachgeholt, sobald die Aufgabe durch ist. Ohne
    // dieses Nachholen bliebe ein direkt nach dem Import gestarteter
    // Durchgang bis zum nächsten Programmstart aus, und frisch importierte
    // Fotos wären ohne Gesichter und ohne Suche.
    if (laufendeSchwerarbeit.isNotEmpty) {
      _analyseZurueckgestellt = true;
      return;
    }
    _analyseZurueckgestellt = false;
    _analyseAbbruch = false;
    // Vor dem ersten `await`: Ab hier gilt die Analyse als laufend.
    _analyseInGang = true;
    _analyseNochmal = false;
    notifyListeners();

    const stufen = Analysestufe.values;

    try {
      for (var i = 0; i < stufen.length; i++) {
        if (_analyseAbbruch) break;
        final stufe = stufen[i];
        // Jede Stufe für sich absichern: Wirft eine (z.B. weil ein einzelnes
        // Foto beschädigt ist oder ein Modell fehlschlägt), sollen die
        // FOLGENDEN Stufen trotzdem noch laufen. Vorher umschloss ein
        // einziges try/catch die ganze Schleife – ein Fehler in Stufe 1 ließ
        // die Stufen 2-6 stillschweigend ausfallen (Audit-Fund).
        try {
          // **Der Stand wird immer gesetzt, gemeldet wird er zehnmal die
          // Sekunde**, und zwar über [fortschritt], nicht über den ganzen
          // Zustand: Über 8000 Aufnahmen und vier Stufen wären das sonst
          // 32.000 Neuaufbauten der ganzen App. Wer den Stand liest, ohne
          // auf eine Meldung zu warten (das Aufgabenblatt beim Öffnen),
          // sieht trotzdem den aktuellen.
          var zuletztGemeldet = DateTime.now();
          await for (final p in auswertungen.stufe(stufe)) {
            if (_analyseAbbruch) break;
            // Der erste Stand heisst „die Analyse läuft" – und davon
            // hängt mehr ab als eine Zahl (Knöpfe, Hinweise, die
            // Rückfrage beim Beenden). Der geht an alle.
            final beginnt = _analyse == null;
            _analyse = AnalyseFortschritt(
              stufe: stufe,
              stufeNummer: i + 1,
              stufenGesamt: stufen.length,
              erledigt: p.done,
              gesamt: p.total,
            );
            if (beginnt) notifyListeners();
            final jetzt = DateTime.now();
            if (jetzt.difference(zuletztGemeldet) >= meldeabstand) {
              zuletztGemeldet = jetzt;
              _fortschritt.value++;
            }
          }
          // Der letzte Stand einer Stufe muss ankommen – sonst bliebe die
          // Anzeige bei „7994 von 8096" stehen.
          _fortschritt.value++;
        } catch (e) {
          debugPrint(
            'Analysestufe "${stufe.name}" fehlgeschlagen, '
            'weiter mit der nächsten: $e',
          );
        }
      }
    } finally {
      final nochmal = _analyseNochmal && !_analyseAbbruch;
      _analyse = null;
      _analyseInGang = false;
      _analyseNochmal = false;
      _analyseAbbruch = false;
      notifyListeners();
      // Schwere Aufgaben warten, solange die Analyse arbeitet – jetzt
      // dürfen sie.
      _versucheStarten();
      if (nochmal && !_beendet) unawaited(starteHintergrundanalyse());
    }
  }

  /// Gesetzt, wenn eine Analyse angefragt wurde, während eine
  /// rechenintensive Aufgabe lief.
  bool _analyseZurueckgestellt = false;

  /// Ob ein zurückgestellter Analysedurchgang aussteht – für die Anzeige.
  bool get analyseZurueckgestellt => _analyseZurueckgestellt;

  /// Holt eine zurückgestellte Analyse nach, sobald die letzte
  /// rechenintensive Aufgabe durch ist.
  void _holeZurueckgestellteAnalyseNach() {
    if (!_analyseZurueckgestellt) return;
    if (laufendeSchwerarbeit.isNotEmpty) return;
    _analyseZurueckgestellt = false;
    unawaited(starteHintergrundanalyse());
  }

  /// Bricht nach der laufenden Datei ab – kein harter Abbruch mitten in
  /// einer Modell-Inferenz.
  void brichHintergrundanalyseAb() {
    if (!_analyseInGang) return;
    _analyseAbbruch = true;
  }

  // --- Aufgaben, die wirklich im Hintergrund laufen ----------------------

  /// Die laufenden und die eben beendeten Nachholvorgänge, nach ihrer
  /// Kennung.
  ///
  /// Warum hier und nicht im Bildschirm: Die Aufgabenübersicht öffnete
  /// bisher je Aufgabe ein Fortschrittsfenster. Das liess sich weder
  /// verkleinern noch beiseitelegen – wer die Bibliothek während der Arbeit
  /// ansehen wollte, musste den Vorgang abbrechen. Ein Lauf an dieser
  /// Stelle überlebt jeden Bildschirmwechsel.
  final Map<String, Hintergrundlauf> _laeufe = {};

  /// Der Lauf zu einer Kennung, oder `null`, wenn dort gerade nichts steht.
  Hintergrundlauf? lauf(String schluessel) => _laeufe[schluessel];

  /// Alle Läufe, die gerade tatsächlich arbeiten.
  Iterable<Hintergrundlauf> get laufendeAufgaben =>
      _laeufe.values.where((l) => l.laeuft);

  /// Alle Läufe, die eingereiht sind und auf einen Platz warten.
  Iterable<Hintergrundlauf> get wartendeAufgaben =>
      _laeufe.values.where((l) => l.wartet);

  /// Alles, was noch offen ist – laufend oder wartend.
  Iterable<Hintergrundlauf> get offeneAufgaben =>
      _laeufe.values.where((l) => l.offen);

  /// Wie viele rechenintensive Aufgaben nebeneinander laufen dürfen.
  ///
  /// Aus der Datenbank geladen (siehe `AppSettings.maxGleichzeitig`), bis
  /// dahin gilt die Vorgabe eins. Ein Feld und keine Abfrage bei jedem
  /// Start: Die Schlange wird bei jedem Fortschrittsbescheid angesehen.
  int _maxGleichzeitig = 1;

  int get maxGleichzeitig => _maxGleichzeitig;

  /// Setzt die Obergrenze und lässt sofort nachrücken, was dadurch darf.
  Future<void> setzeMaxGleichzeitig(int anzahl) async {
    final wert = anzahl < 1 ? 1 : anzahl;
    if (wert == _maxGleichzeitig) return;
    _maxGleichzeitig = wert;
    await db.setzeMaxGleichzeitigeAufgaben(wert);
    notifyListeners();
    _versucheStarten();
  }

  /// Ob überhaupt noch etwas arbeitet – einschliesslich der
  /// Hintergrundanalyse, die ihren eigenen Zustand führt. Grundlage für die
  /// Rückfrage beim Beenden (siehe BeendenWaechter).
  bool get etwasLaeuft => analyseLaeuft || offeneAufgaben.isNotEmpty;

  /// Die laufenden Aufgaben, die als teure Auswertung gelten – Modell im
  /// Speicher oder dieselbe Arbeit wie eine Stufe der Hintergrundanalyse.
  Iterable<Hintergrundlauf> get laufendeSchwerarbeit =>
      laufendeAufgaben.where((l) => l.rechenintensiv);

  /// Warum eine Aufgabe gerade nicht eingereiht werden kann – `null`
  /// heisst: sie kann.
  ///
  /// **Es ist nur noch ein Grund übrig.** Bis Fassung 2.2.3 wies diese
  /// Prüfung auch dann ab, wenn eine andere schwere Aufgabe lief oder die
  /// Hintergrundanalyse arbeitete. Der Anlass dafür war richtig und gilt
  /// weiter: Vier Klicks genügten, um Gesichter, Bildbeschreibung,
  /// Einbettung und Übersetzung gleichzeitig zu starten – deren Modelle
  /// liegen dann zusammen im Speicher (allein CLIP-Bild 335 MB und die
  /// Bildbeschreibung 235 MB, gemessen), und dieselben Fotos werden
  /// vierfach dekodiert.
  ///
  /// Die **Antwort** darauf war falsch. Abweisen heisst: Der Mensch muss
  /// sich merken, was er noch wollte, und das Ende der ersten Aufgabe
  /// abpassen. Seither wird eingereiht und der Reihe nach abgearbeitet
  /// (siehe [_versucheStarten]); wie viele nebeneinander dürfen, steht in
  /// [maxGleichzeitig].
  ///
  /// Dieselbe Arbeit zweimal in die Schlange zu stellen bleibt sinnlos.
  ///
  /// Ohne die frühere Angabe `rechenintensiv`: Sie entschied, ob abgewiesen
  /// wird, und tut das nicht mehr. Ein Parameter, den niemand liest, ist
  /// eine Behauptung über die Regel, die nicht mehr stimmt.
  ///
  /// [amServer]: ob der Server dieselbe Arbeit selbst erledigt. Ohne
  /// Gegenstück dort (die Ablage ordnen) heisst die Abweisung
  /// [Startabweisung.nurOhneServer] – „dort läuft diese Arbeit“ stimmte
  /// sonst nicht (IMP-131).
  ///
  /// [auchVerbunden]: Die Arbeit geschieht hier und geht danach wie ein
  /// Import zum Server – etwa das Zusammenfügen zu HDR oder Panorama
  /// (#498). Dann gilt nur noch, dass sie nicht doppelt läuft.
  Startabweisung? pruefeStart(
    String schluessel, {
    bool amServer = true,
    bool auchVerbunden = false,
  }) => verbunden && !auchVerbunden
      ? (amServer ? Startabweisung.amServer : Startabweisung.nurOhneServer)
      : (_laeufe[schluessel]?.offen ?? false)
      ? Startabweisung.laeuftBereits
      : null;

  /// Ob [lauf] jetzt losdarf.
  ///
  /// Aufgaben ohne Modell (Orte einlesen, XMP schreiben, Live-Photo-Paare)
  /// laufen immer sofort – sie kosten nichts, was sich gegenseitig im Weg
  /// stünde, und würden in einer Schlange nur warten, ohne dass jemand
  /// etwas davon hätte.
  bool _darfLosgehen(Hintergrundlauf lauf) {
    if (!lauf.rechenintensiv) return true;
    // Die Analyse arbeitet genau diese Stufen ab – zwei Durchgänge gingen
    // sonst dieselbe Liste durch, mit zwei Modellsitzungen im Speicher.
    if (analyseLaeuft) return false;
    return laufendeSchwerarbeit.length < _maxGleichzeitig;
  }

  /// Lässt aus der Schlange nachrücken, was darf.
  ///
  /// Wird an jeder Stelle gerufen, an der ein Platz frei werden kann: nach
  /// dem Einreihen, nach dem Ende eines Laufs, nach dem Ende der
  /// Hintergrundanalyse und nach einer Änderung von [maxGleichzeitig].
  ///
  /// In der Einfügereihenfolge, denn `Map` behält sie in Dart bei – wer
  /// zuerst angestossen hat, läuft zuerst. Eine eigene Liste daneben wäre
  /// eine zweite Quelle derselben Wahrheit.
  void _versucheStarten() {
    var etwasGestartet = false;
    for (final lauf in _laeufe.values.where((l) => l.wartet).toList()) {
      if (!_darfLosgehen(lauf)) continue;
      lauf.gestartet = true;
      etwasGestartet = true;
      unawaited(_fuehreAus(lauf));
    }
    if (etwasGestartet) notifyListeners();
  }

  /// Reiht die Aufgabe [schluessel] ein. Sie läuft los, sobald ein Platz
  /// frei ist – bei Aufgaben ohne Modell also sofort.
  ///
  /// Gibt den Grund zurück, wenn nicht eingereiht wurde (siehe
  /// [pruefeStart]). Kein `Future`: Das Einreihen selbst ist unmittelbar,
  /// und wer auf das Ende warten will, nimmt [Hintergrundlauf.abschluss].
  /// Vorher gab es hier ein `Future`, das erst mit dem **Ende des Laufs**
  /// erfüllt wurde – dieselbe Rückgabe für zwei ganz verschiedene Dinge,
  /// und jeder Aufrufer musste wissen, dass er es nicht abwarten darf.
  Startabweisung? reiheAufgabeEin({
    required String schluessel,
    required String titel,
    required String leermeldung,
    required Stream<ImportProgress> Function() strom,
    String Function(int getan, int gesamt)? bilanztext,
    bool rechenintensiv = false,
    bool amServer = true,
    bool auchVerbunden = false,
  }) {
    final abweisung = pruefeStart(
      schluessel,
      amServer: amServer,
      auchVerbunden: auchVerbunden,
    );
    if (abweisung != null) return abweisung;

    _laeufe[schluessel] = Hintergrundlauf(
      schluessel: schluessel,
      titel: titel,
      leermeldung: leermeldung,
      bilanztext: bilanztext,
      rechenintensiv: rechenintensiv,
      strom: strom,
    );
    notifyListeners();
    _versucheStarten();
    return null;
  }

  /// Arbeitet einen Lauf ab, der eben seinen Platz bekommen hat.
  Future<void> _fuehreAus(Hintergrundlauf lauf) async {
    // Auf [Hintergrundlauf.abschluss] warten statt auf ein `await for`:
    // Der Lauf muss von aussen abbrechbar sein, und ein gekündigtes
    // Abonnement meldet kein `onDone` mehr – ein `await for` bliebe dann
    // für immer stehen.
    // Gedrosselt melden, und nur an [fortschritt]. Ein Lauf über 8000 Fotos
    // meldet 8000 Fortschritte; fünf Aktualisierungen je Sekunde sind für
    // eine Zahl, die ein Mensch liest, reichlich.
    var letzteMeldung = DateTime.fromMillisecondsSinceEpoch(0);
    const drosselMs = 200;

    try {
      lauf.abo = lauf.strom().listen(
        (p) {
          lauf.erledigt = p.done;
          lauf.gesamt = p.total;
          lauf.datei = p.currentFile;
          // Die zuletzt gemeldete Zahl gilt: Ein Lauf schickt sie am
          // Schluss, und ein spaeteres `null` soll sie nicht loeschen.
          if (p.getan != null) lauf.getan = p.getan;
          final jetzt = DateTime.now();
          // Der letzte Schritt kommt immer durch, sonst bliebe die Anzeige
          // kurz vor der Gesamtzahl stehen.
          if (p.done >= p.total ||
              jetzt.difference(letzteMeldung).inMilliseconds >= drosselMs) {
            letzteMeldung = jetzt;
            _fortschritt.value++;
          }
        },
        onError: (Object e) {
          lauf.fehler = e;
          lauf.schliesseAb();
        },
        onDone: lauf.schliesseAb,
        cancelOnError: true,
      );
      await lauf.abschluss;
    } catch (e) {
      lauf.fehler = e;
    } finally {
      lauf.beendet = true;
      lauf.abo = null;
      // Ganz durchgelaufen: merken, wann. Die Karten der Aufgaben ohne
      // eigene Notiz je Aufnahme zählen danach nur, was seitdem dazukam
      // (Issue #15) – vorher stand dort nach jedem Lauf dieselbe Zahl.
      if (lauf.erfolgreich && lauf.vermerken) {
        try {
          await db.merkeAufgabenlauf(lauf.schluessel);
        } catch (_) {
          // Nur die Anzeige hängt daran; der Lauf selbst ist durch.
        }
      }
      notifyListeners();
      // Der frei gewordene Platz gehört dem nächsten in der Schlange.
      _versucheStarten();
      // Eine wegen dieser Aufgabe zurückgestellte Analyse jetzt nachholen.
      _holeZurueckgestellteAnalyseNach();
    }
  }

  /// Bricht den Lauf zu [schluessel] ab.
  ///
  /// Das Kündigen des Abonnements hält den Generator bei seinem nächsten
  /// `yield` an – also nach der gerade bearbeiteten Datei, nicht mitten in
  /// einer Modell-Inferenz. Die `finally`-Blöcke der Nachholvorgänge laufen
  /// dabei durch und geben ihre geliehenen Modelle zurück.
  void brichAufgabeAb(String schluessel) {
    final lauf = _laeufe[schluessel];
    if (lauf == null || lauf.beendet) return;
    lauf.abgebrochen = true;
    // Ein wartender Lauf hat noch kein Abonnement – ihn wegzunehmen ist
    // nichts weiter als ein Streichen aus der Schlange. Er verschwindet
    // ganz statt als beendeter Eintrag stehenzubleiben: Es gab nichts zu
    // sehen, also gibt es auch kein Ergebnis zu zeigen.
    if (lauf.wartet) {
      _laeufe.remove(schluessel);
      lauf.beendet = true;
      lauf.schliesseAb();
      notifyListeners();
      return;
    }
    final abo = lauf.abo;
    lauf.abo = null;
    // Erst melden, wenn das Kündigen wirklich durch ist – und nicht,
    // sobald es angestossen wurde.
    //
    // `cancel()` gibt ein Future zurück, das erst erfüllt ist, wenn der
    // Generator seinen `finally`-Block durchlaufen hat, und genau dort
    // gibt er sein geliehenes Modell zurück. Vorher stand hier
    // `unawaited(abo?.cancel())`, unmittelbar gefolgt von
    // `beendet = true` und `_versucheStarten()`: Der nächste in der
    // Schlange lief damit los, während der Abgebrochene noch mitten in
    // seiner letzten Inferenz steckte. Bei der Vorgabe von einer
    // gleichzeitigen Aufgabe lagen so zwei Modelle nebeneinander im
    // Speicher (Bildbeschreibung 235 MB und CLIP-Bild 335 MB, gemessen)
    // – genau der Zustand, den die Grenze verhindern soll.
    //
    // Das Ende selbst setzt weiterhin [_fuehreAus] in seinem `finally`,
    // das auf [Hintergrundlauf.abschluss] wartet. Bis dahin zählt der
    // Lauf als laufend, und das stimmt auch: Er arbeitet seine letzte
    // Datei noch ab.
    notifyListeners();
    unawaited(
      (abo?.cancel() ?? Future<void>.value()).whenComplete(lauf.schliesseAb),
    );
  }

  /// Der letzte Import – laufend oder beendet (IMP-039). Am Zustand und
  /// nicht am Fortschrittsblatt, damit das Blatt weggeschoben werden kann
  /// und die Aufgabenleiste wie die Schlussmeldung es wieder öffnen.
  Importlauf? get importlauf => _importlauf;
  Importlauf? _importlauf;

  /// Ein neuer Import löst den letzten ab; der räumt dabei weg, was nur er
  /// brauchte (siehe [Importlauf.verwerfe]).
  void setzeImportlauf(Importlauf lauf) {
    final alt = _importlauf;
    _importlauf = lauf;
    if (alt != null && !identical(alt, lauf)) unawaited(alt.verwerfe());
  }

  /// Startet einen Import als Lauf in der Aufgabenleiste – mit Fortschritt
  /// und „Abbrechen“ wie jede Aufgabe (siehe [Importlauf]).
  ///
  /// Nicht über [reiheAufgabeEin]: Der Import muss auch verbunden gehen
  /// (dort lädt er zum Server hoch), er wartet auf keinen Platz in der
  /// Schlange, und vermerkt wird er nicht.
  Hintergrundlauf starteImport({
    required String titel,
    required Stream<ImportProgress> Function() strom,
  }) {
    if (_laeufe[Importlauf.schluessel]?.offen ?? false) {
      throw StateError('pv_import_laeuft');
    }
    final lauf = Hintergrundlauf(
      schluessel: Importlauf.schluessel,
      titel: titel,
      leermeldung: titel,
      strom: strom,
      vermerken: false,
    );
    _laeufe[Importlauf.schluessel] = lauf;
    notifyListeners();
    _versucheStarten();
    return lauf;
  }

  /// Räumt einen beendeten Lauf weg, damit die Karte wieder ihre Zahlen
  /// zeigt. Ein noch laufender bleibt stehen.
  void verwerfeLauf(String schluessel) {
    if (_laeufe[schluessel]?.offen ?? false) return;
    if (_laeufe.remove(schluessel) != null) notifyListeners();
  }

  /// Die gemittelten Satzvektoren je Jahrzehnt für `schaetzeDatierung` –
  /// `null` ohne Textmodell der Bildsuche.
  ///
  /// Einmal je Sitzung gerechnet: 60 Sätze durch den Textkodierer kosten
  /// rund eine Sekunde, und sie hängen an nichts als dem Modell.
  Future<Map<int, Float32List>?> datierungssaetze() async {
    final schon = _datierungssaetze;
    if (schon != null) return schon;
    final saetze = await clipTextHalter.mit(
      (clip) => datierungssaetzeMit(clip.embedText),
    );
    return _datierungssaetze = saetze;
  }

  Map<int, Float32List>? _datierungssaetze;

  /// Sichert das Bild an [position] aus [video] als eigenes Foto.
  ///
  /// **Aus der Datei, die läuft.** Ist das Video zugeschnitten, zeigt der
  /// Abspieler die geschnittene Fassung, und [position] zählt ab deren
  /// Anfang. Gegriffen wird deshalb aus derselben Datei; für den
  /// Zeitpunkt kommt der Schnittanfang wieder dazu.
  Future<Videobildergebnis> sichereVideobild(
    AssetData video,
    Duration position,
  ) async {
    // Mit Server liegt das Video erst nach dem Holen hier.
    final datei = await paths.bereit(displayRelativePath(video));
    final schnitt = video.trimmedRelativePath == null
        ? null
        : await db.videoTrimForAsset(video.id);
    final stelle = videobildStelle(video, schnitt, position);
    final bild = await NativeImageConverter.generateVideoThumbnail(
      datei,
      // Gross genug für jedes Video; verkleinert wird ohnehin nicht über
      // die Grösse des Films hinaus.
      maxDimension: 8192,
      anteil: stelle.anteil,
      hoheQualitaet: true,
    );
    if (bild == null) return Videobildergebnis.fehlgeschlagen;

    final ordner = await Directory.systemTemp.createTemp('pv_videobild_');
    try {
      final sekunden = position.inSeconds;
      final name =
          '${p.basenameWithoutExtension(video.originalFileName)}'
          '-${sekunden ~/ 60}m${(sekunden % 60).toString().padLeft(2, '0')}s'
          '.jpg';
      final ziel = File(p.join(ordner.path, name));
      await ziel.writeAsBytes(bild.jpegBytes);
      if (verbunden) return await _videobildHochladen(ziel, video, stelle.wann);
      final ergebnis = await importService.importFile(ziel.path);
      // Prüfsumme gleich: genau dieses Bild liegt schon in der Bibliothek.
      if (ergebnis.outcome == ImportOutcome.duplicateSkipped) {
        return Videobildergebnis.schonDa;
      }
      final id = ergebnis.assetId;
      if (ergebnis.outcome != ImportOutcome.imported || id == null) {
        return Videobildergebnis.fehlgeschlagen;
      }
      await db.uebernimmVideoangaben(id, video, stelle.wann);
      await _postProcessNewAsset(id);
      if (await db.autoAnalyzeAfterImportEnabled()) {
        unawaited(starteHintergrundanalyse());
      }
      return Videobildergebnis.gesichert;
    } finally {
      await ordner.delete(recursive: true);
    }
  }

  /// Das Standbild geht zum Server, und der trägt Zeit, Ort und Kamera des
  /// Videos ein (#302).
  Future<Videobildergebnis> _videobildHochladen(
    File bild,
    AssetData video,
    DateTime wann,
  ) async {
    final a = abgleich;
    if (a == null) return Videobildergebnis.fehlgeschlagen;
    final kopf = await TusHochladen(a.verbindung)
        .lade(bild, 'api/v1/hochladen', {
          'filename': p.basename(bild.path),
          'videoVon': video.id,
          'videoZeit': '${wann.millisecondsSinceEpoch}',
          'geaendert': '${wann.millisecondsSinceEpoch}',
        });
    switch (kopf['pv-ausgang']) {
      case 'imported':
        await a.empfange();
        return Videobildergebnis.gesichert;
      case 'duplicateSkipped':
        return Videobildergebnis.schonDa;
      default:
        return Videobildergebnis.fehlgeschlagen;
    }
  }

  /// Legt [jpeg] als neues Foto namens [name] in die Bibliothek – etwa eine
  /// Collage (#301). Nur ohne Server; verbunden legt der Server es an.
  /// Gibt die Kennung, oder `null`, wenn genau dieses Bild schon da ist.
  /// Scheitert das Einlesen, ist das ein [StateError] – nichts darf
  /// „gespeichert“ melden, was nicht angekommen ist.
  Future<String?> sichereNeuesFoto(Uint8List jpeg, String name) async {
    _nurOhneServer();
    final ordner = await Directory.systemTemp.createTemp('pv_neu_');
    try {
      final ziel = File(p.join(ordner.path, name));
      await ziel.writeAsBytes(jpeg, flush: true);
      final ergebnis = await importService.importFile(ziel.path);
      if (ergebnis.outcome == ImportOutcome.duplicateSkipped) return null;
      final id = ergebnis.assetId;
      if (ergebnis.outcome != ImportOutcome.imported || id == null) {
        throw StateError(ergebnis.error ?? 'pv_import_gescheitert');
      }
      await _postProcessNewAsset(id);
      if (await db.autoAnalyzeAfterImportEnabled()) {
        unawaited(starteHintergrundanalyse());
      }
      return id;
    } finally {
      await ordner.delete(recursive: true);
    }
  }

  /// Legt das Ergebnis eines Hochskalier-Auftrags als Variante neben sein
  /// Original (#500, siehe hochskalieren_ablegen.dart) – ohne Server über
  /// den Import hier, mit Server über das Hochladen dorthin.
  ///
  /// Nachbearbeitung und Auswertung kommen erst nach dem Ablegen: Das
  /// Ablegen läuft in der Tresorreihe, und die Auswertung reiht sich selbst
  /// dort ein – darin aufgerufen, wartete sie auf sich selbst. Scheitert
  /// die Nachbearbeitung, ist die Aufnahme trotzdem angelegt und
  /// eingeordnet; der Auftrag gilt dann nicht als gescheitert (siehe
  /// `legeHochskaliertAb`).
  Future<String?> _legeHochskaliertAb(Hochskalierablage ablage) async {
    final a = abgleich;
    if (verbunden && a != null) {
      final id = await legeHochskaliertAmServerAb(
        db: db,
        ablage: ablage,
        paths: paths,
        hochladen: (datei, angaben, {fortsetzen, angelegt, abbrechen}) =>
            TusHochladen(a.verbindung).lade(
              datei,
              'api/v1/hochladen',
              angaben,
              fortsetzen: fortsetzen,
              angelegt: angelegt,
              abbrechen: abbrechen,
            ),
        abholen: a.empfange,
      );
      unawaited(pruefeServerspeicher());
      return id;
    }
    return legeHochskaliertAb(
      db: db,
      paths: paths,
      importe: importService,
      ablage: ablage,
      nachbearbeiten: (id) async {
        await _postProcessNewAsset(id);
        if (await db.autoAnalyzeAfterImportEnabled()) {
          unawaited(starteHintergrundanalyse());
        }
      },
    );
  }

  /// Legt eine abgeleitete Aufnahme – einen Live-Effekt, ein als neues
  /// Video gesichertes bearbeitetes Video (#542) – als Variante neben ihre
  /// Quelle, auf demselben Weg wie eine Vergrösserung (siehe
  /// [_legeHochskaliertAb] und [Hochskalierablage.datei]).
  Future<String?> legeAbgeleitetAb(Hochskalierablage ablage) =>
      _legeHochskaliertAb(ablage);

  /// Siehe [Nachbearbeitung.neueAufnahme].
  Future<void> _postProcessNewAsset(String assetId) =>
      nachbearbeitung.neueAufnahme(assetId);

  /// Setzt den Ort von Hand – und trägt die Ortsnamen gleich mit nach.
  ///
  /// **Beides gehört zusammen.** [AppDatabase.setLocation] leert die alten
  /// Namen, weil sie zur alten Koordinate gehören; ohne diesen zweiten
  /// Schritt stünde das Foto bis zum nächsten Lauf der Hintergrundaufgabe
  /// ohne Ortsangabe da, obwohl gerade eine gesetzt wurde.
  ///
  /// Mit `null` für beide Koordinaten wird der Ort entfernt – dann bleiben
  /// auch die Namen leer, und das ist die Wahrheit: Es ist keiner bekannt.
  ///
  /// Ohne eingespielten GeoNames-Datensatz bleibt es bei der Koordinate.
  ///
  /// **Die Namen gehen im selben Befehl mit** (#511). Vorher kam erst der
  /// Befehl und danach ein eigener Schreibvorgang für die Namen. In einer
  /// verbundenen Bibliothek lehnt die Serversperre jeden Schreibvorgang
  /// ausserhalb eines Befehls ab; die Namen gingen dort verloren.
  Future<void> setzeOrtVonHand(
    List<String> assetIds,
    double? breite,
    double? laenge,
  ) async {
    if (breite == null || laenge == null) {
      await db.fuehreAus(OrtSetzen(assetIds, null, null));
      return;
    }
    // **Kein `await geoBereit` hier**, anders als beim Import. Der wartet
    // darauf, weil er in der ersten halben Sekunde nach dem Start laufen
    // kann; ein Handgriff am Bildschirm kann das nicht. Und der Preis wäre
    // hoch: `geoBereit` ist ein Future aus dem Zeitgeber-Bereich des
    // Starts, und darauf zu warten hängt in einem Widget-Prüfstand
    // wortlos – dieselbe Falle wie beim echten Lesen von der Platte.
    // Ist das Verzeichnis wirklich noch nicht da, trägt der Nachtrag die
    // Namen später ein.
    final treffer = geocoder?.lookup(breite, laenge);
    // **Eine Anweisung, keine Schleife.** Alle bekommen denselben Ort –
    // es gibt also nichts, was je Aufnahme verschieden wäre. Vorher stand
    // hier ein UPDATE je Foto; bei 500 Fotos gemessen 163 ms gegen 2 ms.
    // Wichtiger als die Zeit: Eine Schleife, die in der Mitte scheitert,
    // lässt die eine Hälfte am neuen Ort und die andere am alten stehen.
    await db.fuehreAus(
      OrtSetzen(
        assetIds,
        breite,
        laenge,
        land: treffer?.country,
        region: treffer?.state,
        stadt: treffer?.city,
      ),
    );
  }

  /// Siehe [Auswertungen.rescanFaces].
  Stream<ImportProgress> rescanFaces({required bool onlyNewPhotos}) =>
      auswertungen.rescanFaces(onlyNewPhotos: onlyNewPhotos);

  /// Manuelles (Re-)Erzeugen von Thumbnails/Vorschauen, z.B. nachdem die
  /// native Bildkonvertierung für HEIC/DNG oder die Video-Thumbnail-
  /// Erzeugung erst nachträglich eingerichtet wurde. [onlyMissing] = true
  /// verarbeitet nur Assets ohne Thumbnail.
  Stream<ImportProgress> regenerateThumbnails({
    required bool onlyMissing,
  }) async* {
    final assets = onlyMissing
        ? await aufnahmenOhneVorschaubild()
        : await db.assetsForThumbnailRegen(onlyMissing: false);
    var done = 0;
    yield ImportProgress(0, assets.length);
    for (final asset in assets) {
      await _erzeugeVorschaubild(asset, bild: asset.type == 'IMAGE');
      done++;
      yield ImportProgress(
        done,
        assets.length,
        currentFile: asset.originalFileName,
      );
    }
  }

  /// Aufnahmen, denen ein Vorschaubild fehlt: ohne Eintrag in der
  /// Datenbank (siehe `assetsForThumbnailRegen`) – oder mit einem Eintrag,
  /// dessen Datei nicht mehr da ist.
  ///
  /// **Warum auch die Datei.** Wurde eine Miniatur im Bibliotheksordner
  /// gelöscht, stand ihr Pfad weiter in der Datenbank, und „Fehlende
  /// erzeugen“ fand nichts (IMP-135). In einer verbundenen Bibliothek ist
  /// der Ordner ein Zwischenspeicher: Dort fehlt eine Datei nicht, sie ist
  /// nur noch nicht geholt.
  Future<List<AssetData>> aufnahmenOhneVorschaubild() async {
    final ohneEintrag = await db.assetsForThumbnailRegen(onlyMissing: true);
    if (paths.beschaffe != null) return ohneEintrag;
    final schon = {for (final a in ohneEintrag) a.id};
    final fehlend = [...ohneEintrag];
    for (final a in await db.assetsForThumbnailRegen(onlyMissing: false)) {
      if (schon.contains(a.id)) continue;
      for (final pfad in [a.thumbnailRelativePath, a.previewRelativePath]) {
        if (pfad != null && !await paths.absolute(pfad).exists()) {
          fehlend.add(a);
          break;
        }
      }
    }
    return fehlend;
  }

  /// Erzeugt Miniatur und Vorschau von [asset] neu – als Bild oder, mit
  /// [bild] `false`, als Video – und trägt sie ein. Scheitert es, bleibt
  /// es beim Eintrag im Protokoll; der Lauf geht weiter.
  ///
  /// In der [inTresorreihe] und mit dem frischen Stand der Aufnahme (#430):
  /// Die Liste stammt vom Beginn des Laufs. Wurde ein Foto seither
  /// gesperrt, lagen sonst Miniatur und Vorschau im Klartext über den
  /// verschlüsselten, und das Entsperren scheiterte an ihnen.
  Future<void> _erzeugeVorschaubild(AssetData asset, {required bool bild}) =>
      inTresorreihe(paths, () async {
        final frisch = await db.assetById(asset.id);
        if (frisch == null || frisch.isLocked) return;
        await _erzeugeVorschaubildJetzt(frisch, bild: bild);
      });

  Future<void> _erzeugeVorschaubildJetzt(
    AssetData asset, {
    required bool bild,
  }) async {
    try {
      // Verbunden holt [StoragePaths.bereit] ein noch nicht geholtes
      // Original erst her.
      final quelle = await paths.bereit(asset.relativePath);
      final result = bild
          ? await importService.generateThumbnailAndPreview(
              quelle,
              asset.id,
              p.extension(asset.originalFileName),
            )
          : await importService.generateVideoThumbnail(quelle, asset.id);
      if (result.hasThumbnail || result.durationSeconds != null) {
        await db.updateThumbnailInfo(
          asset.id,
          thumbnailRelativePath: result.thumbnailRelativePath,
          previewRelativePath: result.previewRelativePath,
          widthPx: result.width,
          heightPx: result.height,
          durationSeconds: result.durationSeconds,
        );
      }
    } catch (e) {
      debugPrint(
        'Vorschau-Erzeugung fehlgeschlagen für ${asset.originalFileName}: $e',
      );
    }
  }

  /// Rendert alle bereits entwickelten Fotos (siehe DevelopScreen) mit
  /// ihren gespeicherten Einstellungen neu – z.B. sinnvoll nach einer
  /// Änderung an der nativen Render-Logik selbst. Die Einstellungen bleiben
  /// dabei unverändert, nur das gerenderte Bild wird neu erzeugt (bis auf
  /// den Namen einer alten Farbtabelle, siehe unten).
  ///
  /// Auch verbunden (#109): Original und Masken holt [StoragePaths.bereit],
  /// das Ergebnis legt [legeEntwicklungAb] zum Server.
  ///
  /// **Ohne Farbtabelle kein neues Bild** (#739). Fehlt die Tabelle eines
  /// Fotos hier, bleibt es, wie es ist: Bis 3.89 rechnete es ohne sie,
  /// behielt aber ihren Pfad, und das JPEG für alle Geräte wich von den
  /// Einstellungen ab. Wie viele so liegen blieben, sagt die Schlussbilanz
  /// ([ImportProgress.getan] zählt nur die neu gerenderten). Eine Tabelle,
  /// die hier liegt, geht vorher zum Server, eine von vor 3.90 unter
  /// ihrem eindeutigen Namen ([farbtabelleAblegen]) – nur ihr Pfad in den
  /// Einstellungen ändert sich dabei.
  Stream<ImportProgress> redevelopAll() async* {
    final entries = await db.assetsWithDevelopSettings();
    var done = 0;
    var gerendert = 0;
    // Je Tabelle einmal gelesen und abgelegt; `null`, wenn sie fehlt oder
    // der Server sie nicht nahm.
    final tabellen = <String, Future<({String pfad, CubeLut lut})?>>{};
    Future<({String pfad, CubeLut lut})?> tabelle(String pfad) async {
      final lut = await ladeFarbtabelle(paths, pfad);
      if (lut == null) return null;
      try {
        return (pfad: await farbtabelleAblegen(paths, pfad), lut: lut);
      } catch (e) {
        debugPrint('Farbtabelle $pfad nicht abgelegt: $e');
        return null;
      }
    }

    yield ImportProgress(0, entries.length);
    for (final (asset, settings) in entries) {
      try {
        final lutPfad = farbtabellenpfad(settings.lutPath);
        final farbe = lutPfad == null
            ? null
            : await (tabellen[lutPfad] ??= tabelle(lutPfad));
        if (lutPfad != null && farbe == null) throw FarbtabelleFehlt(lutPfad);
        // Alle Regler, auch Kurve, Mischer und Farbtabelle – bis 3.51 nur
        // die acht Grundregler, und jedes Foto kam ohne sie zurück (#283).
        final adjustments = reglerAusEinstellungen(settings, lut: farbe?.lut);
        final masks = await db.masksForAsset(asset.id);
        final bytes = await NativeImageConverter.developImage(
          await paths.bereit(asset.relativePath),
          adjustments: adjustments,
          masks: [
            for (final mask in masks)
              MaskAdjustmentLayer(
                maskFilePath: (await paths.bereit(mask.maskRelativePath)).path,
                adjustments: reglerAusMaske(mask),
              ),
          ],
          maxDimension: 4096,
          quality: 0.92,
        );
        if (bytes != null) {
          // Die gespeicherte Zeile, wie sie ist: Neu gerendert wird, nicht
          // neu eingestellt. Eine eigene Aufzählung der Spalten vergässe
          // beim nächsten neuen Regler wieder einen.
          await legeEntwicklungAb(
            db: db,
            paths: paths,
            assetId: asset.id,
            jpeg: bytes,
            einstellungen: settings
                .copyWith(lutPath: Value(farbe?.pfad))
                .toCompanion(false),
          );
          gerendert++;
        }
      } catch (e) {
        debugPrint(
          'Neu-Rendern fehlgeschlagen für ${asset.originalFileName}: $e',
        );
      }
      done++;
      yield ImportProgress(
        done,
        entries.length,
        currentFile: asset.originalFileName,
        getan: done == entries.length ? gerendert : null,
      );
    }
  }

  /// Prüft die komplette Bibliothek erneut auf Live-Photo-Paare – für
  /// Fotos/Videos, die bereits vor Einführung dieser Funktion importiert
  /// wurden.
  ///
  /// Vorher löst er falsch verknüpfte Paare (zwei Fotos, oder Hälften, die
  /// zeitlich nicht zusammengehören); deren Fotos sucht er danach wie alle
  /// unverknüpften neu zu. Das tat bis hierher nur der einmalige Nachlauf
  /// beim Start (IMP-133).
  Stream<ImportProgress> relinkLivePhotos() async* {
    await nachbearbeitung.loeseFalscheLivePhotoPaare();
    final images = await db.unlinkedAssetsOfType('IMAGE');
    var done = 0;
    yield ImportProgress(0, images.length);
    for (final asset in images) {
      await _tryLinkLivePhoto(asset);
      done++;
      yield ImportProgress(
        done,
        images.length,
        currentFile: asset.originalFileName,
      );
    }
  }

  /// Setzt die Dateiart auf das, was die Bytes hergeben.
  ///
  /// **Der Anlass.** In der Prüfbibliothek sind 31 von 440 als Video
  /// geführten Aufnahmen in Wahrheit JPEG oder HEIC – Standbilder, die
  /// unter einem `.mov`-Namen ankamen. Bis zur Umstellung entschied
  /// ausschliesslich die Endung, und als Video geführt fielen sie aus
  /// jeder Auswertung heraus: keine Beschreibung, keine Schlagwörter,
  /// keine Gesichter, kein Ort. Ihre Miniatur fehlte ebenfalls — der
  /// Videowandler bekam ein Standbild und lieferte nichts (gemessen: 33
  /// der 440 hatten keine).
  ///
  /// Die Datei bleibt liegen, wo sie liegt, und behält ihren Namen. Nur
  /// die Art wird berichtigt und alles Abgeleitete verworfen; Ort, Datum
  /// und Auswertung holen danach die gewohnten Aufgaben nach — sie sehen
  /// die Aufnahme jetzt zum ersten Mal. Miniatur und Vorschau entstehen
  /// gleich hier: Ohne sie stünde das Foto als leere Kachel da, bis jemand
  /// „Vorschaubilder erzeugen“ anstösst (IMP-132).
  Stream<ImportProgress> repariereDateiarten() async* {
    final verdaechtig = await db.alsVideoGefuehrte();
    var done = 0;
    var berichtigt = 0;
    yield ImportProgress(0, verdaechtig.length);
    for (final asset in verdaechtig) {
      try {
        final datei = (await paths.bereit(asset.relativePath));
        if (await datei.exists()) {
          final kennung = await ImportService.inhaltskennung(datei, null);
          if (kennung != null) {
            await db.setzeDateiart(
              asset.id,
              'IMAGE',
              dateiformat: kennung.substring(1),
            );
            await _erzeugeVorschaubild(asset, bild: true);
            berichtigt++;
          }
        }
      } catch (e) {
        debugPrint('Dateiart für ${asset.originalFileName} nicht geprüft: $e');
      }
      done++;
      yield ImportProgress(
        done,
        verdaechtig.length,
        currentFile: asset.originalFileName,
      );
    }
    debugPrint('Dateiarten berichtigt: $berichtigt');
  }

  /// Liest GPS-Orte nachträglich aus Fotos ein, die vor Einführung dieser
  /// Funktion importiert wurden (siehe Werkzeuge → Orte). Fotos ohne
  /// EXIF-GPS-Daten bleiben unverändert – nur ein Fund führt zu einem
  /// DB-Update.
  Stream<ImportProgress> backfillLocations({bool alle = false}) async* {
    final assets = await db.assetsForLocationBackfill(alle: alle);
    var done = 0;
    yield ImportProgress(0, assets.length);

    // Der Vermerk „nachgesehen" blockweise, aus demselben Grund wie bei
    // den Ortsnamen: Das Lesen der Datei ist der teure Teil, aber
    // tausende Einzelschreibvorgänge daneben wären es auch. Blöcke und
    // nicht ein einziger Schreibvorgang am Ende, damit ein Abbruch nach
    // der halben Zeit die halbe Arbeit behält.
    const blockGroesse = 200;
    var block = <String>[];
    Future<void> blockSchreiben() async {
      if (block.isEmpty) return;
      final zuSchreiben = block;
      block = [];
      await db.markGpsGeprueft(zuSchreiben);
    }

    try {
      for (final asset in assets) {
        final gps = await importService.readGpsLocation(
          (await paths.bereit(asset.relativePath)),
        );
        if (gps != null) {
          await db.fuehreAus(
            OrtSetzen([asset.id], gps.latitude, gps.longitude),
          );
        }
        block.add(asset.id);
        if (block.length >= blockGroesse) await blockSchreiben();
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      // Auch bei Abbruch: Was angesehen wurde, ist angesehen. Ein
      // gekündigtes Abonnement hält den Generator beim nächsten `yield`
      // an und durchläuft diesen Block.
      await blockSchreiben();
    }
  }

  /// Sieht in jeder Datei nach, ob sie ein Aufnahmedatum trägt – und
  /// vermerkt bei denen, die keines tragen, dass ihr Datum **geraten** ist
  /// (siehe [Assets.datumGeschaetzt]).
  ///
  /// **Warum ein Lauf über die Dateien und nicht eine Regel über die
  /// Datenbank.** Es wäre eine Zeile SQL, alles zu markieren, was auf
  /// einer vollen Stunde liegt – an der echten Bibliothek träfe das 1097
  /// Aufnahmen und damit fast genau die richtigen. Aber eben nur fast:
  /// Ein Foto, das wirklich um Punkt achtzehn Uhr entstand, bekäme eine
  /// Marke, die eine Falschaussage wäre. Und eine Marke, die selbst
  /// geraten ist, taugt nicht als Auskunft darüber, was geraten ist.
  ///
  /// Der Lauf ist einmalig: Was angesehen wurde, bleibt angesehen
  /// ([AppDatabase.markDatumGeprueft]). `alle: true` sieht auch dort noch
  /// einmal nach – der Weg für Dateien, die ausserhalb der App
  /// nachträglich ein Datum bekommen haben.
  Stream<ImportProgress> backfillDatumsherkunft({bool alle = false}) async* {
    final assets = await db.assetsFuerDatumsherkunft(alle: alle);
    var done = 0;
    var geraten = 0;
    var unlesbar = 0;
    var mitZone = 0;
    yield ImportProgress(0, assets.length);

    // Blockweise aus demselben Grund wie beim Ortsnachtrag: Das Lesen der
    // Datei ist der teure Teil, aber tausende Einzelschreibvorgänge
    // daneben wären es auch. Und ein Abbruch nach der halben Zeit behält
    // die halbe Arbeit.
    const blockGroesse = 200;
    var block = <String>[];
    var ohneDatum = <String>[];
    var versatz = <String, int>{};
    Future<void> blockSchreiben() async {
      if (block.isEmpty) return;
      final zuSchreiben = block;
      final markieren = ohneDatum;
      final zonen = versatz;
      block = [];
      ohneDatum = [];
      versatz = {};
      await db.markDatumGeprueft(
        zuSchreiben,
        geschaetzt: markieren,
        versatz: zonen,
      );
    }

    try {
      for (final asset in assets) {
        final datei = (await paths.bereit(asset.relativePath));
        // Eine Datei, die nicht da ist, sagt nichts – und „nicht da"
        // heisst nicht „ohne Datum". Sie bleibt ungeprüft, damit ein
        // späterer Lauf sie wieder aufgreift.
        if (await datei.exists()) {
          try {
            final befund = await importService.pruefeAufnahmedatum(datei);
            // Ein Fehlschlag des Lesers ist kein Befund. Beim ersten Lauf
            // über die echte Bibliothek meldete der Nachtrag alle 909 CR3
            // als „ohne Datum" – sie tragen alle eines, nur konnte es
            // niemand lesen. Die bleiben ungeprüft und kommen im nächsten
            // Lauf wieder dran.
            if (befund.lesbar) {
              if (befund.zeitpunkt == null) {
                ohneDatum.add(asset.id);
                geraten++;
              }
              // Die Zeitzone kommt aus demselben Tagsatz – die Datei ist
              // ohnehin offen. Ein eigener Lauf dafuer hiesse,
              // achttausend Dateien ein zweites Mal zu lesen.
              if (befund.versatzMinuten case final v?) {
                versatz[asset.id] = v;
                mitZone++;
              }
              block.add(asset.id);
            } else {
              unlesbar++;
            }
          } catch (e) {
            debugPrint('Datum für ${asset.originalFileName} nicht lesbar: $e');
          }
        }
        if (block.length >= blockGroesse) await blockSchreiben();
        done++;
        yield ImportProgress(
          done,
          assets.length,
          currentFile: asset.originalFileName,
        );
      }
    } finally {
      await blockSchreiben();
    }
    debugPrint(
      'Datumsherkunft: $geraten von ${assets.length} geraten, '
      '$unlesbar nicht lesbar, $mitZone mit Zeitzone',
    );
  }

  /// Siehe [Auswertungen.backfillWiedererkennung].
  Stream<ImportProgress> backfillWiedererkennung({
    bool alle = false,
    bool beiseite = false,
  }) => auswertungen.backfillWiedererkennung(alle: alle, beiseite: beiseite);

  /// Siehe [Auswertungen.backfillVideobilder].
  Stream<ImportProgress> backfillVideobilder({bool alle = false}) =>
      auswertungen.backfillVideobilder(alle: alle);

  /// Löst für Fotos mit bekanntem GPS-Ort, aber noch ohne Land/Bundesland/
  /// Stadt, die lokale/offline Umkehr-Geokodierung aus (siehe Werkzeuge →
  /// Ort) – z.B. für Fotos, die vor dem Herunterladen des GeoNames-
  /// Datensatzes importiert wurden. Braucht keinen Dateizugriff: Breiten-
  /// und Längengrad liegen bereits in der Datenbank. Verbunden erledigt das
  /// der Server bei jeder Auswertung (#629).
  Stream<ImportProgress> backfillLocationNames() async* {
    await geoBereit;
    final engine = geocoder;
    if (engine == null) {
      yield ImportProgress(0, 0);
      return;
    }
    yield* trageOrtsnamenNach(db, engine);
  }

  /// Liest Kamera-/Objektiv-Angaben nachträglich aus Fotos ein, die vor
  /// Einführung dieser Funktion importiert wurden (siehe Werkzeuge →
  /// Kamera). Fotos ohne entsprechende EXIF-Daten bleiben unverändert.
  Stream<ImportProgress> backfillCameraMetadata() async* {
    final assets = await db.assetsForCameraMetadataBackfill();
    var done = 0;
    yield ImportProgress(0, assets.length);
    for (final asset in assets) {
      final info = await importService.readCameraInfo(
        (await paths.bereit(asset.relativePath)),
      );
      if (!info.isEmpty) {
        await db.fuehreAus(KameraangabenSetzen(asset.id, info));
        await applyCameraPreset(
          asset.id,
          cameraMake: info.make,
          cameraModel: info.model,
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

  /// Trägt Aufnahmedatum, Kamera und Objektiv für RAW-Fotos nach, deren
  /// Metadaten beim Import nicht gelesen werden konnten – und verschiebt
  /// die Datei, wenn sich dadurch der Monat ändert.
  ///
  /// Anlass: `package:exif` liest nur TIFF/JPEG. Bei CR3 (ISO-BMFF, wie
  /// MP4) kamen NULL Tags heraus, und der Import fiel für das Datum auf
  /// den Zeitstempel der Quelldatei zurück. Das ist der teurere Schaden:
  /// In einer Bibliothek mit 909 CR3-Dateien lagen 891 Daten falsch, 517
  /// davon im falschen Monat und 236 im falschen Jahr.
  ///
  /// Reihenfolge beim Verschieben: erst die Datei umhängen, dann die
  /// Datenbank. Scheitert die Datenbank, wird die Datei zurückgelegt.
  /// Andersherum zeigte die Datenbank auf einen Pfad, den es noch nicht
  /// gibt.
  Stream<ImportProgress> korrigiereAufnahmedaten() async* {
    // RAW und Videos: Bei beiden liest `package:exif` nichts, und der
    // Import fiel auf den Zeitstempel der Datei zurück. Bei JPEG gab es
    // diesen Weg nie. Die Bedingung steht seit Fassung 59 in der Abfrage
    // selbst – sonst kämen achttausend Zeilen herüber, von denen hier
    // siebentausend wieder wegfielen, und die Zahl auf der Karte liesse
    // sich nur ausrechnen, indem man dieselbe Arbeit ein zweites Mal tut.
    final kandidaten = await db.assetsFuerDatumskorrektur();
    var done = 0;
    yield ImportProgress(0, kandidaten.length);
    for (final asset in kandidaten) {
      final datei = (await paths.bereit(asset.relativePath));
      if (await datei.exists()) {
        final daten = await importService.readAufnahmedaten(datei);
        if (!daten.kamera.isEmpty) {
          await db.fuehreAus(KameraangabenSetzen(asset.id, daten.kamera));
          await applyCameraPreset(
            asset.id,
            cameraMake: daten.kamera.make,
            cameraModel: daten.kamera.model,
          );
        }
        final neu = daten.zeitpunkt;
        // Eine Minute Spielraum: Sekundenbruchteile und Rundungen der
        // verschiedenen Wege sollen keine Verschiebung auslösen.
        if (neu != null &&
            neu.difference(asset.fileCreatedAt).abs() >
                const Duration(minutes: 1)) {
          await _datumUmschreiben(asset, neu);
        }
      }
      done++;
      yield ImportProgress(
        done,
        kandidaten.length,
        currentFile: asset.originalFileName,
      );
    }
  }

  /// Holt Fotos aus dem Papierkorb zurück – und stellt dabei ihr
  /// Aufnahmedatum richtig, falls es beim Import nicht gelesen werden
  /// konnte.
  ///
  /// Warum hier und nicht in [AppDatabase.restoreFromTrash]: Das Datum
  /// steht in der Datei, und die Datenbankschicht kennt keine Dateien.
  ///
  /// Warum überhaupt: [korrigiereAufnahmedaten] überspringt den
  /// Papierkorb – dort stört ein falsches Datum niemanden, weil die Fotos
  /// weder in der Zeitleiste noch im Kalender auftauchen. Beim
  /// Zurückholen ändert sich das schlagartig: Ohne diesen Schritt käme
  /// ein CR3-Foto mit dem Zeitstempel seiner Datei zurück und landete
  /// wieder im falschen Monat. Gemessen an einer echten Bibliothek waren
  /// das 36 von 36 der noch falsch datierten Fotos.
  ///
  /// Nur RAW und Videos: Bei JPEG kam das Datum immer aus den EXIF-Daten,
  /// dort gibt es nichts nachzuholen.
  Future<void> ausPapierkorbHolen(List<String> assetIds) async {
    // Erst zurückholen. Scheitert das Nachlesen danach, ist das Foto
    // trotzdem wieder da – nur mit dem Datum, das es vorher hatte.
    await db.fuehreAus(AusDemPapierkorb(assetIds));

    for (final id in assetIds) {
      final asset = await db.assetById(id);
      if (asset == null) continue;
      final endung = p.extension(asset.relativePath).toLowerCase();
      if (asset.type != 'VIDEO' && !rawImageExtensions.contains(endung)) {
        continue;
      }

      final datei = (await paths.bereit(asset.relativePath));
      if (!await datei.exists()) continue;
      final daten = await importService.readAufnahmedaten(datei);

      if (!daten.kamera.isEmpty && (asset.cameraModel ?? '').isEmpty) {
        await db.fuehreAus(KameraangabenSetzen(id, daten.kamera));
        await applyCameraPreset(
          id,
          cameraMake: daten.kamera.make,
          cameraModel: daten.kamera.model,
        );
      }
      final neu = daten.zeitpunkt;
      if (neu != null &&
          neu.difference(asset.fileCreatedAt).abs() >
              const Duration(minutes: 1)) {
        await _datumUmschreiben(asset, neu);
      }
    }
  }

  /// Legt Aufnahmen in den Ordner, der zu ihrem Datum gehört.
  ///
  /// Räumt auf, was entstand, solange ein von Hand gesetztes Datum die
  /// Datei liegen liess: An einer echten Bibliothek 1102 von 7988
  /// Aufnahmen, deren Ordner etwas anderes behauptet als ihre Zeile.
  ///
  /// **Das Datum wird dabei nicht angefasst.** Es gilt als richtig – es
  /// ist ja das, was jemand von Hand gesetzt hat. Falsch ist nur der Ort
  /// auf der Platte. Wer das Datum aus der Datei neu lesen will, nimmt die
  /// Datumskorrektur; die beiden Aufgaben tun ausdrücklich Verschiedenes.
  ///
  /// Ein Fehlschlag beim Verschieben hält den Lauf nicht auf: Die übrigen
  /// tausend sind davon unabhängig, und [_datumUmschreiben] lässt eine
  /// unverschiebbare Datei dort, wo sie liegt.
  Stream<ImportProgress> ordneAblageNeu() async* {
    _nurOhneServer();
    final betroffen = await db.assetsFuerAblageordnung();
    // Die liegengebliebenen Beipackzettel gehören zur selben Aufgabe: Sie
    // an ihren Platz zu legen ist das, was „Ablage ordnen" heisst. Sie
    // stehen VOR dem Lauf fest, damit die Gesamtzahl von Anfang an stimmt
    // – ein Fortschritt, der unterwegs wächst, ist keiner.
    final zettel = await verirrteBeipackzettel();
    final gesamt = betroffen.length + zettel.length;
    var done = 0;
    var verschoben = 0;
    yield ImportProgress(0, gesamt);
    for (final asset in betroffen) {
      try {
        await _datumUmschreiben(asset, asset.fileCreatedAt);
        verschoben++;
      } catch (e) {
        debugPrint('Ablage: ${asset.originalFileName} nicht umgelegt: $e');
      }
      done++;
      yield ImportProgress(done, gesamt, currentFile: asset.originalFileName);
    }
    var zettelVerschoben = 0;
    for (final z in zettel) {
      // Der Zettel eines soeben umgezogenen Fotos ist oben schon
      // mitgekommen; dann ist hier nichts mehr zu tun.
      final quelle = paths.absolute(z.von);
      if (await quelle.exists()) {
        try {
          await paths.absolute(z.nach).parent.create(recursive: true);
          await quelle.rename(paths.absolute(z.nach).path);
          zettelVerschoben++;
        } catch (e) {
          debugPrint('Beipackzettel ${z.von} nicht umgelegt: $e');
        }
      }
      done++;
      yield ImportProgress(done, gesamt, currentFile: p.basename(z.nach));
    }
    // Die Schlussmeldung: Was wirklich umgelegt wurde, Fotos und
    // Beipackzettel zusammen. Sie stand bisher nur im Entwicklerprotokoll
    // – aus dem Erstlauf-Bericht (A08): „Aufgabe lief ohne Fehlermeldung
    // durch, genannt wurde nichts."
    if (gesamt > 0) {
      yield ImportProgress(
        gesamt,
        gesamt,
        getan: verschoben + zettelVerschoben,
      );
    }
    debugPrint(
      'Ablage neu geordnet: $verschoben von ${betroffen.length}, '
      'Beipackzettel $zettelVerschoben von ${zettel.length}',
    );
    notifyListeners();
  }

  /// Was die Aufgabe „Ablage nach Datum ordnen" zu tun hat: falsch
  /// einsortierte Aufnahmen **und** liegengebliebene Beipackzettel. Beides
  /// in einer Zahl, weil ein Lauf beides erledigt.
  Future<int> zaehleAblageordnung() async =>
      await db.countAblageordnung() + (await verirrteBeipackzettel()).length;

  /// Setzt das Aufnahmedatum von Hand – und legt die Datei dorthin, wo sie
  /// nach dem neuen Datum hingehört.
  ///
  /// **Warum das nicht mehr direkt in die Datenbank geht.** Die beiden
  /// Wege, auf denen man ein Datum von Hand setzt (Info-Ansicht und
  /// Sammelbearbeitung), schrieben bis Fassung 2.5 nur die Spalte. Die
  /// Datei blieb in `originals/2007/01/` liegen, während die Datenbank
  /// 2013 behauptete. An der echten Bibliothek gemessen: bei **1102 von
  /// 7988 Aufnahmen** widersprachen sich Ablagepfad und Datum, davon 948
  /// aus einer einzigen Sammelbearbeitung.
  ///
  /// Sichtbar wird das nirgends in der App – sie geht immer über den in
  /// der Datenbank vermerkten Pfad. Es fällt dem auf die Füsse, der die
  /// Bibliothek im Dateimanager ansieht, ein Backup einspielt oder die
  /// Ordner als das liest, was sie zu sein behaupten. Ein Ablageschema,
  /// dem man nicht trauen kann, ist keines.
  Future<void> setzeAufnahmedatumVonHand(
    List<String> assetIds,
    DateTime neu,
  ) async {
    // Verbunden über den Befehl (#203): Die Bibliothek liegt auf dem
    // Server, und die Ablage dort bleibt, wo sie ist (siehe
    // [AppDatabase.setzeAufnahmedaten]).
    if (verbunden) {
      await db.fuehreAus(
        AufnahmedatenSetzen([
          for (final id in assetIds)
            (id: id, zeitpunkt: neu, geschaetzt: false),
        ]),
      );
      notifyListeners();
      return;
    }
    for (final id in assetIds) {
      final asset = await db.assetById(id);
      if (asset == null) continue;
      await _datumUmschreiben(asset, neu);
    }
    notifyListeners();
  }

  Future<void> _datumUmschreiben(AssetData asset, DateTime neu) =>
      AufnahmedatumDienst(db, paths).setze(asset, neu);

  /// Übernimmt Aufnahmedaten aus einer Prüfung – aus dem Dateinamen oder
  /// aus der Datei selbst – und legt die Datei dorthin, wo sie nach dem
  /// neuen Datum hingehört, wie [setzeAufnahmedatumVonHand].
  ///
  /// **Warum nicht nur der Befehl.** Die Übernahme schrieb bis hierher
  /// nur die Datenbank ([AufnahmedatenSetzen]); das Original blieb im
  /// Monatsordner des alten Datums, und „Ablage nach Datum ordnen“ zählte
  /// es danach als falsch abgelegt (IMP-115, IMP-119). Der Befehl läuft
  /// weiter mit: Er setzt die Marken „geschätzt“ und „geprüft“, und
  /// verbunden erledigt er alles – die Ablage am Server bleibt, wo sie ist.
  Future<void> uebernimmAufnahmedaten(
    List<({String id, DateTime zeitpunkt, bool geschaetzt})> daten,
  ) async {
    if (!verbunden) {
      for (final d in daten) {
        final asset = await db.assetById(d.id);
        if (asset == null) continue;
        await AufnahmedatumDienst(
          db,
          paths,
        ).setze(asset, d.zeitpunkt, geschaetzt: d.geschaetzt);
      }
    }
    await db.fuehreAus(AufnahmedatenSetzen(daten));
    notifyListeners();
  }

  /// Wie [uebernimmAufnahmedaten] für eine Schätzung des Jahres
  /// ([JahrSchaetzen]): Mitte des Jahres, weiter als geschätzt (IMP-124).
  Future<void> uebernimmGeschaetztesJahr(String id, int jahr) async {
    if (!verbunden) {
      final asset = await db.assetById(id);
      if (asset != null) {
        await AufnahmedatumDienst(
          db,
          paths,
        ).setze(asset, jahresmitte(jahr), geschaetzt: true);
      }
    }
    await db.fuehreAus(JahrSchaetzen(id, jahr));
    notifyListeners();
  }

  /// **Beipackzettel, die ihr Foto verloren haben.**
  ///
  /// Bis Fassung 2.6 nahm ein Umzug den `.xmp` nicht mit. An der echten
  /// Bibliothek blieben dadurch **1244 von 7370** an ihrem alten Platz
  /// zurück – 949 davon in `originals/00-1/11`, dem Ordner, den ein
  /// EXIF-Datum „0000:00:00" einmal erzeugte (`DateTime(0,0,0)` ist der
  /// 30. November des Jahres −1; der Jahresschutz in [exifDatumAusText]
  /// unterbindet das heute, die Dateien von damals blieben).
  ///
  /// Ein solcher Zettel ist kein toter Platzhalter: Er trägt Beschreibung,
  /// Schlagwörter, Bewertung, Personennamen und Ort im Klartext. Er wird
  /// beim Sperren nicht mitverschlüsselt, weil [dateienVon] den neuen Pfad
  /// nennt, und beim endgültigen Löschen nicht entfernt, aus demselben
  /// Grund.
  ///
  /// Erkannt wird er am Dateinamen: Der ist die Kennung der Aufnahme.
  /// Gibt es die Aufnahme, und liegt ihr Zettel nicht dort, wo sie liegt,
  /// gehört er dorthin verschoben. Gibt es die Aufnahme nicht mehr, bleibt
  /// er stehen – Löschen ist hier nicht die Aufgabe.
  ///
  /// Der Durchgang durch `originals/` kostet an 15 358 Dateien 9 ms warm
  /// und 70 ms kalt; billig genug, um daraus einen Zähler zu speisen.
  ///
  /// Verglichen wird mit `/`, wie die Pfade in der Datenbank stehen
  /// (#740): Unter Windows liefert [p.relative] `\`, der Sollpfad aus
  /// [StoragePaths.xmpSidecarPath] aber `/`. Bis 3.89 galt dort deshalb
  /// jeder Zettel als verirrt, und der Lauf benannte jeden auf sich selbst
  /// um. [pfadregeln] ist nur für Tests: die eines anderen Systems.
  Future<List<({String von, String nach})>> verirrteBeipackzettel({
    p.Context? pfadregeln,
  }) async {
    final k = pfadregeln ?? p.context;
    String alsBibliothekspfad(String x) => p.posix.joinAll(k.split(x));
    final wurzel = Directory(p.join(paths.root.path, 'originals'));
    if (!wurzel.existsSync()) return const [];
    final pfadJeKennung = await db.pfadeJeKennung();
    final gefunden = <({String von, String nach})>[];
    await for (final eintrag in wurzel.list(
      recursive: true,
      followLinks: false,
    )) {
      if (eintrag is! File) continue;
      final rel = alsBibliothekspfad(
        k.relative(eintrag.path, from: paths.root.path),
      );
      if (p.posix.extension(rel).toLowerCase() != '.xmp') continue;
      final aufnahme = pfadJeKennung[p.posix.basenameWithoutExtension(rel)];
      if (aufnahme == null) continue;
      final soll = alsBibliothekspfad(paths.xmpSidecarPath(aufnahme));
      if (soll != rel) gefunden.add((von: rel, nach: soll));
    }
    return gefunden;
  }

  /// Erkennt Text nachträglich für Fotos, die vor Einführung der OCR-Suche
  /// importiert wurden (siehe [_postProcessNewAsset], wo dasselbe seit
  /// diesem Feature automatisch bei jedem Import läuft).
  // -----------------------------------------------------------------------
  // Überwachter Ordner
  // -----------------------------------------------------------------------

  ReferenzAbgleich? _referenzAbgleich;
  ReferenzAbgleich? get referenzAbgleich {
    if (verbunden || paths.referenzen == null) return null;
    return _referenzAbgleich ??= ReferenzAbgleich(db, paths, importService);
  }

  Future<void> pruefeReferenzplaene() async {
    final dienst = referenzAbgleich;
    if (dienst == null) return;
    final vorher = dienst.plaene.values.toList();
    try {
      await dienst.pruefeFaellige();
      if (identical(_referenzAbgleich, dienst) &&
          !listEquals(vorher, dienst.plaene.values.toList())) {
        notifyListeners();
      }
    } on Object {
      /* Die letzte erfolgreiche Vorschau bleibt erhalten. */
    }
  }

  Timer? _ordnerTimer;
  bool _ordnerLaeuft = false;

  /// Überwachter Ordner – einmal beim Start und danach regelmässig, aus
  /// demselben Grund wie beim automatischen Backup: Es gibt keinen
  /// Hintergrunddienst, der das erledigen könnte.
  ///
  /// **Auch verbunden.** Bis hierher startete der Takt nur ohne Server;
  /// mit Server lief allein der Durchgang beim Einrichten, und später
  /// hineingelegte Fotos kamen erst nach dem nächsten Einrichten – während
  /// die Karte „Wird alle fünf Minuten geprüft“ sagte (IMP-103). Der
  /// Durchgang selbst lädt verbunden hoch (siehe [importFiles]) und zählt
  /// einen nicht erreichbaren Server nicht als Fehlversuch (#395).
  @visibleForTesting
  void richteOrdnertaktEin() {
    _ordnerTimer?.cancel();
    // Die Referenzpläne gibt es nur ohne Server; verbunden kehrt
    // [pruefeReferenzplaene] gleich zurück.
    unawaited(pruefeUeberwachtenOrdner());
    unawaited(pruefeReferenzplaene());
    _ordnerTimer = Timer.periodic(_ordnerIntervall, (_) {
      unawaited(pruefeUeberwachtenOrdner());
      unawaited(pruefeReferenzplaene());
    });
  }

  /// Ob der Takt des überwachten Ordners läuft – für Prüfstände.
  @visibleForTesting
  bool get ordnertaktLaeuft => _ordnerTimer?.isActive ?? false;

  /// Wie oft nachgesehen wird. Bewusst Abtastung statt echter
  /// Dateisystem-Ereignisse: Letzteres bräuchte eine weitere Abhängigkeit,
  /// und ein Ordner, in den eine Kamera entlädt, verträgt ein paar Minuten
  /// Verzögerung ohne Weiteres.
  static const _ordnerIntervall = Duration(minutes: 5);

  /// Wie lange eine Datei unverändert sein muss, damit sie schon beim
  /// ersten Hinsehen genommen wird. Was jünger ist, wartet einen Durchgang
  /// und kommt, wenn Grösse und Änderungszeit dann noch stimmen.
  static const _ordnerRuhe = Duration(minutes: 2);

  /// Was im überwachten Ordner zuletzt lag, mit Grösse und Änderungszeit,
  /// und ob es seither eingelesen ist (#252).
  ///
  /// **Über den Neustart hinaus (#424).** Bis hierher nur im Speicher: Nach
  /// jedem Start galt jede Datei als neu. Ohne Server las der Import einen
  /// Ordner mit 20 GB dann einmal ganz, verbunden gingen die 20 GB zum
  /// Server, nur damit der sie als Dubletten verwarf. Jetzt liest der erste
  /// Durchgang den Stand aus [_ordnerGesehenAblage].
  final _ordnerGesehen = <String, OrdnerEintrag>{};
  var _ordnerGesehenGeladen = false;

  /// Wo [_ordnerGesehen] liegt: im Datenordner, je Bibliothek unter ihrer
  /// Standortkennung. Ohne (in Prüfständen) bleibt der Stand im Speicher.
  OrdnerGesehenAblage? _ordnerGesehenAblage;
  @visibleForTesting
  set ordnerGesehenDatei(File datei) {
    _ordnerGesehenAblage = OrdnerGesehenAblage(datei);
    _ordnerGesehen.clear();
    _ordnerGesehenGeladen = false;
  }

  Future<void> _merkeOrdnerGesehen() async {
    try {
      await _ordnerGesehenAblage?.schreibe(_ordnerGesehen);
    } on Object catch (e) {
      debugPrint('Stand des überwachten Ordners nicht gespeichert: $e');
    }
  }

  /// So oft versucht der Ordner eine Datei, deren Import scheiterte, in
  /// den folgenden Durchgängen noch einmal (#390). Danach gilt sie als
  /// gesehen, bis sie sich ändert – eine kaputte Datei soll nicht jeden
  /// Durchgang ganz gelesen werden.
  static const _ordnerFehlversuche = 5;

  /// Sieht im überwachten Ordner nach neuen Dateien und importiert sie.
  ///
  /// Gefahrlos wiederholbar: Der Import erkennt bereits vorhandene Dateien
  /// an ihrer Prüfsumme und legt sie kein zweites Mal an.
  ///
  /// **Nur, was neu ist oder sich geändert hat (#252).** Bis 3.49.7 ging
  /// jeder Durchgang mit jeder Datei durch den Import, und der rechnet die
  /// Prüfsumme über die ganze Datei, bevor er die Dublette erkennt: Ein
  /// Ordner mit 20 GB wurde alle fünf Minuten vollständig gelesen.
  ///
  /// **Nichts Halbfertiges.** Eine Datei, die gerade hineinkopiert wird,
  /// kam mit dem an, was bis dahin da war, und beim nächsten Durchgang die
  /// vollständige als zweite Aufnahme. Jetzt nimmt der Ordner nur, was seit
  /// [_ordnerRuhe] unverändert ist oder über zwei Durchgänge gleich blieb.
  ///
  /// Die Dateien bleiben, wo sie sind. Sie zu verschieben oder zu löschen
  /// wäre ein Eingriff in fremde Ordner, den ein Programm ungefragt nicht
  /// tun sollte – auch wenn andere Programme das so halten.
  Future<int> pruefeUeberwachtenOrdner() async {
    if (_ordnerLaeuft) return 0;
    final eintrag = await db.ueberwachterOrdner();
    if (eintrag == null) return 0;

    _ordnerLaeuft = true;
    try {
      if (!_ordnerGesehenGeladen) {
        final ablage = _ordnerGesehenAblage;
        if (ablage != null) {
          _ordnerGesehen
            ..clear()
            ..addAll(await ablage.lies());
        }
        _ordnerGesehenGeladen = true;
      }
      // Unter macOS erlischt der Zugriff auf einen fremden Ordner bei jedem
      // Programmstart und muss aus dem gespeicherten Merkmal wiederhergestellt
      // werden (siehe FolderAccess).
      final zugriff = FolderAccess.forCurrentPlatform();
      var pfad = await zugriff.resolveRoot(
        path: eintrag.pfad,
        token: eintrag.token,
      );
      // Ohne Merkmal liefert die macOS-Umsetzung grundsätzlich null – das
      // ist für Ordner ausserhalb des Programmbereichs richtig, schliesst
      // aber auch solche aus, die ohnehin gelesen werden dürfen (innerhalb
      // des eigenen Bereichs, und unter Linux/Windows generell). Deshalb
      // ein Rückfall auf den blossen Pfad: Fehlt der Zugriff tatsächlich,
      // scheitert das Auflisten gleich darauf und wird unten aufgefangen.
      pfad ??= Directory(eintrag.pfad).existsSync() ? eintrag.pfad : null;
      if (pfad == null) {
        debugPrint('Überwachter Ordner nicht erreichbar: ${eintrag.pfad}');
        return 0;
      }

      final dateien = await importService.collectSupportedFilesInFolder(pfad);
      final jetzt = DateTime.now();
      final faellig = <String>[];
      var veraendert = false;
      for (final d in dateien) {
        final FileStat st;
        try {
          st = await File(d).stat();
        } on FileSystemException {
          continue;
        }
        final vorher = _ordnerGesehen[d];
        final gleich =
            vorher != null &&
            vorher.groesse == st.size &&
            vorher.geaendert == st.modified;
        if (gleich && vorher.eingelesen) continue;
        if (!gleich) veraendert = true;
        _ordnerGesehen[d] = (
          groesse: st.size,
          geaendert: st.modified,
          eingelesen: false,
          fehlversuche: gleich ? vorher.fehlversuche : 0,
        );
        if (gleich || jetzt.difference(st.modified) >= _ordnerRuhe) {
          faellig.add(d);
        }
      }
      // Verschwundenes vergessen – auch alles aus einem früheren Ordner.
      final da = dateien.toSet();
      final vorherZahl = _ordnerGesehen.length;
      _ordnerGesehen.removeWhere((d, _) => !da.contains(d));
      if (_ordnerGesehen.length != vorherZahl) veraendert = true;
      if (faellig.isEmpty) {
        if (veraendert) await _merkeOrdnerGesehen();
        return 0;
      }

      var neue = 0;
      final gescheitert = <String>{};
      final spaeter = <String>{};
      await for (final p in importFiles(faellig)) {
        if (p.assetId != null) neue++;
        if (p.gescheitert && p.pfad != null) {
          // Server nicht erreichbar oder überlastet: Das liegt nicht an der
          // Datei und zählt nicht als Fehlversuch (#395). Sonst galten
          // nach fünf Durchgängen ohne Server alle neuen Dateien als
          // gesehen und kamen erst nach dem nächsten Start.
          final grund = p.grund;
          (grund != null && TusHochladen.voruebergehend(grund)
                  ? spaeter
                  : gescheitert)
              .add(p.pfad!);
        }
      }
      // Erst nach dem ganzen Lauf: Bricht er ab, kommt alles noch einmal.
      // Eingelesen ist, was hereinkam oder schon da war. Was scheiterte –
      // oft nur vorübergehend: Platz, Rechte, eine Ablage im Netz –, kommt
      // im nächsten Durchgang wieder, bis zu [_ordnerFehlversuche] Mal
      // (#390). Bis 3.67.2 galt es gleich als gesehen und blieb bis zum
      // nächsten Start draussen.
      for (final d in faellig) {
        final e = _ordnerGesehen[d];
        if (e == null || spaeter.contains(d)) continue;
        final fehl = gescheitert.contains(d) ? e.fehlversuche + 1 : 0;
        _ordnerGesehen[d] = (
          groesse: e.groesse,
          geaendert: e.geaendert,
          eingelesen: fehl == 0 || fehl >= _ordnerFehlversuche,
          fehlversuche: fehl,
        );
      }
      await _merkeOrdnerGesehen();
      return neue;
    } catch (e) {
      debugPrint('Überwachter Ordner konnte nicht geprüft werden: $e');
      return 0;
    } finally {
      _ordnerLaeuft = false;
    }
  }

  // -----------------------------------------------------------------------
  // Entwicklungseinstellungen übertragen
  // -----------------------------------------------------------------------

  /// Zuletzt kopierte Entwicklungseinstellungen – Zwischenablage nach dem
  /// Vorbild von Lightrooms "Einstellungen kopieren/einfügen". Bewusst nur
  /// im Speicher: Sie soll wie eine Zwischenablage wirken und nicht über
  /// einen Programmstart hinaus überraschen.
  /// Die Zwischenablage für „Angaben übertragen“ (#511): Bewertung,
  /// Farbe, Favorit, Schlagwörter, Beschreibung, Datum und Ort eines
  /// Fotos. Wie die Entwicklung nur für diese Sitzung.
  KopierteAngaben? _kopierteAngaben;
  KopierteAngaben? get kopierteAngaben => _kopierteAngaben;

  Future<bool> kopiereAngabenVon(String assetId) async {
    final angaben = await KopierteAngaben.von(db, assetId);
    if (angaben == null) return false;
    _kopierteAngaben = angaben;
    notifyListeners();
    return true;
  }

  DevelopSettingsData? _kopierteEntwicklung;
  DevelopSettingsData? get kopierteEntwicklung => _kopierteEntwicklung;
  bool get hatKopierteEntwicklung => _kopierteEntwicklung != null;

  /// Die automatischen Masken der kopierten Entwicklung (#542) – Art,
  /// Name und Regler. Beim Einsetzen und Übertragen wird jede auf dem
  /// Zielfoto neu gesucht.
  List<Automaskenvorgabe> _kopierteAutomasken = const [];
  List<Automaskenvorgabe> get kopierteAutomasken => _kopierteAutomasken;

  /// Legt die GESPEICHERTEN Einstellungen eines Fotos in die
  /// Zwischenablage. Gibt `false` zurück, wenn das Foto gar nicht
  /// entwickelt wurde. Für Aufrufer ausserhalb des Entwickeln-Bildschirms,
  /// die nur eine Foto-Kennung haben.
  Future<bool> kopiereEntwicklungVon(String assetId) async {
    final s = await db.developSettingsForAsset(assetId);
    if (s == null) return false;
    _kopierteEntwicklung = s;
    _kopierteAutomasken = await automaskenvorgabenVon(db, assetId);
    notifyListeners();
    return true;
  }

  /// Legt einen beliebigen Satz Werte in die Zwischenablage – gedacht für
  /// den Entwickeln-Bildschirm, der den AKTUELLEN Reglerstand kopiert.
  ///
  /// Die erste Fassung kopierte dort nur, was schon gespeichert war. Das
  /// klang vorsichtig ("übertragen wird, was das Foto auch zeigt"), führte
  /// aber in eine Sackgasse: Speichern schliesst den Bildschirm, man kam
  /// also nach dem Einstellen gar nicht mehr zum Kopieren
  /// (Fehlerbericht). Wer Werte kopiert, will sie weitergeben – ob er sie
  /// für dieses Foto auch behält, ist eine andere Entscheidung.
  void setzeKopierteEntwicklung(
    DevelopSettingsData werte, {
    List<Automaskenvorgabe> automasken = const [],
  }) {
    _kopierteEntwicklung = werte;
    _kopierteAutomasken = List.unmodifiable(automasken);
    notifyListeners();
  }

  void leereEntwicklungsZwischenablage() {
    _kopierteEntwicklung = null;
    _kopierteAutomasken = const [];
    notifyListeners();
  }

  /// Baut aus einem gespeicherten Reglerstand einen übertragbaren Satz.
  ///
  /// Klarheit, Vignette und Farbtabelle wandern mit. Bis 1.9.5 taten sie
  /// das nicht – ein kopierter „Look" liess ausgerechnet das weg, was ihn
  /// ausmacht, und niemand sah, dass etwas fehlte. Die Regler kommen aus
  /// [reglerAusEinstellungen], derselben Stelle wie beim Neu-Rendern.
  Future<Entwicklungswerte> _werteAus(
    DevelopSettingsData d, {
    String? quellAssetId,
    List<Automaskenvorgabe> automasken = const [],
  }) async => Entwicklungswerte(
    regler: reglerAusEinstellungen(
      d,
      lut: await ladeFarbtabelle(paths, d.lutPath),
    ),
    lutPath: farbtabellenpfad(d.lutPath),
    toneCurveJson: d.toneCurveJson,
    colorMixerJson: d.colorMixerJson,
    quellAssetId: quellAssetId,
    automasken: automasken,
  );

  Future<Entwicklungswerte?> _ausZwischenablage() async {
    final q = _kopierteEntwicklung;
    if (q == null) return null;
    return _werteAus(
      q,
      quellAssetId: q.assetId,
      automasken: _kopierteAutomasken,
    );
  }

  /// Dasselbe aus einer benannten Vorgabe. Ohne Quellfoto – eine Vorgabe
  /// gehört zu keinem. Ihre automatischen Masken (#542) kommen mit.
  Future<Entwicklungswerte> werteAusVorgabe(DevelopPresetData v) => _werteAus(
    automasken: Automaskenvorgabe.listeAus(v.automaskenJson),
    DevelopSettingsData(
      // Der Bezeichner wird nie benutzt: [quellAssetId] bleibt null,
      // also überspringt die Übertragung kein Foto.
      assetId: '',
      exposure: v.exposure,
      temperature: v.temperature,
      tint: v.tint,
      contrast: v.contrast,
      shadows: v.shadows,
      highlights: v.highlights,
      sharpness: v.sharpness,
      noiseReduction: v.noiseReduction,
      lensCorrectionEnabled: v.lensCorrectionEnabled,
      clarity: v.clarity,
      vignette: v.vignette,
      dehaze: v.dehaze,
      structure: v.structure,
      grain: v.grain,
      defringePurple: v.defringePurple,
      defringeGreen: v.defringeGreen,
      lensDistortion: v.lensDistortion,
      lensVignetting: v.lensVignetting,
      lensTcaRed: v.lensTcaRed,
      lensTcaBlue: v.lensTcaBlue,
      lutPath: v.lutPath,
      lutStrength: v.lutStrength,
      toneCurveJson: v.toneCurveJson,
      colorMixerJson: v.colorMixerJson,
      updatedAt: v.erstelltAm,
    ),
  );

  /// Überträgt die kopierten Einstellungen auf [zielIds] und rendert jedes
  /// Zielfoto dabei neu – ohne das Rendern bliebe die Änderung unsichtbar,
  /// weil die Anzeige aus der entwickelten Datei kommt und nicht aus den
  /// Reglerwerten.
  ///
  /// Gezeichnete Masken werden bewusst NICHT mitübertragen: Sie
  /// umschliessen einen Ort im Quellbild und hätten im Zielbild keine
  /// Entsprechung – eine Maske um den Kopf auf Foto A liegt auf Foto B
  /// irgendwo im Nichts. **Automatische Masken (#542) dagegen schon:** Sie
  /// wissen, was sie umschliessen (Himmel, Motiv …), und werden auf jedem
  /// Zielfoto neu gesucht ([findeAutomasken]); eine vorhandene derselben
  /// Art wird dabei ersetzt. Gerendert wird mit allen Masken des Zielfotos
  /// – bis hierher fielen seine eigenen dabei weg.
  ///
  /// Der bisherige Stand jedes Zielfotos wandert über [saveDevelopResult]
  /// in dessen Verlauf; ein versehentlicher Übertrag lässt sich also je
  /// Foto im Entwickeln-Bildschirm wieder zurückholen.
  Stream<ImportProgress> uebertrageEntwicklung(
    List<String> zielIds, {
    Entwicklungswerte? vorgabe,
  }) async* {
    // Ohne [vorgabe] gilt die Zwischenablage. Beides läuft ab hier durch
    // denselben Code – eine zweite Fassung des Übertragungswegs vergässe
    // beim nächsten neuen Regler etwas, ohne dass es auffiele.
    final quelle = vorgabe ?? await _ausZwischenablage();
    if (quelle == null) {
      yield ImportProgress(0, 0);
      return;
    }

    // Gesperrte Fotos und Videos scheiden aus: Bei gesperrten läge das
    // Original verschlüsselt vor, Videos kennen keine Entwicklung.
    final ziele = <AssetData>[];
    for (final id in zielIds) {
      final a = await db.assetById(id);
      if (a == null || a.isLocked || a.type != 'IMAGE') continue;
      if (a.id == quelle.quellAssetId) continue;
      ziele.add(a);
    }

    final werte = quelle.regler;

    // Die Farbtabelle gehört zum Look (#739). Fehlt sie hier, rechnete
    // jedes Ziel ohne sie, bekäme aber ihren Pfad – und das JPEG für alle
    // Geräte wiche von den Einstellungen ab. Dann geht keines und wird als
    // nicht übertragen gemeldet. Liegt sie hier, geht sie vorher zum
    // Server, eine von vor 3.90 unter ihrem eindeutigen Namen.
    var lutPfad = quelle.lutPath;
    Object? ohneTabelle;
    if (lutPfad != null) {
      if (werte.lut == null) {
        ohneTabelle = FarbtabelleFehlt(lutPfad);
      } else {
        try {
          lutPfad = await farbtabelleAblegen(paths, lutPfad);
        } catch (e) {
          ohneTabelle = e;
        }
      }
    }

    var done = 0;
    var getan = 0;
    yield ImportProgress(0, ziele.length);
    for (final asset in ziele) {
      Object? grund;
      var funde = const <Automaskenfund>[];
      try {
        if (ohneTabelle != null) throw ohneTabelle;
        final original = await paths.bereit(asset.relativePath);
        funde = await _findeAutomasken(asset, quelle.automasken);
        final bytes = await NativeImageConverter.developImage(
          original,
          adjustments: werte,
          masks: await maskenebenenMit(db, paths, asset, funde),
          maxDimension: 4096,
          quality: 0.92,
        );
        if (bytes == null) {
          throw Exception('Bild konnte nicht gerendert werden.');
        }

        await legeEntwicklungAb(
          db: db,
          paths: paths,
          assetId: asset.id,
          jpeg: bytes,
          einstellungen: DevelopSettingsCompanion.insert(
            assetId: asset.id,
            cropJson: Value(werte.zuschnitt.json),
            exposure: Value(werte.exposure),
            temperature: Value(werte.temperature),
            tint: Value(werte.tint),
            contrast: Value(werte.contrast),
            shadows: Value(werte.shadows),
            highlights: Value(werte.highlights),
            sharpness: Value(werte.sharpness),
            noiseReduction: Value(werte.noiseReduction),
            lensCorrectionEnabled: Value(werte.lensCorrectionEnabled),
            clarity: Value(werte.clarity),
            vignette: Value(werte.vignette),
            dehaze: Value(werte.dehaze),
            structure: Value(werte.structure),
            grain: Value(werte.grain),
            defringePurple: Value(werte.defringePurple),
            defringeGreen: Value(werte.defringeGreen),
            lensDistortion: Value(werte.lensDistortion),
            lensVignetting: Value(werte.lensVignetting),
            lensTcaRed: Value(werte.lensTcaRed),
            lensTcaBlue: Value(werte.lensTcaBlue),
            lutPath: Value(lutPfad),
            lutStrength: Value(werte.lutStrength),
            toneCurveJson: Value(quelle.toneCurveJson),
            colorMixerJson: Value(quelle.colorMixerJson),
            updatedAt: DateTime.now(),
          ),
        );
        await uebernimmAutomasken(
          db: db,
          paths: paths,
          asset: asset,
          funde: funde,
        );
        funde = const [];
        getan++;
      } on AufnahmeNichtAblegbar {
        // Inzwischen gesperrt oder gelöscht (#430): fällt heraus wie die,
        // die es schon zu Beginn waren.
      } catch (e) {
        // Gemeldet, nicht nur protokolliert (BEA-058): Ohne das zählte
        // ein Foto ohne Original als erledigt, und niemand erfuhr davon.
        grund = e;
      } finally {
        // Gefunden, aber nicht übernommen: Die Dateien gehören zu nichts.
        for (final f in funde) {
          try {
            final datei = paths.absolute(f.pfad);
            if (await datei.exists()) await datei.delete();
          } catch (_) {}
        }
      }
      done++;
      yield ImportProgress(
        done,
        ziele.length,
        currentFile: asset.originalFileName,
        gescheitert: grund != null,
        grund: grund,
        getan: done == ziele.length ? getan : null,
      );
    }
  }

  /// Ersetzt im Prüfstand das Segmentierungsmodell der automatischen
  /// Masken.
  @visibleForTesting
  Segmentierer? automaskenErsatz;

  /// Sucht die automatischen Masken [vorgaben] auf [asset] (#542) – mit
  /// dem Segmentierungsmodell nur, wenn eine es braucht und es installiert
  /// ist; ohne findet sich nur der Himmel.
  Future<List<Automaskenfund>> _findeAutomasken(
    AssetData asset,
    List<Automaskenvorgabe> vorgaben,
  ) async {
    if (vorgaben.isEmpty) return const [];
    Future<List<Automaskenfund>> suche(Segmentierer? s) => findeAutomasken(
      db: db,
      paths: paths,
      asset: asset,
      vorgaben: vorgaben,
      segmentierer: s,
    );
    if (automaskenErsatz case final ersatz?) return suche(ersatz);
    final halter = segmentationHalter;
    if (!vorgaben.any((v) => v.art.brauchtModell) || !halter.installiert) {
      return suche(null);
    }
    return await halter.mit((sam) => suche(SamSegmentierer(sam))) ?? const [];
  }

  /// Siehe [Auswertungen.backfillOcrText].
  Stream<ImportProgress> backfillOcrText({bool alle = false}) =>
      auswertungen.backfillOcrText(alle: alle);

  /// Siehe [Auswertungen.backfillCaptions].
  Stream<ImportProgress> backfillCaptions({bool alle = false}) =>
      auswertungen.backfillCaptions(alle: alle);

  static const transkriptHoechstensSekunden =
      Auswertungen.transkriptHoechstensSekunden;

  /// Siehe [Auswertungen.transkribiereVideos].
  Stream<ImportProgress> transkribiereVideos({bool alle = false}) =>
      auswertungen.transkribiereVideos(alle: alle);

  /// Siehe [Auswertungen.uebersetzeBildbeschreibungen].
  Stream<ImportProgress> uebersetzeBildbeschreibungen({bool alle = false}) =>
      auswertungen.uebersetzeBildbeschreibungen(alle: alle);

  /// Siehe [Auswertungen.backfillBlurScores].
  Stream<ImportProgress> backfillBlurScores() =>
      auswertungen.backfillBlurScores();

  /// Siehe [Auswertungen.backfillGesichtsschaerfe].
  Stream<ImportProgress> backfillGesichtsschaerfe() =>
      auswertungen.backfillGesichtsschaerfe();

  /// Schreibt für jedes Asset in der Bibliothek eine `.xmp`-Sidecar-Datei
  /// neben das Original (Interoperabilität mit Lightroom/darktable/digiKam,
  /// siehe xmp_writer.dart) – läuft absichtlich immer über ALLE Assets neu
  /// (kein "bereits geschrieben"-Tracking wie bei OCR/Unschärfe): das
  /// Schreiben ist günstig und idempotent, und so bleiben Sidecars nach
  /// nachträglichen Metadaten-Änderungen (Tag/Bewertung/Beschreibung) bei
  /// erneutem Lauf konsistent. Gesperrte Assets werden ausgeschlossen (siehe
  /// AppDatabase.assetsForXmpExport).
  /// Legt [jpeg] als neue Fassung über [asset]; das Original bleibt als
  /// Variante dahinter (#248).
  ///
  /// Mit Server tauscht der Server die Datei (#302): Die Kopie hier darf das
  /// nicht (#250), und das Original liegt ja dort. Es ist derselbe Weg wie
  /// bei einer Bearbeitung vom Telefon.
  Future<void> speichereNeueFassung(AssetData asset, Uint8List jpeg) async {
    final a = abgleich;
    if (!verbunden || a == null) {
      await speichereBearbeitung(
        db: db,
        paths: paths,
        asset: asset,
        jpeg: jpeg,
        importe: importService,
      );
      return;
    }
    final ordner = await Directory.systemTemp.createTemp('pv_fassung_');
    try {
      final datei = File(
        p.join(
          ordner.path,
          p.setExtension(p.basename(asset.originalFileName), '.jpg'),
        ),
      );
      await datei.writeAsBytes(jpeg, flush: true);
      final kopf = await TusHochladen(a.verbindung)
          .lade(datei, 'api/v1/hochladen', {
            'filename': p.basename(datei.path),
            'bearbeitungVon': asset.checksum,
            'geaendert': '${DateTime.now().millisecondsSinceEpoch}',
          });
      if (kopf['pv-ausgang'] == 'failed') {
        throw StateError(Uri.decodeComponent(kopf['pv-fehler'] ?? ''));
      }
      await a.empfange();
    } finally {
      await ordner.delete(recursive: true);
    }
  }

  /// Lag neben dem Foto eine darktable-Bearbeitung, soll der Server sie
  /// rendern (#351). Ein Zusatz: Scheitert es, ist das Foto trotzdem da.
  Future<void> _darktableBeilageHochladen(String pfad, String aufnahme) async {
    try {
      final beilage = neuesteXmpBeilage([
        File(p.setExtension(pfad, '.xmp')),
        File('$pfad.xmp'),
      ]);
      if (beilage == null || !await darktableAmServer()) return;
      await entwickleAmServer(aufnahme, beilage);
    } on Object catch (e) {
      debugPrint('darktable-Bearbeitung von $pfad nicht übergeben: $e');
    }
  }

  /// Ob der verbundene Server darktable-Bearbeitungen rendern kann (#351).
  Future<bool> darktableAmServer() async {
    final a = abgleich;
    if (!verbunden || a == null) return false;
    try {
      final z = await a.verbindung.hole('api/v1/zustand');
      return (z['funktionen'] as Map?)?['darktable'] == 1;
    } on Object {
      return false;
    }
  }

  /// Nimmt [gesichtIds] ihre Person (#652): als ein [ZuordnungenLoesen],
  /// wo das geht, sonst je Gesicht ein [ZuordnungLoesen].
  ///
  /// Den Sammelbefehl kennt nicht jeder Server. Ein älterer lehnte ihn
  /// ab, und die Vorwegnahme würde zum Abgleichsfall. Ohne Server wendet
  /// diese Bibliothek ihn selbst an. Ist der Server gerade nicht zu
  /// erreichen, gehen die Einzelbefehle in die Warteschlange – die
  /// versteht jeder.
  Future<void> zuordnungenLoesen(List<String> gesichtIds) async {
    if (gesichtIds.isEmpty) return;
    if (db.umleitung == null || await serverKennt('zuordnungenLoesen')) {
      await db.fuehreAus(ZuordnungenLoesen(gesichtIds));
      return;
    }
    for (final id in gesichtIds) {
      await db.fuehreAus(ZuordnungLoesen(id));
    }
  }

  /// Ob der verbundene Server [funktion] in seinem Zustand meldet –
  /// `false`, wenn er es nicht tut oder nicht zu fragen ist. Auch für die
  /// Oberfläche, etwa `jahresrueckblick` für die Jahrescollage (#687).
  Future<bool> serverKennt(String funktion) async {
    final a = abgleich;
    if (a == null) return false;
    try {
      final z = await a.verbindung.hole('api/v1/zustand');
      return ((z['funktionen'] as Map?)?[funktion] as int? ?? 0) >= 1;
    } on Object {
      return false;
    }
  }

  /// Übergibt die Bearbeitung in [beilage] an den Server (#351). `false`,
  /// wenn sie keine darktable-Bearbeitung enthält.
  Future<bool> entwickleAmServer(String assetId, File beilage) async {
    final a = abgleich;
    if (a == null) return false;
    final bytes = await beilage.readAsBytes();
    if (!utf8
        .decode(bytes, allowMalformed: true)
        .contains('darktable:history')) {
      return false;
    }
    final r = await a.verbindung.anfrage(
      'PUT',
      'api/v1/darktable/$assetId',
      kopf: {'content-type': 'application/rdf+xml'},
      inhalt: bytes,
    );
    if (r.statusCode != 202) throw Serverfehler(r.statusCode, r.body);
    return true;
  }

  /// Wartet, bis der Server mit [assetId] fertig ist; `true` bei Erfolg.
  Future<bool> warteAufServerEntwicklung(
    String assetId, {
    Duration abstand = const Duration(seconds: 5),
    int versuche = 120,
  }) async {
    final a = abgleich;
    if (a == null) return false;
    for (var i = 0; i < versuche; i++) {
      await Future<void>.delayed(abstand);
      final String stand;
      try {
        stand =
            '${(await a.verbindung.hole('api/v1/darktable/$assetId'))['stand']}';
      } on Object {
        continue;
      }
      if (stand == 'laeuft') continue;
      await a.empfange();
      return stand == 'fertig';
    }
    return false;
  }

  /// Legt [jpeg] aus darktable über [asset] (#347). Sterne und Farbmarke
  /// aus der [beilage], wenn sie dort geändert wurden.
  Future<void> uebernimmAusDarktable(
    AssetData asset,
    File jpeg,
    File beilage,
  ) async {
    await speichereNeueFassung(asset, await jpeg.readAsBytes());
    final f = parseXmpFile(beilage);
    if (f == null) return;
    if (f.rating case final r? when r != asset.rating) {
      await db.fuehreAus(BewertungSetzen([asset.id], r));
    }
    if (f.colorLabel case final c? when c != asset.colorLabel) {
      await db.fuehreAus(FarbmarkeSetzen([asset.id], c));
    }
  }

  /// Schreibt die Beilagen aller Fotos neben die Originale. [ordnerWaehlen]
  /// fragt stattdessen nach einem Ordner: Mit Server liegen die Originale
  /// nicht hier (#346). Dort heissen sie wie das Foto.
  ///
  /// Eine vorhandene fremde Beilage – darktable legt unter
  /// `IMG_1234.CR3.xmp` seine Bearbeitung ab, Lightroom die aus Camera Raw –
  /// wird nicht ersetzt: Photo Vault mischt seine Angaben ein und lässt
  /// alles andere stehen; eine, die sich nicht sicher lesen lässt, bleibt
  /// unangetastet (#532, siehe [schreibeXmpBeilage]). Vorher ersetzte jeder
  /// Lauf sie ganz, und die Bearbeitung war endgültig fort.
  ///
  /// Tragen zwei Fotos im Ordner denselben Namen (Kameras zählen nach 9999
  /// von vorn), bekommt das zweite einen eigenen wie beim Export
  /// (`IMG_0001 (1).xmp`) – vorher fiel seine Beilage still weg. Neben den
  /// Originalen kann das nur bei zwei verwiesenen Dateien desselben Ordners
  /// geschehen (`IMG.CR3` und `IMG.JPG` teilen sich `IMG.xmp`); dort bleibt
  /// es bei der ersten, statt neben die Dateien des Nutzers eine fremd
  /// benannte zu legen.
  ///
  /// Die letzte Meldung nennt in [ImportProgress.getan], wie viele Beilagen
  /// stimmen; der Rest ist übersprungen.
  Stream<ImportProgress> writeXmpSidecars({
    bool wieDarktable = false,
    Future<String?> Function()? ordnerWaehlen,
  }) async* {
    // Neben die Originale geht nur ohne Server; in einen Ordner immer.
    if (ordnerWaehlen == null) _nurOhneServer();
    final ordner = await ordnerWaehlen?.call();
    if (ordnerWaehlen != null && ordner == null) return;
    final vergeben = <String>{};
    final assets = await db.assetsForXmpExport();
    final tagsByAssetId = await db.allTagNamesByAssetId();
    // Eine Abfrage für alle, nicht eine je Foto – siehe
    // [AppDatabase.alleGesichtsregionen].
    final gesichterByAssetId = await db.alleGesichtsregionen();
    String beilage(String quelle) => wieDarktable
        ? paths.xmpSidecarPathDarktable(quelle)
        : paths.xmpSidecarPath(quelle);
    var done = 0;
    var stimmen = 0;
    yield ImportProgress(0, assets.length);
    for (final asset in assets) {
      final xmp = buildXmpPacket(
        asset,
        tagsByAssetId[asset.id] ?? const [],
        gesichter: gesichterByAssetId[asset.id] ?? const [],
      );
      File? ziel;
      if (ordner == null) {
        final name = beilage(asset.relativePath);
        if (vergeben.add(paths.absolute(name).path.toLowerCase())) {
          ziel = paths.absolute(name);
        }
      } else {
        final foto = p.basename(asset.originalFileName);
        for (var i = 0; ziel == null; i++) {
          final name = beilage(
            p.join(
              ordner,
              i == 0
                  ? foto
                  : '${p.basenameWithoutExtension(foto)} ($i)'
                        '${p.extension(foto)}',
            ),
          );
          if (vergeben.add(name.toLowerCase())) ziel = File(name);
        }
      }
      if (ziel != null &&
          await schreibeXmpBeilage(ziel, xmp) !=
              Beilagenausgang.uebersprungen) {
        stimmen++;
      }
      done++;
      yield ImportProgress(
        done,
        assets.length,
        currentFile: asset.originalFileName,
        getan: done == assets.length ? stimmen : null,
      );
    }
  }

  /// Setzt den Speicherort zurück auf den Standard-App-Support-Ordner.
  /// Schließt dafür die aktuelle Datenbankverbindung – die App muss danach
  /// neu gestartet werden, damit sie den Standardordner wieder lädt (siehe
  /// [LibraryLocation] für die Details zur Sandbox-Zugriffsproblematik).
  Future<void> resetLibraryLocation({
    ValueChanged<BibliotheksVerschiebefortschritt>? onProgress,
  }) async {
    // Vor dem Schliessen: Sonst stünde die App ohne Datenbank da.
    final hindernis = await LibraryLocation.hindernisBeimZuruecksetzen();
    if (hindernis != null) throw VerschiebenVerhindert(hindernis);
    // Liegt die Bibliothek schon im Standardordner, gibt es nichts zu
    // verschieben – und keinen Grund, die Datenbank zu schliessen (GRU-104).
    if (!await LibraryLocation.isCustom) return;
    await schliesseDatenbank();
    await LibraryLocation.resetToDefault(onProgress: onProgress);
  }

  /// Löscht die GESAMTE Bibliothek unwiderruflich: die Datenbank (Fotos-
  /// Metadaten, Alben, Personen, Tags, Orte, Favoriten, gesperrter Ordner,
  /// Papierkorb, gespeicherte Suchen, Backup-/Trash-Einstellungen, …) sowie
  /// alle Mediendateien (Originale, Thumbnails, Vorschauen, Gesichts-Crops,
  /// physischer Papierkorb). Heruntergeladene KI-Modelle und Geodaten (siehe
  /// [_modelsDir]/`geoDataDir` in [initialize]) bleiben bewusst erhalten –
  /// sie enthalten keine persönlichen Daten und müssten sonst erneut
  /// heruntergeladen werden. Ein abweichender Speicherort (siehe
  /// [LibraryLocation]) bleibt als Einstellung ebenfalls bestehen, nur dessen
  /// Inhalt wird geleert. Schließt dafür die aktuelle Datenbankverbindung –
  /// die App muss danach neu gestartet werden (siehe SettingsScreen).
  Future<void> eraseLibraryCompletely() async {
    await schliesseDatenbank();
    final root = await LibraryLocation.currentRoot();
    await eraseLibraryDataAt(root);
  }

  /// Die neueste Kopie vor dem Umstufen (#789): ihre Stufe und wann sie
  /// entstand; `null`, wenn es keine gibt.
  ///
  /// Auch `null` in einer mit dem Server verbundenen Bibliothek: Deren
  /// Stand kommt vom Server („Datenbank zurücksetzen“ lädt ihn neu), und
  /// eine alte Kopie hier passte nicht mehr zu dem, was der Abgleich schon
  /// weiss.
  Future<({int stufe, DateTime angelegt})?> vorigeFassung() async {
    if (verbunden) return null;
    final root = await LibraryLocation.currentRoot();
    final k = Umstufungskopie.vorhandene(
      File(p.join(root.path, 'library.sqlite')),
    ).firstOrNull;
    if (k == null) return null;
    return (stufe: k.stufe, angelegt: await k.datei.lastModified());
  }

  /// Setzt die Bibliothek auf [vorigeFassung] zurück
  /// ([Umstufungskopie.stelleWiederHer]). Wie [eraseLibraryCompletely] ist
  /// die Datenbank danach geschlossen; die App muss neu starten.
  Future<void> stelleVorigeFassungWiederHer() async {
    if (verbunden) throw StateError('pv_verbunden');
    final root = await LibraryLocation.currentRoot();
    await schliesseDatenbank();
    await Umstufungskopie.stelleWiederHer(
      File(p.join(root.path, 'library.sqlite')),
    );
  }

  /// „Datenbank zurücksetzen“ in einer verbundenen Bibliothek (GRU-145):
  /// leert nur die Kopie hier und baut sie aus einem frischen Abzug des
  /// Servers neu auf. Verbindung und Anmeldung bleiben, auf dem Server
  /// wird nichts gelöscht (siehe [ladeKopieNeu] in kopie_neu_laden.dart).
  ///
  /// Vorher lief hier dasselbe wie ohne Server: Datenbank und Ablage weg,
  /// `verbindung.json` blieb – nach dem Neustart war die leere Bibliothek
  /// weiter verbunden, ohne je einen Abzug bekommen zu haben.
  ///
  /// Wie [eraseLibraryCompletely] ist die Datenbank danach geschlossen;
  /// die App muss neu starten. Ist der Server nicht erreichbar, scheitert
  /// es, bevor etwas gelöscht ist.
  Future<void> ladeKopieVomServerNeu() async {
    final v = verbindung;
    if (v == null) throw StateError('pv_nicht_verbunden');
    final root = await LibraryLocation.currentRoot();
    final s = Serververbindung(v.server, v.token);
    try {
      await ladeKopieNeu(
        root,
        holeAbzug: (ziel) => Abgleich.holeAbzug(s, ziel),
        vorDemTausch: () async {
          // Erst den Abgleich anhalten: Er schriebe sonst in die
          // geschlossene Datenbank, sobald der Server antwortet.
          for (final abo in _vorratAbos) {
            unawaited(abo.cancel());
          }
          try {
            await abgleich?.beende().timeout(const Duration(seconds: 3));
            await beendeRechenhilfe().timeout(const Duration(seconds: 3));
          } catch (e) {
            debugPrint('Kopie neu laden: Abgleich – $e');
          }
          await schliesseDatenbank();
        },
      );
    } finally {
      s.schliesse();
    }
  }

  /// Löscht eine einzelne Erkennung samt ihrem Ausschnitt auf der Platte.
  /// Über den Befehl, damit es auch verbunden geht (Issue #191) – vorher
  /// brach es dort am Schutz `pv_nur_ueber_server` ab. Der Ausschnitt hier
  /// geht mit; den beim Server räumt der Server weg.
  Future<void> loescheGesicht(String faceId) async {
    final pfad = await db.fuehreAus(GesichtLoeschen(faceId));
    if (pfad != null) await paths.deletePermanently(pfad);
  }

  /// Löscht alle unbenannten Gesichts-Erkennungen samt ihrer Ausschnitte
  /// auf der Platte und liefert, wie viele es waren.
  ///
  /// Die Dateien mitzunehmen ist der eigentliche Grund, warum das hier
  /// steht und nicht in der Datenbankschicht: Blieben die Ausschnitte
  /// liegen, wäre der Platz nicht frei – und genau der ist der einzige
  /// Vorteil des Löschens gegenüber dem Beiseitelegen.
  ///
  /// Über den Befehl [GesichterLoeschen] – so geht es auch verbunden (#192).
  Future<int> loescheAlleUnbenanntenErkennungen() async =>
      loescheGesichter(await db.unbenannteErkennungen());

  /// Löscht die genannten Erkennungen samt Ausschnitten und liefert, wie
  /// viele es waren – für alle unbenannten und die eines Fotos.
  Future<int> loescheGesichter(List<String> faceIds) async {
    if (faceIds.isEmpty) return 0;
    final pfade = await db.fuehreAus(GesichterLoeschen(faceIds));
    for (final pfad in pfade) {
      await paths.deletePermanently(pfad);
    }
    return faceIds.length;
  }

  /// Löscht `library.sqlite` (+ WAL/SHM-Nebendateien) und den `library/`-
  /// Ordner unter [root] – die eigentliche Löschlogik hinter
  /// [eraseLibraryCompletely], hier als eigene, mit einem beliebigen
  /// Verzeichnis testbare Funktion, da [LibraryLocation.currentRoot] über
  /// `path_provider`-Plattform-Kanäle läuft und sich in einem reinen
  /// `flutter test` nicht ohne Weiteres auflösen lässt (siehe
  /// `StoragePaths.forTesting` für dasselbe Muster).
  @visibleForTesting
  static Future<void> eraseLibraryDataAt(Directory root) async {
    final dbPath = p.join(root.path, 'library.sqlite');
    for (final suffix in ['', '-wal', '-shm']) {
      final file = File('$dbPath$suffix');
      if (await file.exists()) await file.delete();
    }
    // Die Kopien vor dem Umstufen (#789) tragen dieselben Daten.
    await Umstufungskopie.loescheAlle(File(dbPath));
    final libraryDir = Directory(p.join(root.path, 'library'));
    if (await libraryDir.exists()) await libraryDir.delete(recursive: true);
  }

  /// Siehe [Auswertungen.backfillClipEmbeddings].
  Stream<ImportProgress> backfillClipEmbeddings({bool alle = false}) =>
      auswertungen.backfillClipEmbeddings(alle: alle);

  Future<void> _markModelPipelineCurrent(String pipeline) async {
    final state = modelProcessingState;
    if (state == null) return;
    final fingerprint = ModelProcessingState.currentFingerprints()[pipeline];
    if (fingerprint == null) return;
    await state.markCurrent(pipeline, fingerprint);
    _outdatedModelPipelines = {..._outdatedModelPipelines}..remove(pipeline);
    notifyListeners();
  }

  /// Siehe [Auswertungen.backfillAiTags].
  Stream<ImportProgress> backfillAiTags({required bool onlyUntagged}) =>
      auswertungen.backfillAiTags(onlyUntagged: onlyUntagged);

  // -----------------------------------------------------------------------
  // Gesperrter Ordner (PIN-Schutz + echte AES-256-Verschlüsselung)
  // -----------------------------------------------------------------------
  //
  // Der entpackte Master-Key lebt ausschließlich im Prozessspeicher dieser
  // Sitzung ([_vaultKey]) – nie auf der Platte. Er bleibt für den Rest der
  // App-Sitzung gültig, sobald der PIN einmal korrekt eingegeben wurde
  // (siehe [ensureVaultUnlocked] in pin_dialogs.dart), damit weder das
  // Sperren eines weiteren Fotos noch ein erneuter Besuch des gesperrten
  // Ordners jedes Mal wieder nach dem PIN fragen muss. [lockVaultSession]
  // erlaubt, das manuell vorzeitig zu beenden.

  SecretKey? _vaultKey;
  bool get vaultUnlockedThisSession => _vaultKey != null;

  /// Richtet den gesperrten Ordner erstmalig ein: neuer zufälliger
  /// Master-Key, mit [pin] verpackt – und direkt für diese Sitzung
  /// entsperrt.
  Future<void> setupVaultPin(String pin) async {
    final wrapped = await VaultCrypto.createMasterKey(pin);
    await db.saveVaultKey(
      kdfSalt: wrapped.kdfSalt,
      nonce: wrapped.nonce,
      wrapped: wrapped.wrapped,
    );
    _vaultKey = wrapped.masterKey;
  }

  /// Entsperrt den gesperrten Ordner für die laufende Sitzung. Wirft bei
  /// falschem PIN (GCM-Authentifizierung des Master-Keys schlägt fehl).
  Future<void> unlockVaultWithPin(String pin) async {
    final row = await db.privacySettingsRow();
    final kdfSalt = row?.kdfSalt;
    final nonce = row?.wrappedMasterKeyNonce;
    final wrapped = row?.wrappedMasterKey;
    if (kdfSalt == null || nonce == null || wrapped == null) {
      throw StateError('Kein PIN eingerichtet.');
    }
    final key = await VaultCrypto.unwrapMasterKey(
      pin,
      kdfSalt: kdfSalt,
      nonce: nonce,
      wrapped: wrapped,
    );
    _vaultKey = key;
    await _datierungInsPaket(key);
  }

  /// Ändert den PIN, ohne den Master-Key (und damit alle bereits
  /// verschlüsselten Dateien) neu erzeugen zu müssen – nur die "Verpackung"
  /// des Master-Keys ändert sich.
  Future<void> changeVaultPin(String newPin) async {
    final key = _vaultKey;
    if (key == null) {
      throw StateError('Der gesperrte Ordner muss vorher entsperrt sein.');
    }
    final wrapped = await VaultCrypto.wrapMasterKey(key, newPin);
    await db.saveVaultKey(
      kdfSalt: wrapped.kdfSalt,
      nonce: wrapped.nonce,
      wrapped: wrapped.wrapped,
    );
  }

  /// Entfernt den PIN-Schutz und entschlüsselt alle gesperrten Dateien
  /// wieder zurück in Klartext – sonst wären sie über keine UI mehr
  /// erreichbar.
  Future<void> removeVaultPin() async {
    final key = _vaultKey;
    if (key == null) {
      throw StateError('Der gesperrte Ordner muss vorher entsperrt sein.');
    }
    // Auch was im Papierkorb liegt: Ohne den Schlüssel wäre es für immer
    // verschlüsselt.
    for (final asset in await db.alleGesperrten()) {
      await unlockAsset(asset);
    }
    if ((await db.alleGesperrten()).isNotEmpty) {
      throw StateError('pv_vault_nicht_leer');
    }
    await db.clearVaultKey();
    _vaultKey = null;
  }

  /// Sperrt die laufende Sitzung wieder (z.B. bevor man den Rechner aus der
  /// Hand gibt), ohne die App beenden zu müssen – der Master-Key ist danach
  /// aus dem Speicher entfernt, der nächste Zugriff verlangt wieder den PIN.
  void lockVaultSession() {
    if (_vaultKey == null) return;
    _vaultKey = null;
    // Damit ein offener gesperrter Ordner davon erfährt und sich schliesst,
    // statt gleich darauf an jeder Kachel zu scheitern.
    notifyListeners();
  }

  /// Sperrt die Sitzung **und** räumt die entschlüsselten Zwischenkopien
  /// weg.
  ///
  /// Zwei Schritte, die immer zusammengehören: Ein Schlüssel aus dem
  /// Speicher nützt wenig, solange die Klartextkopien der eben
  /// angesehenen Fotos im Temp-Verzeichnis liegen. Bis zur 17. Prüfrunde
  /// stand die Reihenfolge an genau einer Aufrufstelle im Bildschirm –
  /// jede weitere hätte sie sich merken müssen.
  Future<void> sperreTresor() async {
    lockVaultSession();
    await clearDecryptCache();
  }

  /// Verschlüsselt Original, Thumbnail, Vorschau, ein evtl. entwickeltes
  /// Bild (siehe DevelopScreen), einen evtl. nicht-destruktiven Video-
  /// Zuschnitt (siehe VideoTrimScreen), evtl. gespeicherte KI-Objektmasken
  /// (siehe MaskEditor) und ggf. bereits vorhandene Gesichts-Crops eines
  /// Assets an Ort und Stelle (derselbe relative Pfad, nur der
  /// Dateiinhalt ändert sich von Klartext zu Chiffretext) – wichtig, damit
  /// beim Sperren nie eine unverschlüsselte Kopie einer dieser
  /// Zusatzdateien zurückbleibt (Audit-Fund: `trimmedRelativePath` und
  /// `DevelopMasks.maskRelativePath` fehlten hier ursprünglich).
  /// **Alle Dateien, die zu einem Foto gehören.** Die Liste steht im
  /// Kern ([dateienDerAufnahme]), damit der Server beim endgültigen Löschen
  /// dieselben Dateien erwischt wie die App (#296).
  Future<List<String>> dateienVon(AssetData asset) =>
      dateienDerAufnahme(db, paths, asset);

  static const _privateMetadataMagic = <int>[0x50, 0x56, 0x4d, 0x31];

  /// Schreibt die privaten, in SQLite sonst direkt lesbaren Angaben als
  /// authentifiziert verschlüsselten Datensatz. Die Asset-ID wird als AAD
  /// gebunden, damit zwei gültige Metadatendateien nicht vertauscht werden
  /// können. Klartext entsteht dabei nur im Arbeitsspeicher.
  Future<void> _bereitePrivateMetadataVor(
    AssetData asset,
    SecretKey key,
    File target,
  ) async {
    final relations = await db.privateRelationsForAsset(asset.id);
    final metadata = <String, Object?>{
      'originalFileName': asset.originalFileName,
      'fileCreatedAt': asset.fileCreatedAt.toIso8601String(),
      'importedAt': asset.importedAt.toIso8601String(),
      'isFavorite': asset.isFavorite,
      'faceScanExcluded': asset.faceScanExcluded,
      'description': asset.description,
      'latitude': asset.latitude,
      'longitude': asset.longitude,
      'cameraMake': asset.cameraMake,
      'cameraModel': asset.cameraModel,
      'lensModel': asset.lensModel,
      'focalLengthMm': asset.focalLengthMm,
      'fNumber': asset.fNumber,
      'iso': asset.iso,
      'exposureTimeSeconds': asset.exposureTimeSeconds,
      'exposureBiasEv': asset.exposureBiasEv,
      'focalLength35mm': asset.focalLength35mm,
      'locationCountry': asset.locationCountry,
      'locationState': asset.locationState,
      'locationCity': asset.locationCity,
      'rating': asset.rating,
      'colorLabel': asset.colorLabel,
      'ocrText': asset.ocrText,
      'ocrScanned': asset.ocrScanned,
      'ocrBoxen': asset.ocrBoxen,
      'gpsGeprueft': asset.gpsGeprueft,
      'datumGeschaetzt': asset.datumGeschaetzt,
      'datumGeprueft': asset.datumGeprueft,
      ..._datierungFuersPaket(asset),
      'ortGeerbt': asset.ortGeerbt,
      'videobilderGeprueft': asset.videobilderGeprueft,
      'zeitversatzMinuten': asset.zeitversatzMinuten,
      'aiCaption': asset.aiCaption,
      'aiCaptionDe': asset.aiCaptionDe,
      'aiCaptionScanned': asset.aiCaptionScanned,
      'aiCaptionEdited': asset.aiCaptionEdited,
      'aiTagsScanned': asset.aiTagsScanned,
      // Was in einem gesperrten Video gesagt wird, gehört genauso in den
      // Tresor wie der Text auf einem gesperrten Foto.
      'transkript': asset.transkript,
      'transkriptSprache': asset.transkriptSprache,
      'transkriptGeprueft': asset.transkriptGeprueft,
      'tags': relations['tags'] ?? const <String>[],
      'albums': relations['albums'] ?? const <String>[],
      'beschriftungen': relations['beschriftungen'] ?? const <String>[],
      'entwicklungsvarianten':
          relations['entwicklungsvarianten'] ?? const <String>[],
    };
    await _schreibePrivateMetadata(asset.id, metadata, key, target);
  }

  /// Verschlüsselt [metadata] von [assetId] nach [target] (AES-GCM, die
  /// Asset-ID als AAD).
  Future<void> _schreibePrivateMetadata(
    String assetId,
    Map<String, Object?> metadata,
    SecretKey key,
    File target,
  ) async {
    final cipher = AesGcm.with256bits();
    final nonce = cipher.newNonce();
    final box = await cipher.encrypt(
      utf8.encode(jsonEncode(metadata)),
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode(assetId),
    );
    await target.writeAsBytes([
      ..._privateMetadataMagic,
      ...nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ], flush: true);
  }

  /// Die Datierung (#407) gehört ins Paket wie die Aufnahmezeit: Bereich,
  /// Genauigkeit, Quelle und „Hinweis zur Herkunft“ sagen ebenso viel
  /// über ein Foto wie sein Datum. Bis #480 blieben sie im Klartext in der
  /// Datenbank stehen.
  static Map<String, Object?> _datierungFuersPaket(AssetData asset) => {
    'datumVon': asset.datumVon?.toUtc().toIso8601String(),
    'datumBis': asset.datumBis?.toUtc().toIso8601String(),
    'datumGenauigkeit': asset.datumGenauigkeit,
    'datumQuelle': asset.datumQuelle,
    'datumHinweis': asset.datumHinweis,
  };

  static bool _hatDatierung(AssetData a) =>
      a.datumVon != null ||
      a.datumBis != null ||
      a.datumGenauigkeit != null ||
      a.datumQuelle != null ||
      a.datumHinweis != null;

  /// Gesperrte Aufnahmen aus Fassungen vor #480 tragen ihre Datierung noch
  /// im Klartext in der Datenbank, und ihr Paket kennt sie nicht. Sobald
  /// der Schlüssel da ist, kommt sie ins Paket und danach aus der Zeile.
  /// Das neue Paket entsteht neben dem alten und ersetzt es erst fertig;
  /// bricht etwas ab, bleibt es beim alten Stand und der nächste Versuch
  /// holt es nach. Ohne Paket (Angaben beim Sperren nicht geschützt)
  /// bleibt die Zeile, wie sie ist – so war es gewählt.
  Future<void> _datierungInsPaket(
    SecretKey key,
  ) => _mitTresorWarteschlange(() async {
    for (final asset in await db.alleGesperrten()) {
      if (!_hatDatierung(asset)) continue;
      final ziel = paths.absolute(paths.vaultMetadataRelativePath(asset.id));
      if (!await ziel.exists()) continue;
      try {
        final json = await _privateMetadataLesen(asset.id, key);
        if (json == null) continue;
        json.addAll(_datierungFuersPaket(asset));
        final neu = File('${ziel.path}.datierung');
        await _schreibePrivateMetadata(asset.id, json, key, neu);
        await neu.rename(ziel.path);
        await db.leereDatierung(asset.id);
      } on Object catch (e) {
        debugPrint('Datierung der gesperrten Aufnahme nicht nachgetragen: $e');
      }
    }
  });

  /// Die verschlüsselt abgelegten privaten Angaben von [assetId], oder
  /// `null` bei einem Bestand aus älteren Fassungen ohne diese Datei.
  Future<Map<String, dynamic>?> _privateMetadataLesen(
    String assetId,
    SecretKey key,
  ) async {
    final target = paths.absolute(paths.vaultMetadataRelativePath(assetId));
    if (!await target.exists()) return null;
    final bytes = await target.readAsBytes();
    if (bytes.length < 4 + 12 + 16 ||
        !listEquals(bytes.sublist(0, 4), _privateMetadataMagic)) {
      throw const FormatException('Ungültige private Metadatendatei.');
    }
    final nonce = bytes.sublist(4, 16);
    final payload = bytes.sublist(16, bytes.length - 16);
    final mac = Mac(bytes.sublist(bytes.length - 16));
    final cipher = AesGcm.with256bits();
    final clear = await cipher.decrypt(
      SecretBox(payload, nonce: nonce, mac: mac),
      secretKey: key,
      aad: utf8.encode(assetId),
    );
    return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  }

  /// [asset] mit den Angaben, nach denen eine Datei benannt wird – Name,
  /// Aufnahmezeit und Kamera –, so wie sie in den gesperrten Ordner kamen.
  ///
  /// In der Datenbank heisst jede gesperrte Aufnahme „Private Aufnahme“
  /// vom 1.1.1970; die echten Angaben liegen verschlüsselt daneben. Ein
  /// bewusster Export oder das Teilen aus dem entsperrten Ordner braucht
  /// sie – sonst kam die Datei ohne Namen und ohne Endung am Ziel an
  /// (BEA-132). Nur im Speicher; in die Datenbank kommt nichts davon. Ist
  /// der Ordner nicht entsperrt oder fehlt die Datei, bleibt [asset], wie
  /// es ist.
  Future<AssetData> mitEchtenNamensangaben(AssetData asset) async {
    final key = _vaultKey;
    if (!asset.isLocked || key == null) return asset;
    try {
      final angaben = await _privateMetadataLesen(asset.id, key);
      if (angaben == null) return asset;
      final name = angaben['originalFileName'];
      final zeit = DateTime.tryParse('${angaben['fileCreatedAt']}');
      return asset.copyWith(
        originalFileName: name is String && name.isNotEmpty
            ? p.basename(name)
            : asset.originalFileName,
        fileCreatedAt: zeit ?? asset.fileCreatedAt,
        cameraMake: Value(angaben['cameraMake'] as String?),
        cameraModel: Value(angaben['cameraModel'] as String?),
      );
    } on Object catch (e) {
      debugPrint('Angaben der gesperrten Aufnahme nicht lesbar: $e');
      return asset;
    }
  }

  /// Die Schlagwörter aus dem Paket: Kennung und Herkunft
  /// (siehe [AppDatabase.privateRelationsForAsset]).
  static List<(String, String)> _schlagwoerterAusPaket(
    Map<String, dynamic> json,
  ) => [
    for (final encoded in (json['tags'] as List? ?? const []))
      if ((encoded as String).split('\u0000') case [final id, final quelle])
        (id, quelle),
  ];

  /// Die Zeile einer Aufnahme, wie sie in den gesperrten Ordner kam.
  static AssetsCompanion _angabenAusPaket(Map<String, dynamic> json) {
    double? number(String key) => (json[key] as num?)?.toDouble();
    Value<String?> text(String key) => json.containsKey(key)
        ? Value(json[key] as String?)
        : const Value.absent();
    Value<DateTime?> datum(String key) => json.containsKey(key)
        ? Value(switch (json[key]) {
            final String s => DateTime.parse(s),
            _ => null,
          })
        : const Value.absent();
    return AssetsCompanion(
      originalFileName: Value(json['originalFileName'] as String),
      fileCreatedAt: Value(DateTime.parse(json['fileCreatedAt'] as String)),
      importedAt: Value(DateTime.parse(json['importedAt'] as String)),
      isFavorite: Value(json['isFavorite'] as bool),
      faceScanExcluded: Value(json['faceScanExcluded'] as bool),
      description: Value(json['description'] as String?),
      latitude: Value(number('latitude')),
      longitude: Value(number('longitude')),
      cameraMake: Value(json['cameraMake'] as String?),
      cameraModel: Value(json['cameraModel'] as String?),
      lensModel: Value(json['lensModel'] as String?),
      focalLengthMm: Value(number('focalLengthMm')),
      fNumber: Value(number('fNumber')),
      iso: Value(json['iso'] as int?),
      exposureTimeSeconds: Value(number('exposureTimeSeconds')),
      exposureBiasEv: Value(number('exposureBiasEv')),
      focalLength35mm: Value(number('focalLength35mm')),
      locationCountry: Value(json['locationCountry'] as String?),
      locationState: Value(json['locationState'] as String?),
      locationCity: Value(json['locationCity'] as String?),
      rating: Value(json['rating'] as int),
      colorLabel: Value(json['colorLabel'] as String?),
      ocrText: Value(json['ocrText'] as String?),
      ocrScanned: Value(json['ocrScanned'] as bool),
      ocrBoxen: Value(json['ocrBoxen'] as String?),
      gpsGeprueft: Value(json['gpsGeprueft'] as bool),
      datumGeschaetzt: Value(json['datumGeschaetzt'] as bool),
      datumGeprueft: Value(json['datumGeprueft'] as bool),
      // Pakete vor #480 kennen die Datierung nicht; sie blieb dann in der
      // Zeile stehen und bleibt dort.
      datumVon: datum('datumVon'),
      datumBis: datum('datumBis'),
      datumGenauigkeit: text('datumGenauigkeit'),
      datumQuelle: text('datumQuelle'),
      datumHinweis: text('datumHinweis'),
      ortGeerbt: Value(json['ortGeerbt'] as bool),
      videobilderGeprueft: Value(json['videobilderGeprueft'] as bool),
      zeitversatzMinuten: Value(json['zeitversatzMinuten'] as int?),
      aiCaption: Value(json['aiCaption'] as String?),
      aiCaptionDe: Value(json['aiCaptionDe'] as String?),
      aiCaptionScanned: Value(json['aiCaptionScanned'] as bool),
      aiCaptionEdited: Value(json['aiCaptionEdited'] as bool),
      aiTagsScanned: Value(json['aiTagsScanned'] as bool),
      // Fehlt in allem, was vor Schema 92 gesperrt wurde: dann eben
      // noch nicht gehört.
      transkript: Value(json['transkript'] as String?),
      transkriptSprache: Value(json['transkriptSprache'] as String?),
      transkriptGeprueft: Value(json['transkriptGeprueft'] as bool? ?? false),
    );
  }

  /// Was das Infoblatt einer gesperrten Aufnahme zeigt (#492): [asset] mit
  /// den Angaben, wie sie in den gesperrten Ordner kamen, und seinen
  /// Schlagwörtern. Nur im Speicher; in die Datenbank kommt nichts davon.
  ///
  /// `null`, wenn neben [asset] kein verschlüsseltes Paket liegt: bei einer
  /// Aufnahme ausserhalb des Ordners und bei einer, die ohne Schutz der
  /// Angaben gesperrt wurde. Deren Angaben stehen wie sonst in der
  /// Datenbank. Ist der Ordner nicht entsperrt oder das Paket nicht lesbar,
  /// bleibt es bei der neutralen Zeile ohne Schlagwörter.
  Future<({AssetData asset, List<TagData> schlagwoerter})?> angabenImTresor(
    AssetData asset,
  ) async {
    if (!asset.isLocked ||
        !await paths
            .absolute(paths.vaultMetadataRelativePath(asset.id))
            .exists()) {
      return null;
    }
    const keine = <TagData>[];
    final key = _vaultKey;
    if (key == null) return (asset: asset, schlagwoerter: keine);
    try {
      final json = await _privateMetadataLesen(asset.id, key);
      if (json == null) return null;
      return (
        asset: asset.copyWithCompanion(_angabenAusPaket(json)),
        schlagwoerter: await db.tagsByIds([
          for (final (id, _) in _schlagwoerterAusPaket(json)) id,
        ]),
      );
    } on Object catch (e) {
      debugPrint('Angaben der gesperrten Aufnahme nicht lesbar: $e');
      return (asset: asset, schlagwoerter: keine);
    }
  }

  Future<void> _restorePrivateMetadata(String assetId, SecretKey key) async {
    final json = await _privateMetadataLesen(assetId, key);
    if (json == null) return; // Bestand aus älteren Fassungen.
    await db.restorePrivateMetadata(
      assetId,
      beschriftungen: (json['beschriftungen'] as List? ?? const [])
          .cast<String>(),
      entwicklungsvarianten:
          (json['entwicklungsvarianten'] as List? ?? const []).cast<String>(),
      _angabenAusPaket(json),
      tags: _schlagwoerterAusPaket(json),
      albumIds: [
        for (final id in json['albums'] as List? ?? const []) id as String,
      ],
    );
    // Erst nach erfolgreicher Datenbanktransaktion entfernt der Dateiwechsel
    // die verschlüsselte Beilage; ein Rollback braucht sie weiterhin.
  }

  /// Sperren und Entsperren laufen in derselben Reihe wie jedes Ablegen
  /// von Dateien einer Aufnahme (siehe [inTresorreihe], #430).
  Future<void> _mitTresorWarteschlange(Future<void> Function() arbeit) =>
      inTresorreihe(paths, arbeit);

  /// Vor jedem anderen Bibliothekszugriff: Ein unterbrochenes Sperren
  /// fertigstellen oder ein nicht bestätigtes Entsperren zurücknehmen.
  Future<void> erholeTresorDateiwechsel() =>
      _mitTresorWarteschlange(_erholeTresorDateiwechsel);

  Future<void> _erholeTresorDateiwechsel() => TresorDateiwechsel(paths).erhole(
    abgeschlossen: (ids, sperren) async {
      for (final id in ids) {
        if ((await db.assetById(id))?.isLocked != sperren) return false;
      }
      return true;
    },
    datenbank: (ids, sperren) => _tresorDatenbank(ids, sperren, null),
  );

  Future<void> _tresorDatenbank(
    List<String> ids,
    bool sperren,
    SecretKey? key,
  ) => db.transaction(() async {
    if (sperren) {
      for (final id in ids) {
        if (await paths
            .absolute(paths.vaultMetadataRelativePath(id))
            .exists()) {
          await db.hidePrivateMetadata(id);
        }
      }
      await db.setAssetsLocked(ids, true);
      // Aufgehobene Ergebnisse der Warteschlange sind Klartext (#500).
      if (_restoreQueueAngelegt) await restoreQueue.verwirfErgebnisseFuer(ids);
      await db.clearDerivedContentData(ids);
      await db.verlegeProfilbilderVon(ids);
    } else {
      for (final id in ids) {
        await _restorePrivateMetadata(id, key!);
      }
      await db.setAssetsLocked(ids, false);
    }
  });

  Future<void> _wechsleTresor(
    AssetData asset,
    bool sperren,
  ) => _mitTresorWarteschlange(() async {
    _nurOhneServer();
    final key = _vaultKey;
    if (key == null) throw StateError('pv_vault_gesperrt');
    await _erholeTresorDateiwechsel();
    final frisch = await db.assetById(asset.id);
    if (frisch == null || frisch.isLocked == sperren) return;
    // Mit allem, was ohne die Aufnahme unsichtbar würde (#254): dem
    // Live-Photo-Partner und, bei der Hauptversion eines Variantenstapels,
    // allen Varianten. Eine Serie bleibt offen – ihr rückt unten ein
    // anderes Titelbild nach.
    final aufnahmen = <AssetData>[
      frisch,
      for (final a in await db.assetsByIds(
        (await db.zugehoerige([frisch.id])).toList(),
      ))
        if (a.id != frisch.id && a.isLocked != sperren && !a.isTrashed) a,
    ];
    final wechsel = TresorDateiwechsel(paths);
    if (aufnahmen.any((a) => paths.offeneArbeitsvorschauen.contains(a.id))) {
      throw StateError('pv_arbeitsvorschau_offen');
    }
    final dateien = <String>{};
    for (final a in aufnahmen) {
      if (paths.istReferenziert(a.relativePath)) {
        throw StateError('pv_referenzen_uebernehmen');
      }
      if (!await paths.absolute(a.relativePath).exists()) {
        throw FileSystemException('pv_vault_original_fehlt', a.relativePath);
      }
      for (final pfad in await dateienVon(a)) {
        if (await paths.absolute(pfad).exists()) dateien.add(pfad);
      }
    }
    final schuetzen =
        sperren && ((await db.privacySettingsRow())?.protectMetadata ?? true);
    final metadaten = [
      for (final a in aufnahmen) paths.vaultMetadataRelativePath(a.id),
    ];
    final medien = dateien.toList();
    if (schuetzen) dateien.addAll(metadaten);
    await wechsel.fuehreAus(
      ids: [for (final a in aufnahmen) a.id],
      sperren: sperren,
      dateien: dateien.toList(),
      entfernen: sperren ? const [] : metadaten,
      vorbereiten: () async {
        for (final pfad in medien) {
          if (sperren) {
            await VaultCrypto.encryptFile(
              paths.absolute(pfad),
              wechsel.zwischen(pfad),
              key,
            );
          } else {
            await VaultCrypto.decryptFile(
              paths.absolute(pfad),
              wechsel.zwischen(pfad),
              key,
            );
          }
        }
        if (schuetzen) {
          for (final a in aufnahmen) {
            await _bereitePrivateMetadataVor(
              a,
              key,
              wechsel.zwischen(paths.vaultMetadataRelativePath(a.id)),
            );
          }
        }
      },
      datenbank: () =>
          _tresorDatenbank([for (final a in aufnahmen) a.id], sperren, key),
    );
    await db.sichtbaresTitelbild({for (final a in aufnahmen) ?a.stackId});
    vergissAlleBilder();
    if (sperren) await _klartextFort([for (final a in aufnahmen) a.id]);
  });

  /// Räumt nach dem Sperren und dem endgültigen Löschen die Arbeitskopien
  /// für andere Programme weg (#499): Sie liegen als Klartext unter
  /// „Bilder“. Die App setzt ihn beim Start (main.dart); ohne bleibt es,
  /// wie es war – so fasst kein Test die Ordner des Nutzers an.
  Future<void> Function(List<String> ids)? beiKlartextFort;

  Future<void> _klartextFort(Iterable<String> ids) async {
    final aufraeumen = beiKlartextFort;
    final liste = ids.toList();
    if (aufraeumen == null || liste.isEmpty) return;
    try {
      await aufraeumen(liste);
    } on Object catch (e) {
      debugPrint('Arbeitskopien nicht aufgeräumt: $e');
    }
  }

  /// Verschlüsselt ein Foto/Video und verschiebt es in den gesperrten
  /// Ordner. Setzt voraus, dass der gesperrte Ordner für diese Sitzung
  /// bereits entsperrt ist (siehe [ensureVaultUnlocked] in
  /// pin_dialogs.dart) – wirft sonst. Ein verknüpfter Live-Photo-Partner
  /// (Foto<->Video) wird automatisch mitgesperrt, damit nie nur eine Hälfte
  /// eines Live Photos verschlüsselt ist.
  Future<void> lockAsset(AssetData asset) => _wechsleTresor(asset, true);

  /// Kehrt [lockAsset] um: entschlüsselt die Dateien wieder in Klartext und
  /// entfernt das Foto (samt Live-Photo-Partner) aus dem gesperrten Ordner.
  Future<void> unlockAsset(AssetData asset) => _wechsleTresor(asset, false);

  /// Wo rein zur Anzeige entschlüsselte Dateien liegen (Vollbild und
  /// Vorschau im gesperrten Ordner). Die Originaldatei auf der Platte
  /// bleibt verschlüsselt.
  ///
  /// - **macOS und Linux:** das System-Temp. Unter macOS liegt es im
  ///   Sandkasten-Container, im Flatpak ist es ein privates tmpfs im
  ///   Arbeitsspeicher; der Klartext kommt dort nicht auf die Platte.
  /// - **Windows:** nicht das gemeinsame `%TEMP%`, sondern ein eigener
  ///   Ordner im lokalen App-Ordner, den nur der eigene Benutzer lesen darf
  ///   (siehe [_nurFuerMich]). Im `%TEMP%` lag der Klartext auch für SYSTEM
  ///   und alle lokalen Administratoren offen, und jedes Aufräumprogramm
  ///   geht dort durch.
  Future<Directory> _klartextOrdner() async {
    if (klartextOrdnerFuerTests case final vorgabe?) return vorgabe;
    if (Platform.isWindows) {
      try {
        final lokal = await getApplicationCacheDirectory();
        return Directory(p.join(lokal.path, 'Klartext'));
      } catch (_) {
        // Ohne lokalen App-Ordner bleibt es beim System-Temp.
      }
    }
    return Directory(p.join(Directory.systemTemp.path, 'photovault_decrypt'));
  }

  /// Wohin eine Datei ausweicht, die in [_klartextOrdner] keinen Platz
  /// hat, oder `null`, wo es keinen zweiten Ort braucht.
  ///
  /// **Nur unter Linux.** Das tmpfs des Flatpaks fasst zehn Prozent des
  /// Arbeitsspeichers, gemessen 789 MB auf einem Rechner mit 7,7 GB. Ein
  /// gesperrtes Video darüber liess sich nicht abspielen. Es landet dann im
  /// Cache-Ordner der App auf der Platte (im Flatpak unter
  /// `~/.var/app/<Kennung>/cache`), nur für den eigenen Benutzer lesbar und
  /// beim Verlassen des gesperrten Ordners wieder gelöscht. Was ins tmpfs
  /// passt, bleibt im Arbeitsspeicher.
  Future<Directory?> _klartextAusweichOrdner() async {
    if (klartextAusweichFuerTests case final vorgabe?) return vorgabe;
    if (!Platform.isLinux) return null;
    try {
      final cache = await getApplicationCacheDirectory();
      return Directory(p.join(cache.path, 'photovault_decrypt'));
    } catch (_) {
      return null;
    }
  }

  /// Nur für Tests: die beiden Orte von [_klartextOrdner] und
  /// [_klartextAusweichOrdner].
  @visibleForTesting
  Directory? klartextOrdnerFuerTests;
  @visibleForTesting
  Directory? klartextAusweichFuerTests;

  /// Wie viel Klartext im Zwischenspeicher liegen darf, bevor die
  /// ältesten Stücke weichen.
  ///
  /// **Vorher gab es gar keine Grenze.** Wer durch einen gesperrten
  /// Ordner blättert, entschlüsselt jedes angesehene Original in voller
  /// Grösse hierher; geräumt wurde erst beim Verlassen. Bei
  /// Fünf-Megabyte-Aufnahmen sind hundertfünfzig Bilder schon
  /// dreiviertel Gigabyte – und unter Flatpak ist `/tmp` ein tmpfs, also
  /// Arbeitsspeicher. Eine halbe Milliarde Byte reicht für mehr Bilder,
  /// als jemand am Stück ansieht, und lässt sich nicht vollblättern.
  static const int hoechstensImZwischenspeicher = 512 * 1024 * 1024;

  /// Die Grenze, mit der tatsächlich gekürzt wird – in Tests kleiner,
  /// damit keine halbe Milliarde Byte zu schreiben ist.
  @visibleForTesting
  int zwischenspeicherGrenze = hoechstensImZwischenspeicher;

  /// Was in den Klartext-Ordnern liegt, je Ordner einmal eingelesen
  /// (siehe [Klartextstand], #434).
  final _klartextStaende = <String, Future<Klartextstand>>{};

  Future<Klartextstand> _klartextstand(Directory ordner) => _klartextStaende
      .putIfAbsent(ordner.path, () => Klartextstand.lies(ordner));

  /// Entschlüsselt eine gesperrte Datei in den Zwischenspeicher (nur beim
  /// ersten Zugriff, danach aus dem Cache) und gibt sie zurück. Setzt
  /// einen bereits entsperrten gesperrten Ordner voraus.
  ///
  /// Passt sie nicht in [_klartextOrdner], kommt sie nach
  /// [_klartextAusweichOrdner], sofern es den gibt.
  Future<File> decryptForViewing(String relativePath) async {
    final key = _vaultKey;
    if (key == null) {
      throw StateError('Der gesperrte Ordner muss vorher entsperrt sein.');
    }
    // Über den Hash des Pfades, nicht über ersetzte Trennzeichen: „a/b.jpg"
    // und „a_b.jpg" wurden sonst auf denselben Namen abgebildet und konnten
    // sich gegenseitig anzeigen.
    final safeName = sha256.convert(utf8.encode(relativePath)).toString();
    final ordner = await _klartextOrdner();
    final ausweich = await _klartextAusweichOrdner();
    for (final o in [ordner, ?ausweich]) {
      final schon = File(p.join(o.path, safeName));
      if (await schon.exists()) {
        unawaited(_klartextStaende[o.path]?.then((s) => s.beruehre(safeName)));
        return schon;
      }
    }
    try {
      return await _entschluesseleNach(ordner, relativePath, safeName, key);
    } on FileSystemException catch (e) {
      if (ausweich == null) rethrow;
      debugPrint('Klartext passt nicht nach ${ordner.path} ($e), weicht aus.');
      return _entschluesseleNach(ausweich, relativePath, safeName, key);
    }
  }

  Future<File> _entschluesseleNach(
    Directory cacheDir,
    String relativePath,
    String safeName,
    SecretKey key,
  ) async {
    final frisch = !await cacheDir.exists();
    await cacheDir.create(recursive: true);
    if (frisch) await _nurFuerMich(cacheDir);
    final target = File(p.join(cacheDir.path, safeName));
    // Erst unter eigenem Namen entschlüsseln, dann umbenennen. Zwei
    // Gründe, beide aus Prüfrunde 8:
    //
    // Die Ansicht kann dieselbe Datei zweimal gleichzeitig anfordern –
    // eine Kachel, die aus dem Bild scrollt und zurückkommt, startet
    // einen zweiten Durchgang, während der erste noch schreibt. Beide
    // sähen "gibt es noch nicht" und schrieben ineinander. Das Umbenennen
    // ist unteilbar; im schlimmsten Fall gewinnt der zweite Durchgang mit
    // demselben Inhalt.
    //
    // Und: Unter dem endgültigen Namen darf nie ein Rumpf stehen. Bräche
    // das Entschlüsseln ab, hielte der Zwischenspeicher die abgebrochene
    // Fassung für fertig und zeigte sie beim nächsten Zugriff wortlos
    // weiter, statt es erneut zu versuchen. Ein volles tmpfs ist genau
    // so ein Abbruch – der Rumpf wird gelöscht und gibt den Platz frei.
    final teil = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      await VaultCrypto.decryptFile(
        await paths.bereit(relativePath),
        teil,
        key,
      );
      await teil.rename(target.path);
    } finally {
      if (await teil.exists()) await teil.delete();
    }
    // Nur nach einem echten Zulauf, nicht bei jedem Treffer. Gezählt wird
    // im Stand, nicht auf der Platte; die Datei, die eben entstand, und die
    // zuletzt herausgegebenen weichen nicht.
    final stand = await _klartextstand(cacheDir);
    stand.vermerke(safeName, await target.length());
    await stand.kuerze(zwischenspeicherGrenze);
    return target;
  }

  /// Entzieht allen ausser dem eigenen Benutzer den Zugriff auf [ordner].
  ///
  /// Dart legt Verzeichnisse mit 0755 und Dateien mit 0644 an (gemessen).
  /// Unter macOS und im Flatpak liegt der Zwischenspeicher zwar ohnehin
  /// geschützt – im Sandkasten-Container bzw. im privaten tmpfs –, aber das
  /// ist eine Eigenschaft der Verpackung, keine der App. Ein Klartextfoto
  /// aus dem gesperrten Ordner soll nicht davon abhängen.
  ///
  /// Unter Windows über die Zugriffsliste: Die geerbten Einträge (SYSTEM,
  /// Administratoren) fallen weg, übrig bleibt der eigene Benutzer.
  Future<void> _nurFuerMich(Directory ordner) async {
    try {
      if (Platform.isWindows) {
        final benutzer = Platform.environment['USERNAME'];
        if (benutzer == null) return;
        final domaene = Platform.environment['USERDOMAIN'];
        final wer = domaene == null ? benutzer : '$domaene\\$benutzer';
        await Process.run('icacls', [
          ordner.path,
          '/inheritance:r',
          '/grant:r',
          '$wer:(OI)(CI)F',
        ]);
        return;
      }
      await Process.run('chmod', ['700', ordner.path]);
    } on ProcessException {
      // Kein chmod bzw. icacls – dann bleibt es beim Schutz der Verpackung.
    }
  }

  /// Leert den Entschlüsselungs-Zwischenspeicher – beim App-Start (Reste
  /// einer abgestürzten vorigen Sitzung) und beim Verlassen des gesperrten
  /// Ordners, damit keine entschlüsselten Kopien länger als nötig auf der
  /// Platte liegen bleiben. Beide Orte, auch der Ausweichort.
  Future<void> clearDecryptCache() async {
    for (final dir in [
      await _klartextOrdner(),
      ?await _klartextAusweichOrdner(),
    ]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    _klartextStaende.clear();
    // Aus demselben Grund wie beim Sperren: Die Dateien sind weg, die
    // daraus dekodierten Bilder lägen sonst weiter im Arbeitsspeicher.
    // Der Bildspeicher fasst 100 MiB – so viel Klartext bliebe nach dem
    // Verlassen des gesperrten Ordners stehen.
    vergissAlleBilder();
  }

  /// Räumt Klartext-Vorschauen aus dem Tresor-Zwischenspeicher und alte,
  /// unvollständige Schreibdateien weg. Beide Gruppen sind vollständig
  /// regenerierbar; Originale, Vorschaubilder und Modelle werden nie
  /// gelöscht.
  Future<({int dateien, int bytes})> bereinigeTemporareDateien() async {
    var cacheDateien = 0;
    var cacheBytes = 0;
    for (final dir in [
      await _klartextOrdner(),
      ?await _klartextAusweichOrdner(),
    ]) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          try {
            cacheDateien++;
            cacheBytes += await entity.length();
          } on FileSystemException {
            // Bereits verschwunden.
          }
        }
      }
    }
    await clearDecryptCache();
    final reste = await paths.bereinigeSchreibreste();
    return (
      dateien: cacheDateien + reste.dateien,
      bytes: cacheBytes + reste.bytes,
    );
  }

  // -----------------------------------------------------------------------
  // Backup-Verschlüsselung (eigener Master-Key, eigene Passphrase – bewusst
  // getrennt vom PIN des gesperrten Ordners, siehe BackupSettings)
  // -----------------------------------------------------------------------

  BackupKoordinator? _backupKoordinator;
  BackupKoordinator get _sicherung {
    final vorhanden = _backupKoordinator;
    if (vorhanden != null &&
        identical(vorhanden.db, db) &&
        identical(vorhanden.backupService, backupService)) {
      return vorhanden;
    }
    return _backupKoordinator = BackupKoordinator(
      db: db,
      backupService: backupService,
      istVerbunden: () => verbunden,
      meldeWarnung: (warnung) => backupwarnung.value = warnung,
      meldeProbe: (probe) => wiederherstellungsprobe.value = probe,
      // Ein Lauf, der das Schliessen überdauert, meldet sich noch – dann
      // ins Leere statt an einen entsorgten Notifier.
      meldeLauf: (lauf) {
        if (!_laufanzeigeEntsorgt) laufendeSicherung.value = lauf;
      },
    );
  }

  bool get backupKeyAvailableThisSession {
    final k = _backupKoordinator;
    return k != null &&
        identical(k.db, db) &&
        identical(k.backupService, backupService) &&
        k.backupKeyAvailableThisSession;
  }

  Future<void> setupBackupPassphrase(String text) =>
      _sicherung.setupBackupPassphrase(text);
  Future<void> unlockBackupKeyWithPassphrase(String text) =>
      _sicherung.unlockBackupKeyWithPassphrase(text);
  Future<void> changeBackupPassphrase(String text) =>
      _sicherung.changeBackupPassphrase(text);
  Future<void> removeBackupEncryption() => _sicherung.removeBackupEncryption();
  Stream<BackupProgress> runManualBackup(
    String ziel, {
    required bool encrypt,
  }) => _sicherung.runManualBackup(ziel, encrypt: encrypt);
  Stream<BackupProgress> runAutoBackupNow(String ziel) =>
      _sicherung.runAutoBackupNow(ziel);
  Future<void> runAutoBackupIfDue() => _sicherung.runAutoBackupIfDue();
  Future<Sicherungsstand?> zaehleSicherung(String ziel) =>
      _sicherung.zaehleSicherung(ziel);
  Future<Sicherungsstand?> letzterSicherungsstand(String ziel) =>
      _sicherung.letzterSicherungsstand(ziel);

  /// Bricht ab, wenn die Bibliothek verbunden ist – für die Oberfläche,
  /// damit sie es vor dem Ordnerdialog sagt (siehe [restoreFromBackup]).
  void pruefeWiederherstellen() => _nurOhneServer();

  /// Stellt eine Sicherung in dieser Bibliothek wieder her.
  ///
  /// **Nicht in einer verbundenen Kopie** (#245). Die Wiederherstellung
  /// importiert über den Importdienst der Kopie, und dessen Einfügen
  /// bricht am Schutz der abgeglichenen Tabellen ab. Bis dahin lief sie
  /// trotzdem durch: Nichts kam an, jede Datei galt als gescheitert, und
  /// warum, stand nirgends.
  /// So lange bleibt die Zeile zur Übernahme aus dem Schnappschuss im
  /// Fenster der Wiederherstellung stehen (siehe [restoreFromBackup]).
  @visibleForTesting
  static Duration uebernahmeZeigen = const Duration(seconds: 2);

  Stream<BackupProgress> restoreFromBackup(
    String wurzel, {
    String? passphrase,
    String? generationSnapshotPath,
  }) async* {
    _nurOhneServer();
    await for (final p in backupService.restoreFromBackup(
      wurzel,
      importService,
      passphrase: passphrase,
      generationSnapshotPath: generationSnapshotPath,
    )) {
      yield p;
      // Die Übernahme aus dem Schnappschuss ist meist in Millisekunden
      // durch, und was danach kommt (Live Photos, Fotokammer), meldet sich
      // nicht eigens: Ohne Pause stand die Zeile „N Einträge aus dem
      // Datenbank-Schnappschuss übernommen …“ kürzer als ein Bild im
      // Fenster, und niemand sah sie (SIC-063). Ein paar Sekunden sind der
      // Preis dafür, dass man erfährt, ob auch Personen und Reisen zurück
      // sind.
      if (p.uebernommeneZeilen != null &&
          !(p.wiederherstellung?.abgeschlossen ?? false)) {
        await Future<void>.delayed(uebernahmeZeigen);
      }
    }
    // Die Wiederherstellung verknüpft Live Photos nach den Paaren der
    // Sicherung (#255). Eine Sicherung ohne Passphrase vor 3.49.9 trug
    // keine; dann paaren Name und Zeit wie beim Import.
    await nachbearbeitung.verknuepfeOffeneLivePhotos();
  }

  /// Warum das automatische Backup gerade nicht läuft, obwohl es fällig ist
  /// (#207) – für die Meldung in der Oberfläche; `null`, solange es läuft
  /// oder nicht fällig ist.
  final backupwarnung = ValueNotifier<Backupwarnung?>(null);

  /// Was das automatische Backup gerade tut – auch der Lauf nach Zeitplan
  /// (#615); `null`, solange keins läuft.
  final laufendeSicherung = ValueNotifier<BackupProgress?>(null);
  var _laufanzeigeEntsorgt = false;

  /// Einmal je Start: Wie viele Fotos warten, und ob es Zeit für eine
  /// Erinnerung ist (#350).
  var _kammerGeprueft = false;
  final kammerErinnerung = ValueNotifier<({int anzahl, int tage})?>(null);

  Future<void> _pruefeKammer() async {
    final d = fotokammer;
    if (d == null) return;
    await d.aktualisiere();
    kammerErinnerung.value = d.faelligeErinnerung();
    notifyListeners();
  }

  /// Einmal je Start, sobald der Server erreichbar ist: Holt er die
  /// Kartenkacheln (#180)? Dann gehen sie über ihn, und OpenStreetMap
  /// sieht diesen Rechner nicht mehr. Ein Server bis 3.66 oder einer mit
  /// abgeschalteten Karten kann es nicht; dann bleibt die Karte leer,
  /// statt beim Anbieter zu holen (IMP-122).
  var _karteGeprueft = false;

  Future<void> _pruefeKarte(Serververbindung s) async {
    try {
      final z = await s.hole('api/v1/zustand');
      setzeKachelserver(serverLiefertKacheln(z) ? s : null, verbunden: true);
    } on KeineVerbindung {
      _karteGeprueft = false;
    } on Serverfehler {
      _karteGeprueft = false;
    }
  }

  /// Zählt jedes Mal hoch, wenn der Server Änderungen abgelehnt hat (#340).
  /// Die Vorwegnahme ist dann schon zurückgedreht, und ohne Hinweis sähe
  /// man nur, dass eine Bearbeitung wieder weg ist.
  final neueFaelle = ValueNotifier<int>(0);

  /// Wie viele es beim letzten Mal waren.
  int letzteNeueFaelle = 0;

  final wiederherstellungsprobe = ValueNotifier<BackupProbeErgebnis?>(null);

  /// Löscht alle zu einem Asset gehörenden Dateien von der Platte (Original,
  /// Thumbnail, Vorschau, entwickeltes Bild, Video-Zuschnitt, KI-Objekt-
  /// masken, Gesichts-Crops) – zentrale Stelle für "endgültig löschen",
  /// genutzt von allen drei Aufrufstellen (normaler Papierkorb,
  /// automatisches Ablaufen, gesperrter Papierkorb). Vorher pflegte jede
  /// Stelle ihre eigene Kopie dieser Liste, wodurch z.B.
  /// [previewRelativePath] beim automatischen Ablaufen jahrelang vergessen
  /// wurde (orphaned Dateien) – ein Audit-Fund, den diese Konsolidierung
  /// strukturell ausschließen soll; ein späterer Audit-Fund war, dass
  /// [trimmedRelativePath]/[DevelopMasks.maskRelativePath] bei Einführung
  /// dieser Features hier nicht ergänzt wurden. Löscht bewusst NICHT die
  /// DB-Zeile selbst; das bleibt Sache des Aufrufers (unterschiedliche
  /// Batch-Strategien).
  Future<void> deleteAssetFilesFromDisk(AssetData asset) async {
    _nurOhneServer();
    for (final relPath in await dateienVon(asset)) {
      await paths.deletePermanently(relPath);
    }
    await paths.deletePermanently(paths.vaultMetadataRelativePath(asset.id));
    await _klartextFort([asset.id]);
  }

  /// Löscht [aufnahmen] endgültig aus dem Papierkorb – ohne Angabe alles
  /// darin. Gibt zurück, wie viele gingen.
  ///
  /// Im verbundenen Betrieb löscht der Server (#296), samt seinen Dateien;
  /// die Kopie hier erfährt es über den Abgleich, der dabei auch die
  /// geholten Dateien wegräumt. Ohne Server wie bisher: erst die Dateien,
  /// dann die Zeilen.
  Future<int> endgueltigLoeschen([List<AssetData>? aufnahmen]) async {
    if (verbunden) {
      final a = abgleich;
      if (a == null) throw StateError('pv_nur_ueber_server');
      final weg = aufnahmen ?? await db.papierkorb();
      final n = await leereServerpapierkorb(
        a.verbindung,
        ids: aufnahmen?.map((x) => x.id),
      );
      a.jetzt();
      await _klartextFort(weg.map((x) => x.id));
      return n;
    }
    // Erst die Zeilen, dann die Dateien, und nur, was noch im Papierkorb
    // liegt: Bisher blieben nach einer nicht löschbaren Datei Zeilen ohne
    // Datei zurück, und ein gerade zurückgeholtes Foto ging mit.
    final weg = await leerePapierkorb(
      db,
      paths,
      ids: aufnahmen?.map((a) => a.id),
      mitGesperrten: aufnahmen != null,
    );
    await _klartextFort(weg);
    return weg.length;
  }

  /// Prüft, ob im Papierkorb liegende Assets älter als das eingestellte
  /// Ablaufdatum sind, und löscht diese dann endgültig (Datei + DB-Zeile) –
  /// deaktiviert per Default (siehe [TrashSettings]). Läuft, wie das
  /// automatische Backup, nur während die App geöffnet ist.
  Future<void> purgeExpiredTrashIfDue() async {
    if (_trashPurgeRunning) return;
    final config = await db.trashSettingsRow();
    if (config == null || !config.autoDeleteEnabled) return;

    _trashPurgeRunning = true;
    try {
      final cutoff = DateTime.now().subtract(
        Duration(days: config.autoDeleteAfterDays),
      );
      _nurOhneServer();
      await _klartextFort(await leerePapierkorb(db, paths, vor: cutoff));
      await db.setLastTrashPurgeAt(DateTime.now());
    } catch (e) {
      debugPrint('Automatisches Leeren des Papierkorbs fehlgeschlagen: $e');
    } finally {
      _trashPurgeRunning = false;
    }
  }

  @override
  void dispose() {
    _autoBackupTimer?.cancel();
    backupwarnung.dispose();
    _laufanzeigeEntsorgt = true;
    laufendeSicherung.dispose();
    wiederherstellungsprobe.dispose();
    _trashPurgeTimer?.cancel();
    _ordnerTimer?.cancel();
    _referenzAbgleich?.beende();
    _referenzAbgleich = null;
    _modellFreigabeTimer?.cancel();
    // Ohne diese Zeile tickt nach jedem Abbau noch drei Minuten eine Uhr
    // weiter – und sie haelt ueber ihren Abschluss genau den
    // Einbettungsspeicher am Leben, den sie freigeben soll. In der
    // Pruefung fiel es als „A Timer is still pending even after the
    // widget tree was disposed" auf (drei Tests).
    _vorratsDb?.einbettungsvorratLeeren();
    _speicherUhr?.cancel();
    _heimnetzUhr?.cancel();
    _kalenderUhr?.cancel();
    tagestitel.dispose();
    unawaited(_heimnetzAbo?.cancel());
    heimnetz?.schliesse();
    unawaited(_abgleichsAbo?.cancel());
    for (final abo in _vorratAbos) {
      unawaited(abo.cancel());
    }
    unawaited(abgleich?.beende());
    if (verbunden) setzeKachelserver(null, verbunden: false);
    unawaited(beendeRechenhilfe());
    _fortschritt.dispose();
    super.dispose();
  }
}

/// Was aus [LibraryState.sichereVideobild] wurde.
enum Videobildergebnis { gesichert, schonDa, fehlgeschlagen }

/// Wo im Film [position] liegt (0 bis 1, für das Greifen) und wann das
/// war (für das gesicherte Foto).
///
/// Bei einem zugeschnittenen Video ([schnitt]) läuft die geschnittene
/// Fassung: [position] zählt ab dem Schnittanfang, und die Länge ist die
/// des Schnitts. Für die Uhrzeit kommt der Anfang wieder hinzu – sonst
/// trüge ein Bild aus Minute drei die Zeit von Minute eins.
///
/// Mit geändertem Tempo (#542) ist die geschnittene Fassung kürzer oder
/// länger als der Bereich im Original: Eine Sekunde im doppelt so
/// schnellen Video sind zwei im Original. Im Abschnitt einer Zeitlupe
/// (#759) ist sie nur ein Bruchteil.
({double anteil, DateTime wann}) videobildStelle(
  AssetData video,
  VideoTrimData? schnitt,
  Duration position,
) {
  final b = Videobearbeitung.aus(schnitt?.bearbeitungJson);
  final dauer = schnitt != null
      ? b.dauer(schnitt.startSeconds, schnitt.endSeconds)
      : video.durationSeconds;
  final sekunden = position.inMilliseconds / 1000;
  final anteil = dauer == null || dauer <= 0
      ? 0.0
      : (sekunden / dauer).clamp(0.0, 1.0);
  final ab = schnitt == null
      ? position
      : b.stelleImOriginal(position, start: schnitt.startSeconds);
  return (
    anteil: anteil,
    wann: video.fileCreatedAt.add(
      Duration(milliseconds: ab.inMicroseconds ~/ 1000),
    ),
  );
}
