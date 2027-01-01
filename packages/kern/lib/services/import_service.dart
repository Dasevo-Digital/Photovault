import 'dart:async';
import 'package:sqlite3/sqlite3.dart' show SqliteException;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:exif/exif.dart';
import '../berechne.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../db/database.dart';
import 'asset_display_path.dart' show ansichtsbildZusatz;
import 'cr3_gps.dart';
import 'dateikennung.dart';
import 'exif_camera.dart';
import 'exif_gps.dart';
import 'gain_map.dart';
import 'gleiche_aufnahme.dart';
import 'namensdatum.dart';
import 'pruefsumme.dart';
import 'bildwerkzeuge.dart';
import 'dateikopf.dart';
import 'jpeg_ohne_angaben.dart';
import 'raw_formats.dart';
import 'raw_identify_parser.dart';
import 'storage_paths.dart';
import 'urheberangaben.dart';
import 'video_gps.dart';
import 'videoformate.dart';
import 'video_metadaten.dart';
import 'zeitversatz.dart';

const _imageExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.heic',
  '.heif',
  '.avif',
  '.avifs',
  '.jxl',
  '.webp',
  '.gif',
  '.bmp',
  '.tiff',
  '.psd',
  ...rawImageExtensions,
};

/// Siehe videoformate.dart (#232).
final _videoExtensions = videoEndungen;

/// Alle Endungen, die der Import annimmt (klein, mit Punkt) – für
/// Dateiauswahl-Dialoge, damit dort dieselbe Liste gilt wie hier.
final unterstuetzteEndungen = {..._imageExtensions, ...videoEndungen};

/// Formate, die `package:image` liest, Flutter aber nicht anzeigt: Sie
/// bekommen beim Import immer eine JPEG-Vorschau, so wie HEIC und RAW.
/// Photoshop-Dateien führt die Kamerarolle eines iPhones durchaus; ohne
/// Vorschau zeigte jeder Betrachter nur die Miniatur.
const nurMitVorschau = {'.psd'};

/// Ob der Import eine Datei dieses Namens überhaupt annimmt – nach der
/// Endung. Der Server fragt das, bevor ein Telefon ein Byte hochlädt.
bool unterstuetztesFormat(String name) {
  final ext = p.extension(name).toLowerCase();
  return _imageExtensions.contains(ext) || _videoExtensions.contains(ext);
}

/// Dekodieren + Verkleinern + JPEG-Encodieren eines Thumbnails sind reine,
/// aber für große Fotos spürbar CPU-intensive Operationen (oft 100+ ms) –
/// als Top-Level-Funktion über `berechne()` in einem Hintergrund-Isolate
/// ausgeführt (siehe [ImportService.generateThumbnailAndPreview]/
/// [ImportService.generateVideoThumbnail]), statt beim Import oder
/// Backfill vieler Fotos den Haupt-Isolate (und damit die UI) zu blockieren.
/// Gibt `null` zurück, wenn die Bytes nicht dekodierbar sind.
/// Kantenlänge, in der das Standbild eines Videos geholt wird.
///
/// Dieselbe Zahl wie bei den Vorschauen für HEIC und RAW – aus demselben
/// Grund: Darauf laufen Gesichtserkennung, Texterkennung, CLIP und die
/// Bildbeschreibung. Die Miniatur (400 Punkte) entsteht daraus und nicht
/// umgekehrt.
const int videoStandbildKante = 2048;

({Uint8List jpegBytes, int width, int height})? decodeAndResizeThumbnail(
  Uint8List bytes,
) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) return null;

  final thumb = img.copyResize(
    decoded,
    width: decoded.width >= decoded.height ? miniaturKante : null,
    height: decoded.height > decoded.width ? miniaturKante : null,
  );
  return (
    jpegBytes: jpegOhneAngaben(thumb, quality: 80),
    width: decoded.width,
    height: decoded.height,
  );
}

/// Wie [decodeAndResizeThumbnail], dazu eine Vorschau bis [vorschauKante]
/// Punkte – für Formate, die Flutter nicht selbst anzeigt
/// ([nurMitVorschau]), wenn kein nativer Wandler da ist. Ein Dekodieren
/// für beides; das Original kann gross sein.
({Uint8List jpegBytes, int width, int height, Uint8List vorschau})?
decodeAndResizeThumbnailMitVorschau(Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) return null;
  final quer = decoded.width >= decoded.height;
  final vorschau =
      decoded.width <= vorschauKante && decoded.height <= vorschauKante
      ? decoded
      : img.copyResize(
          decoded,
          width: quer ? vorschauKante : null,
          height: quer ? null : vorschauKante,
        );
  final thumb = img.copyResize(
    decoded,
    width: quer ? 400 : null,
    height: quer ? null : 400,
  );
  return (
    jpegBytes: jpegOhneAngaben(thumb, quality: 80),
    width: decoded.width,
    height: decoded.height,
    vorschau: jpegOhneAngaben(vorschau, quality: 90),
  );
}

/// Die längere Kante einer Miniatur.
const int miniaturKante = 400;

/// Die längere Kante einer Vorschau – dieselbe wie bei HEIC und RAW.
///
/// Mehr als jeder Bildschirm eines Telefons oder Tablets (bis 2868 Punkte):
/// Die Vorschau ist damit schon scharf, und die volle Auflösung braucht es
/// nur beim Zoomen (#332). Bis 3.59 waren es 2048 Punkte; davon wurden die
/// Fotos weich und erst Sekunden später scharf.
const int vorschauKante = 3000;

/// Ab welcher Grösse ein JPEG am Server ein Ansichtsbild bekommt (#333,
/// siehe `hatAnsichtsbild`).
///
/// Ein Ansichtsbild mit [vorschauKante] Punkten misst bei Qualität 90 etwa
/// 1,5 bis 2,5 MB. Bei einem JPEG von 3 MB spart es kaum ein Drittel und
/// läge doch als zweite Datei auf dem Server. Ab 4 MB halbiert es
/// mindestens, was der Betrachter laden muss; bei einer Kamera mit 24
/// Megapixeln (8 bis 20 MB) ist es ein Fünftel bis ein Zehntel.
const int ansichtsbildAb = 4 * 1024 * 1024;

/// Ob ein JPEG von [bytes] Bytes und [breite] × [hoehe] Pixeln ein
/// Ansichtsbild bekommt: nur, wenn es grösser ist als [ansichtsbildAb] und
/// an einer Seite länger als [vorschauKante]. Ein kürzeres wäre im
/// Ansichtsbild so gross wie im Original, und der Betrachter holte beim
/// Zoomen dasselbe Bild ein zweites Mal.
bool lohntAnsichtsbild(int bytes, int? breite, int? hoehe) =>
    bytes > ansichtsbildAb &&
    ((breite ?? 0) > vorschauKante || (hoehe ?? 0) > vorschauKante);

enum ImportOutcome { imported, duplicateSkipped, failed }

class ImportResult {
  final String filePath;
  final ImportOutcome outcome;
  final String? error;

  /// Die Ausnahme, an der der Import scheiterte, so wie sie kam.
  ///
  /// **Warum neben [error].** [error] ist Text für Protokolle und für die
  /// Antwort des Servers. Die Oberfläche übersetzt aber bekannte Gründe
  /// anhand der Ausnahme (`importFehlertext`); aus „FormatException:
  /// pv_import_quelle_geaendert“ als Text wurde dort kein Satz (IMP-028).
  final Object? grund;
  final String? assetId;

  /// Die Prüfsumme der Datei, wo der Import sie kennt – beim Import und
  /// bei einer Dublette gleicher Bytes. Der Importplan rechnet sie nur
  /// noch, wo es eine Dublette geben kann (#677); die Quittung bekommt sie
  /// hierüber nachgereicht.
  final String? pruefsumme;

  /// Ob derselbe Import später gelingen kann (#316), siehe
  /// [importFehlerVoruebergehend].
  final bool voruebergehend;
  ImportResult(
    this.filePath,
    this.outcome, {
    this.error,
    this.grund,
    this.assetId,
    this.pruefsumme,
    this.voruebergehend = false,
  });
}

/// Ob ein neuer Versuch mit derselben Datei Aussicht hat: eine Platte, die
/// gerade voll oder nicht erreichbar ist, eine beschäftigte Datenbank, ein
/// Werkzeug, das nicht rechtzeitig fertig wurde. Eine Datei, die sich nicht
/// lesen lässt (`FormatException`), scheitert beim zweiten Mal genauso.
bool importFehlerVoruebergehend(Object e) {
  if (e is FileSystemException || e is TimeoutException) return true;
  if (e is SqliteException) {
    // SQLITE_BUSY, LOCKED, IOERR und FULL; die Grundcodes stehen im
    // unteren Byte.
    return const {5, 6, 10, 13}.contains(e.resultCode & 0xff);
  }
  return false;
}

