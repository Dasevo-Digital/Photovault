import '../services/aufnahme_datierung.dart';
export '../services/aufnahme_datierung.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:drift/native.dart';
// Nur fuer den Typ der Verbindung in [AppDatabase.bereiteVerbindungVor].
import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../befehle/befehl.dart';

export '../befehle/befehl.dart';
import '../services/erinnerungsfilter.dart';
import '../services/jahresrueckblick.dart' show Jahresaufnahme, Ortsangabe;
import '../services/kalender_bibliothek.dart' show aufnahmenImTermin;
import '../services/kalendertermine.dart' show Termin;
import '../services/entwicklungsvariante.dart';
import '../services/weissabgleich.dart' show temperaturAusFruehererBedeutung;
import 'package:crypto/crypto.dart' show sha256;
import '../services/ki_vokabular_vorgabe.dart' show defaultAiTagVocabulary;
import '../services/aktivitaeten.dart' show istBekannteArt;
import '../services/embedding_codec.dart';
import '../services/embedding_similarity.dart'
    show cosineSimilarity, duplikatPaarSchluessel, meanNormalizedEmbedding;
import '../services/exif_camera.dart';
import '../services/face_threshold.dart';
import '../services/gelaendeebenen.dart';
import '../services/laendernamen.dart' show landAnzeige;
import '../services/library_stats.dart';
import '../services/tageszeit.dart';
import '../services/reisen.dart' show Reiseart, reiseartVorgabe;
import '../services/listenspalten.dart';
import '../services/ortsvorschlag.dart' show Ortsloser, Ortsnachbar;
import '../services/eigene_orte.dart';
import '../services/reverse_geocoder.dart' show ReverseGeocoder;
import '../services/reihenfolge.dart' show Albumsortierung;
import 'rasterzeile.dart';
import 'umstufungskopie.dart';
export 'umstufungskopie.dart'
    show
        Umstufungskopie,
        UmstufungOhneKopie,
        VorigeFassungNichtWiederhergestellt;
import '../services/blur_detection.dart' show blurryScoreThreshold;
import '../services/rasterstufen.dart'
    show
        zeitleisteKachelstufeVorgabe,
        zeitleisteFormVorgabe,
        zeitleisteForm,
        Zeitleistenform;
import '../services/raw_formats.dart' show rawImageExtensions;
import '../services/search_filters.dart';
import '../services/sortierung.dart'
    show
        Rastersortierung,
        rastersortierung,
        rastersortierungVorgabe,
        sortierungSql;
import '../services/stammbaum.dart';
import '../services/verwandtschaftsgrad.dart';
import '../services/videostandbilder.dart'
    show videoZweitblickAb, videostandbildstellen;
import '../services/xmp_regionen.dart';
import '../services/eigenkarte.dart';
import '../services/urheberangaben.dart' show Urheberangaben, Urhebervorlagen;