/// Ergebnis der Thumbnail-/Vorschau-Erzeugung für ein einzelnes Bild bzw.
/// Video. [durationSeconds] ist nur für Videos gesetzt.
class ThumbnailResult {
  final String? thumbnailRelativePath;
  final String? previewRelativePath;
  final int? width;
  final int? height;
  final double? durationSeconds;
  const ThumbnailResult({
    this.thumbnailRelativePath,
    this.previewRelativePath,
    this.width,
    this.height,
    this.durationSeconds,
  });

  bool get hasThumbnail => thumbnailRelativePath != null;
}

/// Übernimmt Dateien von der Festplatte in die verwaltete Bibliothek:
/// Prüfsumme berechnen (Duplikate überspringen), Datei in `originals/`
/// kopieren, Thumbnail erzeugen, EXIF-Aufnahmedatum lesen und einen
/// Datenbank-Eintrag anlegen.
/// Die Grösse einer Aufnahme: aus ihrem Dateikopf, wenn er eine angibt,
/// die zu der gewandelten Vorschau ([breite] × [hoehe]) passt – gleiches
/// Seitenverhältnis, nicht kleiner. Sonst die der Vorschau.
///
/// Die Probe hält einen falsch gelesenen Kopf fern: Eine Rohdatei, deren
/// grösstes eingebettetes Bild nur eine kleine Vorschau ist, gäbe sonst
/// eine kleinere Zahl als die, die schon dasteht.
(int?, int?) echteMasse(File datei, int? breite, int? hoehe) {
  if (breite == null || hoehe == null || breite <= 0 || hoehe <= 0) {
    return (breite, hoehe);
  }
  final kopf = leseOriginalmasse(datei);
  if (kopf == null) return (breite, hoehe);
  final vorher = breite / hoehe, nachher = kopf.breite / kopf.hoehe;
  final passt =
      (vorher - nachher).abs() / vorher < 0.03 &&
      kopf.breite * kopf.hoehe >= breite * hoehe;
  return passt ? (kopf.breite, kopf.hoehe) : (breite, hoehe);
}

class ImportDateiangaben {
  const ImportDateiangaben({
    required this.pfad,
    required this.pruefsumme,
    required this.bytes,
    required this.datum,
    required this.datumGeschaetzt,
    required this.istBild,
    this.geaendert,
    this.breite,
    this.laenge,
    this.kamera,
    this.modell,
  });
  final DateTime? geaendert;
  final String pfad;

  /// `null`, wo die Prüfung sie nicht gerechnet hat (#677, siehe
  /// [ImportService.untersucheDatei]): Dann entsteht sie beim Kopieren,
  /// und die Datei wird nur einmal ganz gelesen.
  final String? pruefsumme;
  final int bytes;
  final DateTime datum;
  final bool datumGeschaetzt, istBild;
  final double? breite, laenge;
  final String? kamera, modell;
}

class ImportService {
  /// [bildwerkzeuge] ist der Weg der Plattform zu Pixeln und
  /// Aufnahmewerten; ohne Angabe gilt [Bildwerkzeuge.standard].
  ImportService(
    this._db,
    this._paths, {
    Bildwerkzeuge? bildwerkzeuge,
    this.ansichtsbilder = false,
  }) : _bild = bildwerkzeuge ?? Bildwerkzeuge.standard;

  final AppDatabase _db;
  final StoragePaths _paths;
  final Bildwerkzeuge _bild;

  /// Ob grosse JPEG ein Ansichtsbild bekommen (#333, siehe
  /// [erzeugeAnsichtsbild]). Nur am Server: Dort holen Handy und Browser
  /// jedes Foto über das Netz. Am Rechner liegt das Original auf der Platte,
  /// und eine zweite Datei je Foto kostete dort nur Platz.
  final bool ansichtsbilder;
  final _uuid = const Uuid();

  bool isSupported(String filePath) => unterstuetztesFormat(filePath);

  /// Mit [ausDerKamerarolle] gilt eine Datei auch dann als Dublette, wenn
  /// dieselbe Aufnahme mit anderen Bytes schon da ist (#516, siehe
  /// [gleicheAufnahmeWie]); das Ergebnis nennt sie dann in
  /// [ImportResult.assetId]. Nur für Originale, die ein Telefon aus seiner
  /// Kamerarolle schickt.
  Future<ImportResult> importFile(
    String filePath, {
    String? erwartetePruefsumme,
    ImportDateiangaben? erwarteteAngaben,
    Future<void> Function(String assetId)? beiEintrag,
    bool ausDerKamerarolle = false,
  }) => _importFile(
    filePath,
    erwartetePruefsumme: erwartetePruefsumme,
    erwarteteAngaben: erwarteteAngaben,
    beiEintrag: beiEintrag,
    ausDerKamerarolle: ausDerKamerarolle,
  );

  Future<ImportResult> importReferenz(
    String filePath, {
    required String referenzPfad,
    String? erwartetePruefsumme,
  }) => _importFile(
    filePath,
    referenzPfad: referenzPfad,
    erwartetePruefsumme: erwartetePruefsumme,
  );

  Future<ImportResult> _importFile(
    String filePath, {
    String? referenzPfad,
    String? erwartetePruefsumme,
    ImportDateiangaben? erwarteteAngaben,
    Future<void> Function(String assetId)? beiEintrag,
    bool ausDerKamerarolle = false,
  }) async {
    String? pruefsumme;
    String? unvollstaendigeAssetId;
    File? unvollstaendigesOriginal;
    var datenbankEintragGespeichert = false;
    try {
      final ext = p.extension(filePath).toLowerCase();
      if (!_imageExtensions.contains(ext) && !_videoExtensions.contains(ext)) {
        return ImportResult(
          filePath,
          ImportOutcome.failed,
          error: 'Nicht unterstütztes Format',
        );
      }
      erwartetePruefsumme ??= erwarteteAngaben?.pruefsumme;
      final sourceFile = File(filePath);
      Future<void> pruefeQuelle() async {
        if (erwarteteAngaben == null) return;
        final stat = await sourceFile.stat();
        if (stat.type != FileSystemEntityType.file ||
            stat.size != erwarteteAngaben.bytes ||
            (erwarteteAngaben.geaendert != null &&
                stat.modified != erwarteteAngaben.geaendert)) {
          throw const FormatException('pv_import_quelle_geaendert');
        }
      }

      await pruefeQuelle();
      // **Die Bytes schlagen den Namen.** In der Prüfbibliothek trugen 31
      // von 440 als Video geführten Aufnahmen in Wahrheit ein JPEG oder
      // HEIC – Standbilder, die unter einem `.mov`-Namen ankamen. Als
      // Video geführt fielen sie aus jeder Auswertung heraus (23 Abfragen
      // filtern `type = 'IMAGE'`), ihr Ort wurde nie gelesen, und die
      // Vollbildansicht setzte einen Abspieler davor, der nichts
      // abspielen konnte.
      //
      // Geprüft wird nur diese eine Richtung: [inhaltskennung] beantwortet
      // die Frage „welches BILDformat" und schweigt zu Videomarken. Ein
      // Name, der ein Bild behauptet, bleibt deshalb unangetastet – dort
      // gäbe es kein Signal, das widerspräche.
      final istBildNachName = _imageExtensions.contains(ext);
      var bildformatDesInhalts = istBildNachName
          ? null
          : await inhaltskennung(sourceFile, null);
      final isImage =
          erwarteteAngaben?.istBild ??
          (istBildNachName || bildformatDesInhalts != null);

      // **Einmal hashen statt zweimal** (#536). Bisher: die Quelle hashen,
      // nach Dubletten fragen, kopieren und die Kopie ein zweites Mal ganz
      // lesen und hashen – denn in die Bibliothek darf nur, was geprüft
      // ist, auch wenn die Quelle dazwischen ausgetauscht wurde
      // (`pv_import_quelle_geaendert`). Jetzt rechnet das Kopieren die
      // Prüfsumme der geschriebenen Bytes mit ([kopiereMitPruefsumme]);
      // das gibt dieselbe Gewissheit ohne zweites Lesen.
      //
      // Vorher gehasht wird nur noch, wo die Dublettenfrage es braucht –
      // sie muss VOR dem Kopieren beantwortet sein, sonst kopierte eine fast
      // schon eingelesene Speicherkarte jede Dublette erst in die
      // Bibliothek:
      // * Ist die Prüfsumme angesagt (Importplan, Server, Sicherung), fragt
      //   sie selbst nach Dubletten; die Datei wird nur gelesen, wenn es
      //   eine gibt, um die Ansage zu bestätigen.
      // * Sonst schliesst die Grösse aus: Liegt keine Aufnahme mit genau
      //   so vielen Bytes in der Bibliothek, kann es keine Dublette sein.
      // * Eine Referenz bleibt, wo sie ist, und wird wie bisher vorher
      //   und nachher gelesen.
      // Alles in eigenen Isolaten: Am Rechner war es bis hierher die
      // Oberfläche, die rechnete.
      //
      // Der zweite Durchgang schützte auch die Angaben: Datum, Kamera und
      // Ort kamen aus der Quelle, und hätte die sich nach dem ersten Hash
      // geändert, wäre der Import gescheitert. Ohne ihn liest der Import
      // die Angaben deshalb aus der fertigen Kopie (siehe `zwischen`
      // unten) – so stammen Bytes, Prüfsumme und Angaben aus demselben
      // Stand, gleich was danach mit der Quelle geschieht.
      String? checksum;
      final vorherHashen =
          referenzPfad != null ||
          (erwartetePruefsumme == null
              ? await _db.groesseVorhanden(await sourceFile.length())
              : await _db.checksumExists(erwartetePruefsumme));
      if (vorherHashen) {
        checksum = await pruefsummeDerDatei(sourceFile.path);
        if (erwartetePruefsumme != null && checksum != erwartetePruefsumme) {
          throw const FormatException('pv_import_quelle_geaendert');
        }
        pruefsumme = checksum;
        if (await _db.checksumExists(checksum)) {
          return ImportResult(
            filePath,
            ImportOutcome.duplicateSkipped,
            pruefsumme: checksum,
          );
        }
      }

      final assetId = _uuid.v4();
      unvollstaendigeAssetId = assetId;

      /// Legt die Quelle als [ziel] ab und prüft, was geschrieben wurde.
      /// `true`, wenn es sich erst dabei als Dublette zeigte.
      Future<bool> kopiere(File ziel) async {
        unvollstaendigesOriginal = ziel;
        await ziel.parent.create(recursive: true);
        final geschrieben = await kopiereMitPruefsumme(
          sourceFile.path,
          ziel.path,
        );
        // Die Dateizeit geht mit, wie bisher bei `File.copy` am Mac. Ein
        // Laufwerk, das sie nicht setzen lässt, kostet nur sie, nicht den
        // Import – auch `File.copy` schwieg dazu.
        try {
          await ziel.setLastModified(await sourceFile.lastModified());
        } on FileSystemException {
          // Siehe oben.
        }
        if (geschrieben != (checksum ?? erwartetePruefsumme ?? geschrieben)) {
          throw const FormatException('pv_import_quelle_geaendert');
        }
        if (checksum != null) return false;
        checksum = pruefsumme = geschrieben;
        // Ohne angesagte Prüfsumme hat bisher nur die Grösse gefragt. Eine
        // Dublette mit veralteter Grösse in der Datenbank fällt erst hier
        // auf – dann eben nach dem Kopieren.
        return erwartetePruefsumme == null &&
            await _db.checksumExists(geschrieben);
      }

      // Ohne angesagte Angaben steht das Datum – und mit ihm der Ordner
      // unter `originals/` – erst nach dem Lesen fest. Die Kopie entsteht
      // deshalb zuerst unter einem Zwischennamen und zieht danach um; ein
      // Umbenennen im selben Ordnerbaum kopiert nichts.
      File? zwischen;
      if (referenzPfad == null && erwarteteAngaben == null) {
        zwischen = File(
          p.join(_paths.originalsDir.path, '$assetId.pv-import$ext'),
        );
        if (await kopiere(zwischen)) {
          await _raeumeImportresteAuf(assetId, zwischen);
          unvollstaendigeAssetId = null;
          return ImportResult(
            filePath,
            ImportOutcome.duplicateSkipped,
            pruefsumme: pruefsumme,
          );
        }
      }
      final vorab = erwarteteAngaben == null
          ? await _leseImportAngaben(
              zwischen ?? sourceFile,
              ext,
              isImage,
              name: p.basename(filePath),
            )
          : null;
      final fileCreatedAt = erwarteteAngaben?.datum ?? vorab!.datum;
      final geschaetzt = erwarteteAngaben?.datumGeschaetzt ?? vorab!.geschaetzt;

      if (referenzPfad != null) {
        if (_paths.beschaffe != null || !_paths.istReferenziert(referenzPfad)) {
          throw const FormatException('pv_referenzen_nur_lokal');
        }
        final eingetragen = await _paths.referenzen?.lesen(
          referenzPfad,
          inhaltPruefen: true,
        );
        if (eingetragen == null ||
            !p.equals(
              await eingetragen.resolveSymbolicLinks(),
              await sourceFile.resolveSymbolicLinks(),
            )) {
          throw const FormatException('pv_referenzen_zuordnung');
        }
      }
      final relativePath =
          referenzPfad ??
          _paths.originalRelativePath(fileCreatedAt, assetId, ext);
      final targetFile = referenzPfad == null
          ? _paths.absolute(relativePath)
          : sourceFile;
      if (zwischen != null) {
        await targetFile.parent.create(recursive: true);
        await zwischen.rename(targetFile.path);
        unvollstaendigesOriginal = targetFile;
      } else if (referenzPfad == null) {
        if (await kopiere(targetFile)) {
          await _raeumeImportresteAuf(assetId, targetFile);
          unvollstaendigeAssetId = null;
          return ImportResult(
            filePath,
            ImportOutcome.duplicateSkipped,
            pruefsumme: pruefsumme,
          );
        }
      } else if (await pruefsummeDerDatei(targetFile.path) != checksum) {
        throw const FormatException('pv_import_quelle_geaendert');
      }
      // Steht jetzt fest – vorher gehasht oder beim Kopieren mitgerechnet.
      final summe = checksum!;
      final int fileSizeBytes;
      fileSizeBytes = await targetFile.length();

      // Bestätigte Importe lesen Metadaten nur aus der bereits kopierten,
      // gehashten Datei. Eine zwischenzeitlich ausgetauschte Quelle darf
      // keine anderen Kamera- oder Ortsangaben einschleusen.
      final angaben =
          vorab ?? await _leseImportAngaben(targetFile, ext, isImage);
      final exifMeta = angaben.exif;
      final videoMeta = angaben.video;
      final videoOrt = _alsGps(videoMeta.ort);
      if (erwarteteAngaben != null && !istBildNachName) {
        bildformatDesInhalts = await inhaltskennung(targetFile, null);
      }
      final thumbResult = isImage
          ? await generateThumbnailAndPreview(targetFile, assetId, ext)
          : await generateVideoThumbnail(targetFile, assetId);
      // Aus DEM Namen, unter dem die Datei kam - nicht aus dem Ablagepfad.
      // Der Ablagepfad traegt eine vereinheitlichte Endung, und dann
      // stuende bei jedem Foto dasselbe Format. Ein Standbild unter einem
      // Videonamen bekommt das Format seines Inhalts, wie bei
      // LibraryState.repariereDateiarten – „mov“ waere falsch.
      final dateiformat =
          bildformatDesInhalts?.substring(1) ??
          dateiformatAus(p.basename(filePath));
      final kamera = exifMeta.camera.make ?? videoMeta.hersteller;
      final modell = exifMeta.camera.model ?? videoMeta.geraet;

      // Dieselbe Aufnahme mit anderen Bytes (#516): Erst jetzt stehen die
      // Masse und die Miniatur fest, an denen sie sich zeigt.
      if (ausDerKamerarolle && thumbResult.thumbnailRelativePath != null) {
        final schon = await gleicheAufnahmeWie(
          _db,
          _paths,
          name: p.basename(filePath),
          type: isImage ? 'IMAGE' : 'VIDEO',
          dateiformat: dateiformat,
          fileCreatedAt: fileCreatedAt,
          kamera: kamera,
          modell: modell,
          breite: thumbResult.width,
          hoehe: thumbResult.height,
          miniatur: _paths.absolute(thumbResult.thumbnailRelativePath!),
        );
        if (schon != null) {
          await _raeumeImportresteAuf(assetId, unvollstaendigesOriginal);
          unvollstaendigeAssetId = null;
          return ImportResult(
            filePath,
            ImportOutcome.duplicateSkipped,
            assetId: schon,
          );
        }
      }

      // Urheber und Rechte (#542): was die Datei nennt, sonst die Vorlage –
      // die einer passenden Kameravorgabe vor der der Bibliothek. Eine
      // Beilage geht beiden vor (siehe Beilagenangaben.wendeAn).
      final urheber = exifMeta.urheber.leer
          ? (await _db.urhebervorlagen()).fuer(
              kamera,
              modell,
              fileCreatedAt.year,
            )
          : exifMeta.urheber;

      // Die Gain Map eines HDR-Fotos (#669): Danach entscheiden Browser und
      // Handy, ob sie für einen HDR-Bildschirm das Original laden.
      final gainMap =
          isImage &&
          kannGainMapTragen(relativePath, dateiformat) &&
          await hatGainMap(targetFile);

      await pruefeQuelle();
      if (referenzPfad != null) {
        await _paths.referenzen!.lesen(referenzPfad, inhaltPruefen: true);
      }
      await _db.transaction(() async {
        await _db.insertAsset(
          AssetsCompanion.insert(
            id: assetId,
            originalFileName: p.basename(filePath),
            relativePath: relativePath,
            checksum: summe,
            type: isImage ? 'IMAGE' : 'VIDEO',
            dateiformat: Value(dateiformat),
            fileCreatedAt: fileCreatedAt,
            datumGeschaetzt: Value(geschaetzt),
            zeitversatzMinuten: Value(exifMeta.versatzMinuten),
            // Nachgesehen wurde gerade eben – der Nachtrag braucht diese
            // Datei nie wieder anzufassen.
            datumGeprueft: const Value(true),
            importedAt: DateTime.now(),
            thumbnailRelativePath: Value(thumbResult.thumbnailRelativePath),
            previewRelativePath: Value(thumbResult.previewRelativePath),
            widthPx: Value(thumbResult.width),
            heightPx: Value(thumbResult.height),
            durationSeconds: Value(thumbResult.durationSeconds),
            fileSizeBytes: Value(fileSizeBytes),
            latitude: Value(exifMeta.gps?.latitude ?? videoOrt?.latitude),
            longitude: Value(exifMeta.gps?.longitude ?? videoOrt?.longitude),
            cameraMake: Value(kamera),
            cameraModel: Value(modell),
            lensModel: Value(exifMeta.camera.lensModel),
            focalLengthMm: Value(exifMeta.camera.focalLengthMm),
            fNumber: Value(exifMeta.camera.fNumber),
            iso: Value(exifMeta.camera.iso),
            exposureTimeSeconds: Value(exifMeta.camera.exposureTimeSeconds),
            urheber: Value(urheber.urheber),
            rechte: Value(urheber.rechte),
            hatGainMap: Value(gainMap),
          ),
        );
        if (beiEintrag != null) await beiEintrag(assetId);
      });
      datenbankEintragGespeichert = true;

      return ImportResult(
        filePath,
        ImportOutcome.imported,
        assetId: assetId,
        pruefsumme: summe,
      );
    } catch (e) {
      // Scheitert der Import vor der Datenbankzeile, darf keine vorbereitete
      // Datei in der Bibliothek zurückbleiben.
      if (!datenbankEintragGespeichert && unvollstaendigeAssetId != null) {
        await _raeumeImportresteAuf(
          unvollstaendigeAssetId,
          unvollstaendigesOriginal,
        );
      }
      // Dieselbe Datei kam gleichzeitig ein zweites Mal an (etwa von der App
      // und der Erweiterung, die neue Fotos im Hintergrund schickt): Zwischen
      // der Prüfung oben und der Datenbankzeile war sie noch nicht da. Das
      // ist eine Dublette, kein Fehler.
      final bekannt = pruefsumme;
      if (bekannt != null &&
          !datenbankEintragGespeichert &&
          await _db.checksumExists(bekannt)) {
        return ImportResult(
          filePath,
          ImportOutcome.duplicateSkipped,
          pruefsumme: bekannt,
        );
      }
      return ImportResult(
        filePath,
        ImportOutcome.failed,
        // Bei einer Kennung (pv_…) nur sie: Der Server reicht diesen Text
        // an den Rechner weiter, und der übersetzt nur die Kennung selbst.
        error: e is FormatException ? e.message : e.toString(),
        grund: e,
        voruebergehend: importFehlerVoruebergehend(e),
      );
    }
  }