// **Aufbau (#85).** Diese Bibliothek ist auf Teildateien verteilt: die
// Tabellen unter tabellen/, die Schritte der Migration in migration.dart,
// die Abfragen nach Themen unter abfragen/ – dort als Erweiterungen
// (`extension … on AppDatabase`). In der Klasse selbst bleibt nur, was
// überschrieben wird oder statisch ist. Drei Methoden stehen deshalb dort
// und nicht bei ihrem Thema: insertAsset, assetsByIds und
// autoAnalyzeAfterImportEnabled. Tests überschreiben sie, und eine
// Erweiterung lässt sich nicht überschreiben.
//
// Eine Folge für Aufrufer: Eine Abfrage ist nur sichtbar, wo diese Datei
// importiert ist. Meldet der Analyzer „The method … isn't defined for the
// type 'AppDatabase'“, fehlt `import '…/db/database.dart';`.
part 'database.g.dart';
part 'tabellen/aufnahmen.dart';
part 'tabellen/alben_und_tags.dart';
part 'tabellen/bearbeitung.dart';
part 'tabellen/personen.dart';
part 'tabellen/tiere.dart';
part 'tabellen/heikel.dart';
part 'tabellen/orte.dart';
part 'tabellen/einstellungen.dart';
part 'migration.dart';
part 'kennung_in.dart';
part 'abfragen/aufnahmen.dart';
part 'abfragen/auswahl_und_papierkorb.dart';
part 'abfragen/einstellungen.dart';
part 'abfragen/nachtraege.dart';
part 'abfragen/aufraeumen.dart';
part 'abfragen/auswertungen.dart';
part 'abfragen/orte_und_erinnerungen.dart';
part 'abfragen/serien.dart';
part 'abfragen/formatstapel.dart';
part 'abfragen/kopienstapel.dart';
part 'abfragen/gleiche_aufnahme.dart';
part 'abfragen/bearbeitung.dart';
part 'abfragen/alben_und_tags.dart';
part 'abfragen/albenordnung.dart';
part 'abfragen/eigene_orte.dart';
part 'abfragen/wanderpunkte.dart';
part 'abfragen/vorgaben.dart';
part 'abfragen/ki_vokabular.dart';
part 'abfragen/suchen.dart';
part 'abfragen/personen.dart';
part 'abfragen/tiere.dart';
part 'abfragen/heikel.dart';
part 'abfragen/stammbaum.dart';
part 'abfragen/reisen.dart';
part 'abfragen/aktivitaeten.dart';
part 'abfragen/spuren.dart';
part 'abfragen/einbettungen.dart';
part 'abfragen/sicherung.dart';
part 'abfragen/gesperrter_ordner.dart';

class _SperrWiederholung extends QueryInterceptor {
  Future<T> _wiederhole<T>(Future<T> Function() arbeit) async {
    final uhr = Stopwatch()..start();
    while (true) {
      try {
        return await arbeit();
      } catch (e, stack) {
        if (!_istSperre(e) ||
            uhr.elapsedMilliseconds >= AppDatabase.sperrwartezeitMs) {
          Error.throwWithStackTrace(e, stack);
        }
        final rest = AppDatabase.sperrwartezeitMs - uhr.elapsedMilliseconds;
        await Future<void>.delayed(Duration(milliseconds: rest.clamp(1, 40)));
      }
    }
  }