  /// Datum, EXIF- und Videoangaben aus [sourceFile]. [name] ist der Name,
  /// unter dem die Datei kam, falls [sourceFile] schon die Kopie unter
  /// einem Zwischennamen ist (#536) – aus ihm liest [namensdatumAus].
  Future<
    ({
      _ExifMetadata exif,
      Videometadaten video,
      DateTime datum,
      bool geschaetzt,
    })
  >
  _leseImportAngaben(
    File sourceFile,
    String ext,
    bool isImage, {
    String? name,
  }) async {
    final exifMeta = isImage
        ? await _readExifMetadata(sourceFile, ext)
        : const _ExifMetadata(null, null, CameraInfo());
    // Videos haben keine EXIF-Daten, aber sehr wohl einen Ort, einen
    // Aufnahmezeitpunkt und eine Kamera – alles drei steht im
    // `moov`-Kasten und kostet ein paar Sprünge, keinen Durchlauf durch
    // die Datei (siehe [leseVideoMetadaten]). In EINEM Lesevorgang, weil
    // `moov` bei Videos oft hinter den Rohdaten steht: dreimal einzeln
    // hiesse dreimal durch die Kastenkette einer Gigabyte-Datei.
    //
    // Ohne das käme nichts davon je an. In der Prüfbibliothek: 216 Orte
    // und 309 Aufnahmezeitpunkte, die in der Datei standen und nie in
    // der Datenbank ankamen – kein einziges der 440 Videos war richtig
    // datiert.
    final videoMeta = isImage
        ? leereVideometadaten
        : await leseVideoMetadaten(sourceFile);
    // Der Zeitstempel der Datei ist der letzte Ausweg, nicht der zweite:
    // Er ist nach jedem Kopieren, Sichern und Zurückholen der Zeitpunkt
    // eben dieses Vorgangs.
    //
    // Und genau deshalb wird der Rückfall **vermerkt**: Ohne die Marke
    // sähe der geratene Wert in der Datenbank aus wie ein gemessener,
    // und die Zeitleiste, die Erinnerungen und die Serienerkennung
    // glaubten ihm (siehe [Assets.datumGeschaetzt]).
    final gemessenesDatum = exifMeta.date ?? videoMeta.zeit?.zeitpunkt;
    // Dazwischen der Name: Telefone, Messenger und Ausfuhrprogramme
    // schreiben den Zeitpunkt oft hinein, auch wenn die EXIF-Angaben
    // unterwegs verloren gingen (siehe [namensdatumAus]). Nennt er die
    // Uhrzeit, ist das Datum belegt; nennt er nur den Tag, bleibt es
    // geschätzt.
    final ausDemNamen = gemessenesDatum == null
        ? namensdatumAus(name ?? p.basename(sourceFile.path))
        : null;
    final fileCreatedAt =
        gemessenesDatum ??
        ausDemNamen?.zeitpunkt ??
        await sourceFile.lastModified();
    final geschaetzt =
        gemessenesDatum == null && !(ausDemNamen?.mitUhrzeit ?? false);

    return (
      exif: exifMeta,
      video: videoMeta,
      datum: fileCreatedAt,
      geschaetzt: geschaetzt,
    );
  }

  /// Liest eine Quelle ohne Kopie, Datenbankeintrag oder Nachbearbeitung.
  /// [pruefsumme]: schon bekannt – dann liest die Prüfung die Datei nicht
  /// ganz. So plant der Server aus Auszügen, die der Browser schickt
  /// (#528): Die Summe hat der Browser über die ganze Datei gerechnet,
  /// hier liegt nur eine Datei mit Lücken.
  ///
  /// [pruefsummeNoetig]: gefragt mit der Grösse der Datei, ob die Prüfsumme
  /// hier schon gebraucht wird; ohne Angabe immer. Sagt es nein, liest die
  /// Prüfung nur den Kopf, und [ImportDateiangaben.pruefsumme] bleibt
  /// `null` – der Importplan (#677) braucht sie nur, wo es eine Dublette
  /// geben kann.
  Future<ImportDateiangaben> untersucheDatei(
    String filePath, {
    String? pruefsumme,
    bool Function(int bytes)? pruefsummeNoetig,
  }) async {
    if (!isSupported(filePath)) throw const FormatException('pv_import_format');
    final datei = File(filePath);
    final vor = await datei.stat();
    if (vor.type != FileSystemEntityType.file) {
      throw const FormatException('pv_import_datei');
    }
    final ext = p.extension(filePath).toLowerCase();
    final istBild =
        _imageExtensions.contains(ext) ||
        await inhaltskennung(datei, null) != null;
    final checksum =
        pruefsumme ??
        (pruefsummeNoetig?.call(vor.size) ?? true
            ? await pruefsummeDerDatei(filePath)
            : null);
    final a = await _leseImportAngaben(datei, ext, istBild);
    final nach = await datei.stat();
    if (vor.size != nach.size ||
        vor.modified != nach.modified ||
        vor.changed != nach.changed) {
      throw const FormatException('pv_import_quelle_geaendert');
    }
    final videoOrt = _alsGps(a.video.ort);
    return ImportDateiangaben(
      pfad: filePath,
      pruefsumme: checksum,
      bytes: vor.size,
      geaendert: vor.modified,
      datum: a.datum,
      datumGeschaetzt: a.geschaetzt,
      breite: a.exif.gps?.latitude ?? videoOrt?.latitude,
      laenge: a.exif.gps?.longitude ?? videoOrt?.longitude,
      kamera: a.exif.camera.make ?? a.video.hersteller,
      modell: a.exif.camera.model ?? a.video.geraet,
      istBild: istBild,
    );
  }

  /// Nur die Vorschau neu, unter dem Namen mit [zusatz] – Miniatur und
  /// Zeilen der Liste bleiben, wie sie sind (siehe vergroessereVorschauen).
  /// `null`, wenn kein Wandler sie erzeugen konnte.
  Future<String?> erneuereVorschau(
    File sourceFile,
    String assetId, {
    required String zusatz,
  }) async {
    final bytes = await _bild.convertToJpegBytes(
      sourceFile,
      maxDimension: vorschauKante,
    );
    if (bytes == null) return null;
    final relativ = _paths.previewRelativePath(assetId, zusatz);
    await _paths.absolute(relativ).writeAsBytes(bytes);
    return relativ;
  }

  /// Das Ansichtsbild eines grossen JPEG (#333, siehe `hatAnsichtsbild`)
  /// unter dem Namen mit [zusatz] – oder `null`: ausser am Server
  /// ([ansichtsbilder]), für jedes andere Format, unter [lohntAnsichtsbild]
  /// und wenn kein Wandler es erzeugen konnte. [breite] und [hoehe] sind
  /// die des Originals.
  ///
  /// Derselbe Weg wie jede Vorschau ([erneuereVorschau]): nach der Lage im
  /// EXIF gedreht und ohne dessen Angaben, also auch ohne Ort.
  Future<String?> erzeugeAnsichtsbild(
    File original,
    String assetId, {
    required int? breite,
    required int? hoehe,
    String zusatz = '',
  }) async {
    if (!ansichtsbilder) return null;
    final endung = p.extension(original.path).toLowerCase();
    if (endung != '.jpg' && endung != '.jpeg') return null;
    // Die Bytes zählen, nicht der Name (siehe [kennungAus]): Ein HEIC unter
    // `.jpg` hat schon eine Vorschau, und die braucht es.
    if (await inhaltskennung(original, null) != '.jpg') return null;
    if (!lohntAnsichtsbild(await original.length(), breite, hoehe)) {
      return null;
    }
    return erneuereVorschau(
      original,
      assetId,
      zusatz: '$zusatz$ansichtsbildZusatz',
    );
  }

  Future<void> _raeumeImportresteAuf(String assetId, File? original) async {
    final kandidaten = <File>{
      ?original,
      _paths.absolute(_paths.thumbnailRelativePath(assetId)),
      _paths.absolute(_paths.previewRelativePath(assetId)),
      _paths.absolute(_paths.previewRelativePath(assetId, ansichtsbildZusatz)),
    };
    for (final datei in kandidaten) {
      try {
        if (await datei.exists()) await datei.delete();
      } on FileSystemException {
        // Der ursprüngliche Importfehler bleibt die hilfreiche Meldung. Ein
        // verbliebener Rest wird zusätzlich von der Integritätsprüfung erkannt.
      }
    }
  }

  /// Erzeugt Thumbnail (immer, wenn möglich) und – nur für Formate, die
  /// Flutter selbst nicht rendern kann (HEIC/HEIF, DNG & Co., siehe
  /// [heicAndRawExtensions]) – zusätzlich eine größere, konvertierte
  /// JPEG-Vorschau für die Vollbildansicht. Am Server bekommt ein grosses
  /// JPEG an ihrer Stelle ein Ansichtsbild ([erzeugeAnsichtsbild], #333),
  /// und die Miniatur entsteht dann aus ihm (#379).
  ///
  /// Wird sowohl beim Import als auch beim manuellen "Vorschaubilder neu
  /// erstellen" in den Werkzeugen verwendet (z.B. für Fotos, die importiert
  /// wurden, bevor die native Bildkonvertierung eingerichtet war).
  Future<ThumbnailResult> generateThumbnailAndPreview(
    File sourceFile,
    String assetId,
    String extension, {
    Uint8List? alreadyReadBytes,
    String zusatz = '',
  }) async {
    final ext = extension.toLowerCase();
    // Die Endung sagt das eine, die ersten Bytes sagen unter Umständen
    // etwas anderes – dann zählen die Bytes. Siehe [kennungAus]: In der
    // Bibliothek liegt eine HEIC-Datei unter dem Namen `.jpg`, und ohne
    // diese Zeile bekäme sie weder Vorschaubild noch Bildmasse.
    final inhalt = await inhaltskennung(sourceFile, alreadyReadBytes);
    final needsNativeConversion =
        heicAndRawExtensions.contains(ext) ||
        (inhalt != null && heicAndRawExtensions.contains(inhalt));

    // Große direkt darstellbare Bilder werden ebenfalls nativ auf eine
    // begrenzte Vorschau verkleinert. Sonst müssten beispielsweise ein
    // 300-MB-TIFF und zusätzlich sein vollständig dekodiertes Pixelbild über
    // die Isolate-Grenze. Falls auf der Plattform kein Konverter verfügbar
    // ist, bleibt der bisherige Dart-Rückfall erhalten.
    final forceBoundedDecode = await sourceFile.length() > 32 * 1024 * 1024;
    final brauchtVorschau =
        nurMitVorschau.contains(ext) ||
        (inhalt != null && nurMitVorschau.contains(inhalt));

    final gewandelt =
        needsNativeConversion || forceBoundedDecode || brauchtVorschau;
    Uint8List? convertedBytes;
    if (gewandelt) {
      convertedBytes = await _bild.convertToJpegBytes(
        sourceFile,
        maxDimension: vorschauKante,
      );
    }
    if (convertedBytes == null && brauchtVorschau) {
      // Kein Wandler (etwa die App ohne native Schicht): Dart liest das
      // Format selbst und liefert Miniatur und Vorschau in einem Zug.
      final beides = await berechne(
        decodeAndResizeThumbnailMitVorschau,
        alreadyReadBytes ?? await sourceFile.readAsBytes(),
      );
      if (beides == null) return const ThumbnailResult();
      final thumbRelativePath = _paths.thumbnailRelativePath(assetId, zusatz);
      await _paths.absolute(thumbRelativePath).writeAsBytes(beides.jpegBytes);
      final previewRelativePath = _paths.previewRelativePath(assetId, zusatz);
      await _paths.absolute(previewRelativePath).writeAsBytes(beides.vorschau);
      final echt = echteMasse(sourceFile, beides.width, beides.height);
      return ThumbnailResult(
        thumbnailRelativePath: thumbRelativePath,
        previewRelativePath: previewRelativePath,
        width: echt.$1,
        height: echt.$2,
      );
    }

    // **Am Rechner macht der Wandler die Miniatur eines JPEG** (#675). Bis
    // hierher dekodierte Dart dafür das ganze Original, ein Foto nach dem
    // anderen: gemessen 340 ms bei 12, 640 ms bei 24 und 1,15 s bei 45
    // Megapixeln. ImageIO und libvips lesen ein JPEG gleich verkleinert und
    // brauchen dafür 70 bis 110 ms. Sie drehen nach dem EXIF, behalten das
    // Farbprofil und lassen die übrigen Angaben weg – wie die Miniatur aus
    // Dart ([decodeAndResizeThumbnail], `jpegOhneAngaben`). Die Masse kommen
    // wie am Server (#379) aus dem Kopf des Originals; stehen sie dort
    // nicht oder scheitert der Wandler, rechnet Dart wie bisher.
    if (!ansichtsbilder && !gewandelt && inhalt == '.jpg') {
      final masse = jpegAnzeigemasse(
        alreadyReadBytes ?? await _kopfbytes(sourceFile, wieviele: 256 * 1024),
      );
      final miniatur = masse == null
          ? null
          : await _bild.convertToJpegBytes(
              sourceFile,
              maxDimension: miniaturKante,
              quality: 0.8,
            );
      if (masse != null && miniatur != null && miniatur.isNotEmpty) {
        final thumbRelativePath = _paths.thumbnailRelativePath(assetId, zusatz);
        await _paths.absolute(thumbRelativePath).writeAsBytes(miniatur);
        return ThumbnailResult(
          thumbnailRelativePath: thumbRelativePath,
          width: masse.breite,
          height: masse.hoehe,
        );
      }
    }

    // Am Server entsteht das Ansichtsbild eines grossen JPEG zuerst, und die
    // Miniatur kommt aus ihm (#379). Bis dahin dekodierte Dart dafür das
    // ganze Original – bei 24 Megapixeln 1 bis 3 s und 100 bis 200 MB –, und
    // gleich danach las der Wandler dieselbe Datei noch einmal. Das
    // Ansichtsbild ist schon nach dem EXIF gedreht und trägt keine Lage
    // mehr; die Miniatur daraus wird nicht ein zweites Mal gedreht.
    //
    // Die Masse kommen aus dem Kopf des Originals: Sie stehen vor den
    // Bilddaten, hinter EXIF, XMP und Farbprofil (je höchstens 64 KB), bei
    // Kamerafotos in den ersten 256 KB. Stehen sie dort nicht oder scheitert
    // das Ansichtsbild, geht es weiter wie bisher.
    final kopf = ansichtsbilder && !gewandelt
        ? jpegAnzeigemasse(
            alreadyReadBytes ??
                await _kopfbytes(sourceFile, wieviele: 256 * 1024),
          )
        : null;
    String? ansicht;
    if (kopf != null) {
      ansicht = await erzeugeAnsichtsbild(
        sourceFile,
        assetId,
        breite: kopf.breite,
        hoehe: kopf.hoehe,
        zusatz: zusatz,
      );
      final miniatur = ansicht == null
          ? null
          : await berechne(
              decodeAndResizeThumbnail,
              await _paths.absolute(ansicht).readAsBytes(),
            );
      if (miniatur != null) {
        final thumbRelativePath = _paths.thumbnailRelativePath(assetId, zusatz);
        await _paths
            .absolute(thumbRelativePath)
            .writeAsBytes(miniatur.jpegBytes);
        return ThumbnailResult(
          thumbnailRelativePath: thumbRelativePath,
          previewRelativePath: ansicht,
          width: kopf.breite,
          height: kopf.hoehe,
        );
      }
    }

    final bytesToDecode =
        convertedBytes ?? alreadyReadBytes ?? await sourceFile.readAsBytes();
    // Bei kurzen/beschädigten Dateien wirft `image` teils eine Exception
    // (z.B. RangeError beim Format-Sniffing) statt null zurückzugeben – von
    // decodeAndResizeThumbnail bereits abgefangen, `null` bedeutet für uns
    // "nicht dekodierbar". Weder direkt dekodierbar noch (falls versucht)
    // nativ konvertierbar – z.B. weil die native Bildkonvertierung nicht
    // eingerichtet ist, oder weil die Datei beschädigt/unvollständig ist.
    final result = await berechne(decodeAndResizeThumbnail, bytesToDecode);
    if (result == null) {
      return const ThumbnailResult();
    }

    final thumbRelativePath = _paths.thumbnailRelativePath(assetId, zusatz);
    await _paths.absolute(thumbRelativePath).writeAsBytes(result.jpegBytes);

    String? previewRelativePath;
    if (convertedBytes != null) {
      // Original ist für Flutter nicht direkt darstellbar → konvertierte
      // Version zusätzlich in Originalgröße (bis 2048px) für die
      // Vollbildansicht sichern.
      previewRelativePath = _paths.previewRelativePath(assetId, zusatz);
      await _paths.absolute(previewRelativePath).writeAsBytes(convertedBytes);
    } else if (!gewandelt) {
      // Ein grosses JPEG bekommt am Server ein Ansichtsbild (#333). Masse
      // und Miniatur kommen hier aus dem Original. Wurde es oben schon
      // versucht, nicht noch einmal: Ein Wandler, der eben scheiterte,
      // scheitert wieder (#379).
      previewRelativePath = kopf != null
          ? ansicht
          : await erzeugeAnsichtsbild(
              sourceFile,
              assetId,
              breite: result.width,
              hoehe: result.height,
              zusatz: zusatz,
            );
    }

    // Aus einer gewandelten Vorschau stammen nur ihre eigenen Masse – die
    // echte Grösse steht im Kopf der Datei (siehe dateikopf.dart).
    final echt = convertedBytes == null
        ? (result.width, result.height)
        : echteMasse(sourceFile, result.width, result.height);
    return ThumbnailResult(
      thumbnailRelativePath: thumbRelativePath,
      previewRelativePath: previewRelativePath,
      width: echt.$1,
      height: echt.$2,
    );
  }