  // Fehler eines Hintergrund-Isolats können von Drift als entferntes
  // Fehlerobjekt zurückkommen. Dann bleibt der SQLite-Code in der stabilen
  // Textdarstellung erhalten, auch wenn der konkrete Dart-Typ verloren ist.
  bool _istSperre(Object fehler) {
    if (fehler is SqliteException) {
      return fehler.resultCode == 5 || fehler.resultCode == 6;
    }
    final fund = RegExp(r'^SqliteException\((\d+)\):').firstMatch('$fehler');
    final code = fund == null ? null : int.tryParse(fund.group(1)!);
    return code != null && (code & 0xff == 5 || code & 0xff == 6);
  }

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) => _wiederhole(() => executor.runBatched(statements));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _wiederhole(() => executor.runCustom(statement, args));

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _wiederhole(() => executor.runInsert(statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _wiederhole(() => executor.runDelete(statement, args));

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _wiederhole(() => executor.runUpdate(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _wiederhole(() => executor.runSelect(statement, args));
}

/// Der Wert einer Textspalte aus einer Zeile, die eingefügt werden soll –
/// gleich, ob sie als Companion oder roh (aus einem Befehl) kommt.
///
/// Steht hier und nicht zwischen `@DriftDatabase` und der Klasse: Dort
/// hing die Anmerkung an der Funktion, drift fand keine Datenbank mehr
/// und erzeugte stillschweigend nichts.
String _textSpalte(Insertable<Object?> zeile, String spalte) =>
    (zeile.toColumns(false)[spalte]! as Variable<String>).value!;

/// Die Kennung des Schlagworts [name] – aus dem Namen abgeleitet (UUID v5),
/// nicht gezogen. Legen zwei Geräte dasselbe Schlagwort an, eines davon
/// offline, bekommt es überall dieselbe Kennung, und ein Befehl, der auf
/// sie verweist, trifft auf dem Server dieselbe Zeile (Issue #107).
/// Schlagwörter, die schon vorher entstanden sind, behalten ihre.
String schlagwortKennung(String name) =>
    const Uuid().v5(Namespace.url.value, 'photovault:schlagwort:$name');

/// Die Bibliothek hat zuletzt eine neuere Fassung von Photo Vault
/// aufgestuft, als die, die sie gerade öffnet.
///
/// Der Text beginnt mit [kennung], damit die Oberfläche den Fall auch
/// dann erkennt, wenn die Ausnahme das Hintergrund-Isolat nur als Text
/// verlässt.
class NeuereBibliothek implements Exception {
  const NeuereBibliothek({required this.bibliothek, required this.programm});

  static const kennung = 'pv_neuere_bibliothek';

  /// Schema der Bibliothek.
  final int bibliothek;

  /// Schema, das diese Fassung kennt.
  final int programm;

  /// Technisch wie die anderen Kennungen; die Erklärung kommt aus den
  /// Übersetzungen der Oberfläche.
  @override
  String toString() => '$kennung: schema $bibliothek > $programm';
}

/// Ein Vorrat von Einbettungen im Speicher, siehe
/// [AppDatabase.einbettungenImSpeicher].
class _Einbettungsvorrat<T> {
  Map<String, T>? karte;

  /// [AppDatabase.embeddingsGeneration] und die Zahl der Zugänge, als
  /// [karte] entstand.
  int? stand;
  int? zugaenge;

  /// Die Aufnahmen, deren Einbettungen seither dazukamen – nur, solange es
  /// eine Karte gibt oder sie gerade entsteht; sonst lädt das nächste Mal
  /// ohnehin alles.
  final zugang = <String>{};

  /// Solange die Karte geladen oder ergänzt wird.
  Future<void>? arbeit;

  void merke(String id) {
    if (karte != null || arbeit != null) zugang.add(id);
  }

  void leeren() {
    karte = null;
    stand = null;
    zugaenge = null;
    zugang.clear();
  }
}

/// [alle] in Portionen für `isIn`: SQLite nimmt je Anweisung höchstens 32766
/// Werte. Darüber scheiterte zum Beispiel die erste Sicherung einer grossen
/// Bibliothek, nachdem alle Dateien kopiert waren.
Iterable<List<T>> inStuecken<T>(Iterable<T> alle, {int groesse = 10000}) sync* {
  final liste = alle.toList();
  for (var i = 0; i < liste.length; i += groesse) {
    yield liste.sublist(
      i,
      i + groesse < liste.length ? i + groesse : liste.length,
    );
  }
}

@DriftDatabase(
  tables: [
    Assets,
    Albums,
    AlbumAssets,
    Tags,
    AssetTags,
    People,
    Faces,
    FaceMatchFeedback,
    ImageEmbeddings,
    BackupRecords,
    PrivacySettings,
    BackupSettings,
    SavedSearches,
    TrashSettings,
    DuplikatAusnahmen,
    CameraPresets,
    CameraPresetTags,
    DevelopSettings,
    DevelopHistory,
    DevelopVariants,
    DevelopVariantFiles,
    VideoTrims,
    DevelopMasks,
    RestoreJobs,
    AppSettings,
    AiTagVocabulary,
    AutomationRules,
    AutomationRuleTags,
    DevelopPresets,
    ExportPresets,
    PersonBeziehungen,
    Lebensereignisse,
    Reisen,
    ReiseAufnahmen,
    Reisetagnotizen,
    VerworfeneReisen,
    Ortsmarken,
    Aktivitaeten,
    AktivitaetAufnahmen,
    VerworfeneAktivitaeten,
    Spuren,
    Spurpunkte,
    VerworfeneSerien,
    VerworfeneOrtsvorschlaege,
    Videoeinbettungen,
    Ergebnisherkunft,
    Wanderpunkte,
    Wanderabfragen,
    VerworfeneDokumente,
    AufraeumBehalten,
    GemerkteErinnerungen,
    Aufgabenlaeufe,
    Beschriftungsvorschlaege,
    AlbumOrdner,
    EigeneOrte,
    Tiere,
    Tierfunde,
    TrotzdemGeteilt,
    FreigabeAusnahmen,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Die Termine aus dem Familienkalender (#763), die die Suche kennt
  /// ([VokabularAbfragen.textfundstellen]). Sie stehen nicht in der
  /// Datenbank, sondern neben ihr oder auf dem Server (siehe
  /// kalenderquellen.dart); wer sie lädt – der Rechner, das Telefon, der
  /// Server je Konto –, legt sie hier ab.
  List<Termin> kalendertermine = const [];

  /// Wer erfährt, dass ein Befehl ausgeführt wurde – und was er lieferte.
  ///
  /// Mit dem Ergebnis, weil der Server danach die Ausschnitte gelöschter
  /// Gesichter von der Platte räumt: Ihr Pfad steht nach dem Befehl in
  /// keiner Zeile mehr, und aus der Kennung lässt er sich nicht ableiten,
  /// seit neu gezeichnete Ausschnitte einen eigenen Namen tragen (#459).
  final befehlsbeobachter =
      <void Function(Befehl<Object?> befehl, Object? ergebnis)>[];

  /// Im verbundenen Betrieb (Issue #86, Stufe 2): Statt einen Befehl nur
  /// anzuwenden, nimmt der Abgleich ihn vorweg und stellt ihn in die
  /// Warteschlange zum Server (siehe `Abgleich`).
  Future<T> Function<T>(Befehl<T> befehl)? umleitung;

  /// Führt eine Änderung durch den Nutzer aus (siehe [Befehl]): wendet
  /// sie hier an – im verbundenen Betrieb über [umleitung] –, meldet sie
  /// danach [befehlsbeobachter] und gibt zurück, was die Änderung liefert.
  Future<T> fuehreAus<T>(Befehl<T> befehl) async {
    final u = umleitung;
    final ergebnis = u == null ? await befehl.anwenden(this) : await u(befehl);
    for (final beobachter in befehlsbeobachter) {
      beobachter(befehl, ergebnis);
    }
    return ergebnis;
  }

  /// Wird bei jeder Mutation erhöht, die das Ergebnis von [allEmbeddings]
  /// verändern könnte (neues/aktualisiertes Embedding, Papierkorb/
  /// Wiederherstellen, endgültiges Löschen, Sperren/Entsperren) – LibraryState
  /// nutzt das als billigen "ist mein gecachtes allEmbeddings()-Ergebnis noch
  /// aktuell?"-Check, ohne bei jeder Suche erneut alle Embeddings (oft
  /// hunderte MB bei großen Bibliotheken) aus der DB laden zu müssen.
  int _embeddingsGeneration = 0;
  int get embeddingsGeneration => _embeddingsGeneration;

  /// Siehe [EinbettungsAbfragen.nimmNeueEinbettungen].
  final _neueEinbettungen = <String>{};

  /// Wie oft [_embeddingsGeneration] nur stieg, weil Einbettungen einer
  /// Aufnahme dazukamen oder ersetzt wurden ([EinbettungsAbfragen.saveEmbedding],
  /// [EinbettungsAbfragen.setzeVideoeinbettungen]). Daran sieht der Vorrat,
  /// ob er sich ergänzen lässt (#645, siehe [einbettungenImSpeicher]).
  int _einbettungsZugaenge = 0;

  /// Für Änderungen, die an den Abfragen vorbei geschrieben werden: Der
  /// Abgleich übernimmt die Zeilen des Servers als fertige Zeilen
  /// (`Protokoll.wendeAn`), auch neue Einbettungen und Aufnahmen, die ein
  /// anderes Gerät in den Papierkorb gelegt oder gesperrt hat.
  void einbettungenVeraendert() => _embeddingsGeneration++;

  // ---------------------------------------------------------------------
  // Einbettungsvorrat
  // ---------------------------------------------------------------------

  /// Wie lange die Einbettungen nach der letzten Nutzung im Speicher
  /// bleiben. Jede Nutzung schiebt die Freigabe hinaus.
  static const einbettungsvorratRuhe = Duration(minutes: 3);

  final _vorratBild = _Einbettungsvorrat<Float32List>();
  final _vorratVideo = _Einbettungsvorrat<List<Float32List>>();
  Timer? _vorratUhr;

  /// Zählt [einbettungsvorratLeeren] – ein Laden, das davor begann, legt
  /// sein Ergebnis danach nicht mehr ab.
  int _vorratEpoche = 0;

  /// [allEmbeddings], aber einmal geladen und danach aus dem Speicher –
  /// für die Inhaltssuche, „Ähnliche Fotos“ und die Duplikatsuche.
  ///
  /// Am Rechner gab es das schon lange (in der `LibraryState`); Server und
  /// Telefon luden dagegen bei **jeder** Suche alle Einbettungen neu aus
  /// der Datenbank: an 45.000 künstlichen Aufnahmen 116 von 250 ms je
  /// Inhaltssuche. Jetzt haben alle drei denselben Vorrat.
  ///
  /// Ob er noch stimmt, sagt [embeddingsGeneration]: Jede Änderung, die
  /// das Ergebnis verschieben kann, zählt den Stand hoch – eine neue
  /// Einbettung, Papierkorb, Sperren, endgültiges Löschen und die Zeilen
  /// aus dem Abgleich ([einbettungenVeraendert]). Ein Stern dagegen nicht.
  ///
  /// **Neue Einbettungen ergänzen ihn (#645).** Bis 3.87 lud er nach jeder
  /// einzelnen neuen Einbettung alles neu; während einer Auswertung (Import
  /// vom Handy, Rechenhilfe) lud also jede Suche alle Vektoren. Kamen seit
  /// dem Laden nur Einbettungen hinzu, holt er jetzt nur diese nach. Alles
  /// andere – Papierkorb, Sperren, Löschen, der Abgleich – baut ihn neu
  /// auf: Was dort herausfällt, weiss nur die Datenbank.
  ///
  /// Die Karte gehört allen Aufrufern zusammen – nicht verändern. Eine
  /// Ergänzung legt eine neue Karte an.
  Future<Map<String, Float32List>> einbettungenImSpeicher() => _ausVorrat(
    _vorratBild,
    allEmbeddings,
    (basis, ids) async =>
        Map.of(basis)..addAll(await _sichtbareEinbettungenFuer(ids)),
  );

  /// [alleVideoeinbettungen] mit demselben Vorrat und derselben
  /// Gültigkeitsprüfung wie [einbettungenImSpeicher].
  Future<Map<String, List<Float32List>>> videoeinbettungenImSpeicher() =>
      _ausVorrat(_vorratVideo, alleVideoeinbettungen, (basis, ids) async {
        final neu = await _sichtbareVideoeinbettungenFuer(ids);
        // Ein neuer Lauf über ein Video ersetzt seine Standbilder ganz.
        return Map.of(basis)
          ..removeWhere((id, _) => ids.contains(id))
          ..addAll(neu);
      });

  /// Der Vorrat [v] – unverändert, ergänzt um die Einbettungen, die seit
  /// dem Laden dazukamen ([ergaenze]), oder neu geladen ([alle]).
  Future<Map<String, T>> _ausVorrat<T>(
    _Einbettungsvorrat<T> v,
    Future<Map<String, T>> Function() alle,
    Future<Map<String, T>> Function(Map<String, T> basis, Set<String> ids)
    ergaenze,
  ) async {
    _planeVorratsfreigabe();
    // Einer nach dem anderen: Eine Ergänzung baut auf dem Stand davor auf,
    // und was während des Ladens dazukommt, gehört zum nächsten Mal.
    while (v.arbeit != null) {
      await v.arbeit;
    }
    final stand = _embeddingsGeneration;
    final zugaenge = _einbettungsZugaenge;
    final basis = v.karte;
    if (basis != null && v.stand == stand) return basis;
    final nurZugang =
        basis != null && stand - v.stand! == zugaenge - v.zugaenge!;
    final ids = Set.of(v.zugang);
    v.zugang.clear();
    // Nur Zugänge des anderen Vorrats (Videos statt Bilder oder umgekehrt):
    // Die Karte bleibt dieselbe.
    if (nurZugang && ids.isEmpty) {
      v
        ..stand = stand
        ..zugaenge = zugaenge;
      return basis;
    }
    final epoche = _vorratEpoche;
    final fertig = Completer<void>();
    v.arbeit = fertig.future;
    try {
      final neu = nurZugang ? await ergaenze(basis, ids) : await alle();
      if (epoche == _vorratEpoche) {
        v
          ..karte = neu
          ..stand = stand
          ..zugaenge = zugaenge;
      }
      return neu;
    } catch (_) {
      // Die gemerkten Zugänge sind fort – beim nächsten Mal ganz neu.
      v.karte = null;
      rethrow;
    } finally {
      v.arbeit = null;
      fertig.complete();
    }
  }

  /// Gibt den Vorrat sofort frei und hält seine Uhr an.
  void einbettungsvorratLeeren() {
    _vorratUhr?.cancel();
    _vorratUhr = null;
    _vorratEpoche++;
    _vorratBild.leeren();
    _vorratVideo.leeren();
  }

  void _planeVorratsfreigabe() {
    _vorratUhr?.cancel();
    _vorratUhr = Timer(einbettungsvorratRuhe, einbettungsvorratLeeren);
  }

  @override
  Future<void> close() {
    // Die Uhr hielte sonst über ihren Abschluss die geschlossene Datenbank
    // samt Vorrat noch drei Minuten fest.
    einbettungsvorratLeeren();
    return super.close();
  }

  @override
  int get schemaVersion => aktuelleSchemaVersion;

  static const aktuelleSchemaVersion = 113;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createKalenderIndex();
      await _createPerformanceIndices(m);
      await _createIndicesV14(m);
      await _createIndicesV48(m);
      await _createIndicesV51(m);
      await _createIndicesV54(m);
      await _createIndicesV55(m);
      await _createAssetSearchFts();
      await _seedAiTagVocabulary();
    },
    // Die Schritte stehen in [Migrationsschritte.stufeAuf].
    onUpgrade: (m, from, to) async {
      // drift ruft onUpgrade bei jeder abweichenden Nummer auf, auch wenn
      // die Bibliothek neuer ist, und schreibt danach still die kleinere
      // zurück. Die nächste neuere Fassung hielte die Bibliothek dann für
      // alt und liefe Schritte noch einmal, die schon gelaufen sind – wer
      // nicht wiederholbar ist (etwa 80, 88, 89, 90, 93), bricht ab oder
      // verdoppelt. Ohne Rücksprung bleibt die Nummer stehen.
      if (from > to) {
        throw NeuereBibliothek(bibliothek: from, programm: to);
      }
      await stufeAuf(m, from, to);
    },
    // Nach onCreate und onUpgrade, bei jedem Öffnen: Indizes und Auslöser
    // des Volltextindex ohne eigene Schemastufe (siehe [indizesOhneStufe]
    // und [suchindexOhneStufe]).
    beforeOpen: (_) async {
      await indizesOhneStufe();
      await suchindexOhneStufe();
      await statistikPflegen();
    },
  );

  /// Öffnet (bzw. legt beim ersten Start an) die SQLite-Datei der
  /// Bibliothek in [libraryRoot].
  ///
  /// Wo die Bibliothek liegt, weiss die App (`LibraryLocation`), nicht die
  /// Datenbank – so öffnet ein Server seine Bibliotheken auf demselben Weg.
  ///
  /// Mit [kopieVorUmstufung] legt es vor dem Umstufen eines älteren Schemas
  /// eine geprüfte Kopie daneben ([Umstufungskopie], #789); [beiKopie]
  /// erfährt, wann sie beginnt.
  static Future<AppDatabase> open(
    Directory libraryRoot, {
    bool kopieVorUmstufung = false,
    void Function(int stufe)? beiKopie,
  }) async {
    await libraryRoot.create(recursive: true);
    final dbFile = File(p.join(libraryRoot.path, 'library.sqlite'));
    AppDatabase baue() => AppDatabase(
      mitSperrwartezeit(
        NativeDatabase.createInBackground(dbFile, setup: bereiteVerbindungVor),
      ),
    );
    if (kopieVorUmstufung) {
      return oeffneMitKopie(dbFile, baue, beiKopie: beiKopie);
    }
    return _oeffneGleich(baue());
  }

  /// Sichert [datei] vor dem Umstufen ([Umstufungskopie.sichere]) und
  /// öffnet sie dann mit der Datenbank aus [baue] – für die App und die
  /// Bibliotheken des Servers, die ihre Verbindung anders einrichten.
  static Future<AppDatabase> oeffneMitKopie(
    File datei,
    AppDatabase Function() baue, {
    void Function(int stufe)? beiKopie,
  }) async {
    await Umstufungskopie.sichere(
      datei,
      ziel: aktuelleSchemaVersion,
      beiKopie: beiKopie,
    );
    final db = await _oeffneGleich(baue());
    await Umstufungskopie.abgeschlossen(datei);
    return db;
  }

  // Gleich öffnen statt bei der ersten Abfrage: Scheitert die Migration
  // (etwa an [NeuereBibliothek]), soll das vor allem anderen auffallen,
  // was danach Dateien der Bibliothek anfasst.
  static Future<AppDatabase> _oeffneGleich(AppDatabase db) async {
    try {
      await db.customSelect('SELECT 1').get();
    } catch (_) {
      await db.close();
      rethrow;
    }
    return db;
  }

  /// Ergänzt SQLites native Wartezeit um Wiederholungen für Plattformen, auf
  /// denen der gebündelte Treiber `busy_timeout` bei einzelnen Sperrarten
  /// vorzeitig mit `SQLITE_BUSY` oder `SQLITE_LOCKED` beendet.
  static QueryExecutor mitSperrwartezeit(QueryExecutor executor) =>
      executor.interceptWith(_SperrWiederholung());

  /// Wie lange auf eine belegte Datenbank gewartet wird, bevor
  /// aufgegeben wird.
  ///
  /// **SQLites Vorgabe ist null** – wer auf eine gesperrte Datei trifft,
  /// bekommt sofort „database is locked" und keinen zweiten Versuch. Das
  /// ist so lange folgenlos, wie genau ein Prozess die Datei anfasst, und
  /// genau das ist nicht zugesichert: Nichts in diesem Programm hindert
  /// jemanden daran, es zweimal zu starten (auf dem Windows-Prüfrechner
  /// liefen zwei Fassungen stundenlang nebeneinander), und ein
  /// Sicherungsdienst, ein Synchronisationsordner oder ein Blick mit dem
  /// `sqlite3`-Werkzeug halten die Sperre ebenfalls kurz.
  ///
  /// Gemessen an zwei Prozessen, die gleichzeitig 400 Zeilen schreiben:
  ///
  /// ```
  /// ohne Wartezeit    734 von 800 Schreibvorgängen scheitern
  /// 5 Sekunden          0 von 800, zusammen 170 ms
  /// ```
  ///
  /// Fünf Sekunden sind lang genug für jede Schreibfolge, die dieses
  /// Programm kennt, und kurz genug, dass eine wirklich klemmende
  /// Datenbank nicht als Aufhänger erscheint.
  static const int sperrwartezeitMs = 5000;

  /// Was an jeder frisch geöffneten Verbindung eingestellt gehört.
  ///
  /// Öffentlich, damit die Prüfstände dieselbe Einstellung bekommen wie
  /// der Betrieb – eine Einstellung, die nur im Betrieb gilt, ist eine,
  /// die nie geprüft wird.
  static void bereiteVerbindungVor(Database db) {
    db.execute('PRAGMA busy_timeout = $sperrwartezeitMs');
  }

  // -----------------------------------------------------------------------
  // Assets / Timeline
  // -----------------------------------------------------------------------

  Future<void> insertAsset(AssetsCompanion asset) => into(assets).insert(asset);

  Future<List<AssetData>> assetsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final byId = <String, AssetData>{};
    for (final stueck in inStuecken(ids)) {
      for (final r in await (select(
        assets,
      )..where((t) => t.id.isIn(stueck))).get()) {
        byId[r.id] = r;
      }
    }
    // Reihenfolge der übergebenen IDs beibehalten (z.B. Ranking nach Ähnlichkeit).
    return ids.map((id) => byId[id]).whereType<AssetData>().toList();
  }

  /// Welche von [ids] noch in eine Trefferliste gehören – weder im
  /// Papierkorb noch gesperrt –, in der übergebenen Reihenfolge.
  ///
  /// Für Listen, die einmal gesucht und dann gehalten werden: die Suche am
  /// Rechner und auf dem Telefon. Wer dort ein Foto löschte, sah es
  /// weiter in den Treffern, bis er neu suchte (#235) – die Suche selbst
  /// lässt den Papierkorb aus, die gehaltene Liste wusste davon nichts.
  Future<List<String>> nochSuchbar(List<String> ids) async {
    final bleiben = <String>{};
    for (var i = 0; i < ids.length; i += 5000) {
      final stueck = ids.sublist(
        i,
        i + 5000 < ids.length ? i + 5000 : ids.length,
      );
      final abfrage = selectOnly(assets)
        ..addColumns([assets.id])
        ..where(
          assets.id.isIn(stueck) &
              assets.isTrashed.equals(false) &
              assets.isLocked.equals(false),
        );
      for (final z in await abfrage.get()) {
        bleiben.add(z.read(assets.id)!);
      }
    }
    return [
      for (final id in ids)
        if (bleiben.contains(id)) id,
    ];
  }

  // ---------------------------------------------------------------------
  // Datenströme, die einen Schwall aushalten
  // ---------------------------------------------------------------------

  /// Wie viel Zeit zwischen zwei Durchläufen derselben Abfrage mindestens
  /// liegt, wenn die Änderungen nicht aufhören.
  ///
  /// Nicht kürzer, weil sonst wenig gespart wäre; nicht länger, weil ein
  /// Hintergrundlauf sonst zu lange ein veraltetes Raster stehen liesse.
  @visibleForTesting
  static const drosselfenster = Duration(milliseconds: 400);

  Future<bool> autoAnalyzeAfterImportEnabled() async {
    final row = await (select(
      appSettings,
    )..where((t) => t.id.equals(0))).getSingleOrNull();
    return row?.autoAnalyzeAfterImport ?? true;
  }
}

extension AufnahmeKalender on AssetData {
  AufnahmeDatierung? get kalenderdatierung {
    if (datumVon == null || datumBis == null || datumGenauigkeit == null) {
      return null;
    }
    return AufnahmeDatierung.aus({
      'von': datumVon!.toUtc().toIso8601String().substring(0, 10),
      'bis': datumBis!.toUtc().toIso8601String().substring(0, 10),
      'genauigkeit': datumGenauigkeit,
      'quelle': datumQuelle,
      'hinweis': datumHinweis,
    });
  }

  DateTime get anzeigeDatum =>
      datumVon == null ? fileCreatedAt : kalenderAnker(datumVon!);
}