  /// Erzeugt ein Video-Thumbnail (ein extrahierter Frame) plus Videolänge
  /// über die native macOS-Anbindung (AVFoundation, siehe
  /// NativeImageConverter). Ohne diese native Anbindung bleibt es beim
  /// Platzhalter-Icon in der Kachelansicht ([AssetThumbnailTile]) – die
  /// restliche App funktioniert davon unabhängig normal weiter.
  ///
  /// Wird sowohl beim Import als auch beim manuellen "Vorschaubilder neu
  /// erstellen" in den Werkzeugen verwendet.
  /// Erzeugt Miniatur **und Vorschau** aus einem Standbild des Videos.
  ///
  /// **Warum ein Video eine Vorschau bekommt.** Vorschaudateien gab es
  /// bisher nur für Formate, die Flutter nicht selbst zeichnen kann. Sie
  /// sind aber zugleich das, worauf jede Auswertung schaut (siehe
  /// `LibraryState._decodableFile`) – und die Videos schauten deshalb aus
  /// jeder Stufe heraus: In der Prüfbibliothek hatten 440 Videos null
  /// Beschreibungen, null Schlagwörter, null Gesichter, null Einbettungen.
  /// Mit dem Standbild als Vorschau nehmen sie an allem teil, ohne dass
  /// eine einzige Auswertungsstufe etwas von Videos wissen muss.
  ///
  /// Das Standbild wird deshalb in [videoStandbildKante] geholt statt in
  /// Miniaturgrösse: Die Miniatur entsteht daraus, die Vorschau bleibt
  /// gross genug für Gesichtserkennung und Texterkennung.
  ///
  /// [zusatz] gibt Miniatur und Vorschau einen neuen Namen – wie bei
  /// [generateThumbnailAndPreview], wenn eine Bearbeitung die Datei ersetzt
  /// (#750): Verbundene Geräte halten Dateien unter ihrem Namen vor.
  Future<ThumbnailResult> generateVideoThumbnail(
    File sourceFile,
    String assetId, {
    String zusatz = '',
  }) async {
    final native = await _bild.generateVideoThumbnail(
      sourceFile,
      maxDimension: videoStandbildKante,
    );
    if (native == null) return const ThumbnailResult();

    final result = await berechne(decodeAndResizeThumbnail, native.jpegBytes);
    if (result == null) {
      // Frame-Extraktion lieferte kein dekodierbares Bild – Videolänge
      // trotzdem übernehmen, falls AVFoundation sie ermitteln konnte.
      return ThumbnailResult(durationSeconds: native.durationSeconds);
    }

    final thumbRelativePath = _paths.thumbnailRelativePath(assetId, zusatz);
    await _paths.absolute(thumbRelativePath).writeAsBytes(result.jpegBytes);

    final previewRelativePath = _paths.previewRelativePath(assetId, zusatz);
    await _paths.absolute(previewRelativePath).writeAsBytes(native.jpegBytes);

    return ThumbnailResult(
      thumbnailRelativePath: thumbRelativePath,
      previewRelativePath: previewRelativePath,
      width: result.width,
      height: result.height,
      durationSeconds: native.durationSeconds,
    );
  }

  /// Liest nur den GPS-Ort aus den EXIF-Daten einer bereits importierten
  /// Foto-Datei – für das nachträgliche Einlesen von Orten in den
  /// Werkzeugen (Fotos, die vor Einführung dieser Funktion importiert
  /// wurden). Gibt `null` zurück, wenn keine GPS-Daten vorhanden sind oder
  /// die Datei nicht gelesen werden kann.
  Future<({double latitude, double longitude})?> readGpsLocation(
    File file,
  ) async {
    final endung = p.extension(file.path).toLowerCase();
    // CR3 zuerst, und dann nicht weiter: `package:exif` liest dort
    // nachweislich gar nichts, ein `readAsBytes` über 31 MB wäre also
    // aufgewendet für ein sicheres `null`. [leseCr3Gps] kommt mit dem
    // Kopf der Datei aus.
    if (await _istCr3(file, null, endung)) {
      return _alsGps(await leseCr3Gps(file));
    }

    // Videos: derselbe Container, dieselbe Krankheit. `package:exif` liest
    // weder MOV noch MP4; in der Prüfbibliothek trugen 43 von 60 zufällig
    // geprüften Videos einen Ort in der Datei und **keines von 440** einen
    // in der Datenbank. Siehe [leseVideoGps].
    //
    // Massgeblich sind die Bytes, nicht die Endung: Ein als `.mov`
    // benanntes JPEG geht unten durch die EXIF-Tür. Und umgekehrt darf ein
    // echtes Video **nie** dorthin gelangen – `readAsBytes` zöge sonst
    // mehrere Gigabyte in den Speicher, für ein sicheres `null`.
    if (_videoExtensions.contains(endung) &&
        (await inhaltskennung(file, null)) == null) {
      return _alsGps(await leseVideoGps(file));
    }

    try {
      final tags = endung == '.jxl'
          ? await _jxlTags(file)
          : await readExifFromBytes(await file.readAsBytes());
      return parseExifGps(tags);
    } catch (_) {
      return null;
    }
  }

  /// Ob [datei] eine CR3 ist – nach Endung **oder** nach den ersten Bytes.
  ///
  /// Beides, weil beides vorkommt: die gewöhnliche `.cr3`, und die Datei,
  /// deren Name etwas anderes behauptet (siehe [inhaltskennung]).
  static Future<bool> _istCr3(
    File datei,
    Uint8List? bytes,
    String endung,
  ) async => endung == '.cr3' || (await inhaltskennung(datei, bytes)) == '.cr3';

  static ({double latitude, double longitude})? _alsGps(
    ({double breite, double laenge})? ort,
  ) => ort == null ? null : (latitude: ort.breite, longitude: ort.laenge);

  /// Importiert rekursiv alle unterstützten Dateien aus einem Ordner
  /// (z.B. beim Einbinden einer externen SSD oder eines Kamera-Backups).
  Future<List<String>> collectSupportedFilesInFolder(String folderPath) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return [];
    final result = <String>[];
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File && isSupported(entity.path)) {
        result.add(entity.path);
      }
    }
    return result;
  }

  /// Das Format, das die ersten Bytes von [datei] behaupten – oder
  /// `null`, wenn sie zu keiner bekannten Signatur passen.
  ///
  /// Liegen die Bytes ohnehin schon im Speicher (beim Import ist das so),
  /// kostet die Auskunft nichts. Sonst werden [kennungBytes] Bytes
  /// gelesen und nicht die ganze Datei: Beim nachträglichen Erzeugen der
  /// Vorschaubilder geht das über tausende Dateien.
  ///
  /// Öffentlich, weil ausser dem Prüfstand inzwischen auch
  /// `LibraryState.repariereDateiarten` diese Weiche braucht: Sie ist die
  /// einzige Stelle, die „welches Format steckt wirklich drin" beantwortet.
  static Future<String?> inhaltskennung(File datei, Uint8List? schon) async {
    if (schon != null) return kennungAus(schon);
    try {
      final griff = await datei.open();
      try {
        return kennungAus(await griff.read(kennungBytes));
      } finally {
        await griff.close();
      }
    } on FileSystemException {
      // Die Datei fehlt oder ist nicht lesbar. Das ist nicht die Frage,
      // die hier gestellt wurde – der Aufrufer läuft ohnehin gleich
      // darauf zu und meldet es dort.
      return null;
    }
  }

  /// Liest Aufnahmedatum, GPS-Ort und Kamera-/Objektiv-Angaben in einem
  /// Durchlauf aus den EXIF-Daten eines Fotos. Der dateibasierte Leser greift
  /// gezielt auf die benötigten Bereiche zu und lädt große Originale nicht
  /// vollständig in den Dart-Heap.
  Future<_ExifMetadata> _readExifMetadata(File datei, String endung) async {
    Map<String, IfdTag> tags = const {};
    try {
      tags = endung == '.jxl'
          ? await _jxlTags(datei)
          : await readExifFromFile(datei);
    } catch (_) {
      // Bleibt leer – der Rückfall unten greift.
    }
    final datum = exifDatumAusText(_rohesExifDatum(tags));
    final kamera = parseExifCameraInfo(tags);
    // Der Ort kommt aus den EXIF-Tags – ausser bei CR3, wo keine da sind.
    // Der native Rückfall unten hilft hier nicht: ImageIO wurde nie nach
    // dem GPS-Wörterbuch gefragt, und `raw-identify` gibt gar keines aus.
    // Siehe [leseCr3Gps].
    final gps =
        parseExifGps(tags) ??
        (await _istCr3(datei, null, endung)
            ? _alsGps(await leseCr3Gps(datei))
            : null);
    // Urheber und Rechte (#542): aus dem EXIF, sonst aus dem eingebetteten
    // XMP – ein JPEG aus Lightroom trägt sie oft nur dort.
    final urheberImExif = urheberAusExif(tags);
    final urheber = urheberImExif.leer
        ? await urheberAusEingebettetemXmp(datei)
        : urheberImExif;

    // Nur nachfassen, wenn wirklich nichts ankam UND es sich um ein
    // RAW-Format handelt. Ein Screenshot ohne EXIF ist der Normalfall und
    // soll keinen Prozessstart je Datei auslösen; eine RAW-Datei ohne
    // jeden Tag dagegen ist ein Hinweis auf ein Format, das
    // `package:exif` nicht kennt – gemessen: CR3 liefert dort NULL Tags.
    // Zweiter Grund nachzufassen: Der Name behauptet ein Format, das die
    // Bytes nicht bestätigen. Dann hat `package:exif` mit ziemlicher
    // Sicherheit deshalb nichts gefunden, weil es im falschen Format
    // gesucht hat. Nur bei einem echten WIDERSPRUCH, nicht bei jeder
    // HEIC-Datei ohne Tags: Sonst löste ein Screenshot ohne EXIF-Daten
    // einen Prozessstart je Datei aus.
    final widerspruch =
        datum == null &&
        kamera.isEmpty &&
        !heicAndRawExtensions.contains(endung) &&
        heicAndRawExtensions.contains(
          (await inhaltskennung(datei, null)) ?? endung,
        );
    if (widerspruch ||
        (datum == null &&
            kamera.isEmpty &&
            rawImageExtensions.contains(endung))) {
      final nativ = await _bild.readCameraMetadata(datei);
      if (!nativ.isEmpty) {
        return _ExifMetadata(
          nativ.zeitpunkt,
          gps,
          nativ.kamera,
          versatzMinuten: zeitversatzAusTags(tags),
          urheber: urheber,
        );
      }
    }
    return _ExifMetadata(
      datum,
      gps,
      kamera,
      versatzMinuten: zeitversatzAusTags(tags),
      urheber: urheber,
    );
  }

  /// Liest nur die Kamera-/Objektiv-Angaben aus den EXIF-Daten einer bereits
  /// importierten Foto-Datei – für das nachträgliche Einlesen in den
  /// Werkzeugen (Fotos, die vor Einführung dieser Funktion importiert
  /// wurden). Gibt eine leere [CameraInfo] zurück, wenn nichts gefunden wird
  /// oder die Datei nicht gelesen werden kann.
  Future<CameraInfo> readCameraInfo(File file) async =>
      (await readAufnahmedaten(file)).kamera;

  /// Kamera-/Objektivangaben UND Aufnahmezeitpunkt einer bereits
  /// importierten Datei – für das nachträgliche Einlesen in den
  /// Werkzeugen.
  ///
  /// Denselben Rückfall wie beim Import: Liefert `package:exif` bei einer
  /// RAW-Datei gar nichts, wird der native Weg gefragt.
  Future<Aufnahmedaten> readAufnahmedaten(File file) async {
    // Videos zuerst, und dann nicht weiter. Zwei Gründe: `package:exif`
    // liest MOV und MP4 ohnehin nicht, und ein `readAsBytes` auf eine
    // 1,7-GB-Aufnahme zöge die ganze Datei in den Speicher, um sicher
    // nichts zu finden. Massgeblich sind die Bytes und nicht die Endung –
    // in dieser Bibliothek tragen 31 Standbilder einen `.mov`-Namen, und
    // die gehören durch die EXIF-Tür.
    final endung = p.extension(file.path).toLowerCase();
    if (_videoExtensions.contains(endung) &&
        (await inhaltskennung(file, null)) == null) {
      final meta = await leseVideoMetadaten(file);
      return Aufnahmedaten(
        CameraInfo(make: meta.hersteller, model: meta.geraet),
        meta.zeit?.zeitpunkt,
      );
    }

    Map<String, IfdTag> tags = const {};
    try {
      tags = endung == '.jxl'
          ? await _jxlTags(file)
          : await readExifFromBytes(await file.readAsBytes());
    } catch (_) {
      // Bleibt leer – der Rückfall unten greift.
    }
    final kamera = parseExifCameraInfo(tags);
    final datum = exifDatumAusText(_rohesExifDatum(tags));
    if (kamera.isEmpty &&
        datum == null &&
        rawImageExtensions.contains(endung)) {
      final nativ = await _bild.readCameraMetadata(file);
      if (!nativ.isEmpty) return nativ;
    }
    return Aufnahmedaten(kamera, datum);
  }

  /// Was eine Datei über ihren Aufnahmezeitpunkt hergibt – **mit dem
  /// Unterschied zwischen „trägt keinen" und „konnte niemand lesen".**
  ///
  /// Für die Marke „Datum geschätzt" ([Assets.datumGeschaetzt]) ist genau
  /// dieser Unterschied das Ganze. Ohne ihn wäre die Marke selbst geraten.
  ///
  /// **Wie ich darauf gestossen bin.** Der erste Lauf über die echte
  /// Bibliothek meldete 2806 Aufnahmen ohne Datum – darunter **alle 909
  /// CR3**. Vier davon mit exiftool gegengelesen: alle vier tragen ein
  /// `DateTimeOriginal`. Die Ursache war nicht die Datei, sondern der
  /// Leser: CR3 ist ein ISO-BMFF-Container, `package:exif` liefert dort
  /// null Tags, und der native Rückfall braucht einen Method-Channel, den
  /// es im Prüflauf nicht gibt. Ein Fehlschlag des Werkzeugs hätte 909
  /// richtig datierte Aufnahmen als „geraten" gebrandmarkt.
  ///
  /// Die Regel, die daraus wurde:
  ///
  /// - **Video** – der Leser ([leseVideoMetadaten]) ist reines Dart und
  ///   läuft immer. Ein Nein ist ein Nein.
  /// - **JPEG und Verwandte** – `package:exif` liest sie. Ein leerer
  ///   Tagsatz heisst hier wirklich „ohne EXIF", und das ist der
  ///   Normalfall bei Bildschirmfotos und weitergeleiteten Bildern.
  /// - **RAW und HEIC** – `package:exif` kann sie nicht. Ein Nein zählt
  ///   nur, wenn der native Leser wirklich etwas zurückgegeben hat;
  ///   sonst hat schlicht niemand nachgesehen.
  Future<Datumsbefund> pruefeAufnahmedatum(File file) async {
    final endung = p.extension(file.path).toLowerCase();
    if (_videoExtensions.contains(endung) &&
        (await inhaltskennung(file, null)) == null) {
      final meta = await leseVideoMetadaten(file);
      return Datumsbefund(meta.zeit?.zeitpunkt);
    }

    // **CR3 wird gar nicht erst gelesen.** `package:exif` liefert dort
    // nichts – nachgezaehlt an der echten Bibliothek: 0 von 8
    // Stichproben tragen auch nur einen Tag, waehrend DNG (7 von 7),
    // HEIC (2 von 2) und ARW sehr wohl gelesen werden. 909 CR3 mit je
    // rund 29 MB sind 26 GB, die durch den Speicher gehen fuer ein
    // sicheres Nichts.
    //
    // Der Kopf wird trotzdem gelesen: Ein als `.cr3` benanntes JPEG soll
    // nicht durchrutschen, und dafuer reichen vier Byte (siehe
    // [kennungAus]). Sagt der Kopf etwas anderes als der Name, wird doch
    // ganz gelesen.
    Map<String, IfdTag> tags = const {};
    Uint8List? rohbytes;
    var nurKopf = false;
    try {
      if (endung == '.cr3') {
        rohbytes = await _kopfbytes(file);
        nurKopf = kennungAus(rohbytes) == null;
      }
      if (!nurKopf) {
        // **Einmal lesen, zweimal benutzen.** Bis hierher stand unten ein
        // zweites `readAsBytes` fuer die vier Bytes, die [kennungAus]
        // ansieht – gemessen 38 s gegen 31 s fuer denselben Lauf.
        rohbytes = await file.readAsBytes();
        tags = endung == '.jxl'
            ? await _jxlTags(file)
            : await readExifFromBytes(rohbytes);
      }
    } catch (_) {
      // Bleibt leer – unten entscheidet das Format, was das bedeutet.
    }
    final datum = exifDatumAusText(_rohesExifDatum(tags));
    final versatz = zeitversatzAusTags(tags);
    if (datum != null) return Datumsbefund(datum, versatzMinuten: versatz);

    // Massgeblich ist, was die Bytes sagen, nicht der Name: Ein als
    // `.jpg` benanntes HEIC braucht den nativen Leser genauso.
    final wirklich = (rohbytes == null ? null : kennungAus(rohbytes)) ?? endung;
    if (!heicAndRawExtensions.contains(endung) &&
        !heicAndRawExtensions.contains(wirklich)) {
      return Datumsbefund(null, versatzMinuten: versatz);
    }
    final nativ = await _bild.readCameraMetadata(file);
    if (nativ.zeitpunkt != null) {
      return Datumsbefund(nativ.zeitpunkt, versatzMinuten: versatz);
    }
    // Nichts, aber auch gar nichts kam zurück – dann war das kein
    // Befund, sondern ein Fehlschlag.
    return nativ.isEmpty && tags.isEmpty
        ? const Datumsbefund.unlesbar()
        : Datumsbefund(null, versatzMinuten: versatz);
  }

  /// Die ersten Bytes einer Datei – genug fuer [kennungAus], das
  /// hoechstens zwoelf davon ansieht.
  static Future<Uint8List> _kopfbytes(File file, {int wieviele = 64}) async {
    final griff = await file.open();
    try {
      return await griff.read(wieviele);
    } finally {
      await griff.close();
    }
  }

  /// Der Zeitstempel, wie er in den Tags steht – umgewandelt wird er von
  /// [exifDatumAusText], damit der native Weg dieselbe Umwandlung nutzt.
  ///
  /// Die Reihenfolge ist die Rangfolge:
  ///
  /// - `DateTimeOriginal` ist der Auslösezeitpunkt und damit die Antwort.
  /// - `DateTimeDigitized` ist der Zeitpunkt der Digitalisierung – bei
  ///   einer Kamera derselbe, bei einem Scan der des Scans. Immer noch
  ///   näher an der Wahrheit als das Letzte.
  /// - `Image DateTime` ist der Zeitpunkt der letzten **Änderung**. Wer
  ///   ein Foto 2019 in einem Bildbearbeiter gespeichert hat, findet es
  ///   sonst unter 2019 statt unter dem Aufnahmejahr.
  ///
  /// `DateTimeDigitized` fehlte bis Fassung 2.5. In der Prüfbibliothek
  /// änderte das Nachtragen an keinem einzigen Foto etwas – dort trägt
  /// jedes Bild mit einem Digitalisierungsdatum auch ein Aufnahmedatum.
  /// Es steht trotzdem hier, weil der Sprung von der ersten auf die dritte
  /// Wahl der teuerste im ganzen Feld ist.
  String? _rohesExifDatum(Map<String, IfdTag> tags) =>
      tags['EXIF DateTimeOriginal']?.printable ??
      tags['EXIF DateTimeDigitized']?.printable ??
      tags['Image DateTime']?.printable;
}

/// Die Antwort von [ImportService.pruefeAufnahmedatum].
///
/// Drei Zustände, und der dritte ist der Grund, warum es diese Klasse
/// gibt: „konnte niemand lesen" ist etwas anderes als „trägt keines".
class Datumsbefund {
  /// Der gefundene Zeitpunkt, oder `null`.
  final DateTime? zeitpunkt;

  /// Ob überhaupt jemand die Datei lesen konnte. Ist das `false`, sagt
  /// [zeitpunkt] nichts aus – dann fehlte der Leser, nicht das Datum.
  final bool lesbar;

  /// Der Zeitzonenversatz in Minuten, wie ihn `OffsetTimeOriginal` nennt –
  /// `null`, wenn die Datei keinen trägt.
  ///
  /// **Warum das mitkommt.** Der Nachtrag liest die Datei ohnehin schon,
  /// um nach dem Aufnahmedatum zu sehen. Den Versatz in einem zweiten
  /// Lauf zu holen hiesse, achttausend Dateien ein zweites Mal zu öffnen
  /// für eine Angabe, die im selben Tagsatz steht.
  final int? versatzMinuten;

  const Datumsbefund(this.zeitpunkt, {this.versatzMinuten}) : lesbar = true;
  const Datumsbefund.unlesbar()
    : zeitpunkt = null,
      versatzMinuten = null,
      lesbar = false;

  /// Die Datei wurde gelesen und trägt kein Aufnahmedatum – nur dann ist
  /// ein Datum in der Datenbank geraten.
  bool get ohneDatum => lesbar && zeitpunkt == null;
}

class _ExifMetadata {
  final DateTime? date;
  final ({double latitude, double longitude})? gps;
  final CameraInfo camera;

  /// Der Zeitzonenversatz aus `OffsetTimeOriginal` (siehe
  /// `zeitversatz.dart`) – jede vierte Datei traegt ihn.
  final int? versatzMinuten;

  /// Was die Datei über Urheber und Rechte sagt (#542).
  final Urheberangaben urheber;
  const _ExifMetadata(
    this.date,
    this.gps,
    this.camera, {
    this.versatzMinuten,
    this.urheber = Urheberangaben.keine,
  });
}

/// Die EXIF-Angaben einer JPEG-XL-Datei (#276). `package:exif` kennt das
/// Format nicht; die Angaben stehen dort in einem eigenen Kasten (siehe
/// [leseJxlExif]). Leer, wenn keiner da ist.
Future<Map<String, IfdTag>> _jxlTags(File datei) async {
  final tiff = leseJxlExif(datei);
  if (tiff == null) return const {};
  return readExifFromBytes(tiff);
}
