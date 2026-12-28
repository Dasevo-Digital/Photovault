import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import 'original_referenzen.dart';

/// Kapselt sämtliche Pfade der lokalen Bibliothek. Layout (Wurzelverzeichnis
/// standardmäßig im App-Support-Ordner, siehe [LibraryLocation] – kann in
/// den Einstellungen auf einen beliebigen anderen Ordner verlegt werden):
///
/// `Speicherort/`
///   library/
///     originals/{yyyy}/{mm}/{assetId}.{ext}
///     thumbnails/{assetId}.jpg
///     previews/{assetId}.jpg          (nur für HEIC/DNG & Co.: von Flutter
///                                       nicht direkt darstellbare Formate)
///     developed/{assetId}-{zeit}.jpg (nur mit Entwicklungs-Anpassungen, siehe DevelopScreen;
///                                       bis 3.50.0 developed/{assetId}.jpg)
///     restored/{assetId}-{zeit}.jpg  (nur mit KI-Restaurierung oder -Entrauschen, siehe RestoreQueueService;
///                                       bis 3.52 restored/{assetId}.jpg)
///     trimmed/{assetId}.mp4          (nur mit Video-Zuschnitt, siehe VideoTrimScreen)
///     masks/{maskId}.png             (KI-Objektmasken, siehe MaskEditor)
///     luts/{name}-{summe}.cube       (importierte Farbtabellen, #739)
///     faces/{faceId}.jpg            (neu gezeichnet faces/{faceId}-2.jpg, #459)
///     trash/{assetId}.{ext}          (physisch verschoben bis "Papierkorb leeren")
///   library.sqlite
class StoragePaths {
  StoragePaths._(this.root);

  final Directory root;

  OriginalReferenzen? referenzen;
  bool referenzenLadefehler = false;
  final Set<String> offeneArbeitsvorschauen = {};

  bool istReferenziert(String pfad) => OriginalReferenzen.istReferenz(pfad);

  /// Legt die Unterordner unter [root] an (falls nötig) und gibt die
  /// Pfade zurück. Wo die Bibliothek liegt, weiss die App
  /// (`LibraryLocation`) – ein Server öffnet so jede seiner Bibliotheken.
  static Future<StoragePaths> oeffne(Directory root) => _createAt(root);

  /// Erzeugt eine eigenständige [StoragePaths]-Instanz unter einem
  /// beliebigen Wurzelverzeichnis. Nur für Tests gedacht, damit
  /// ImportService/BackupService dort mit einem temporären Verzeichnis
  /// statt dem echten App-Support-Ordner arbeiten können.
  @visibleForTesting
  static Future<StoragePaths> forTesting(Directory root) => _createAt(root);

  static Future<StoragePaths> _createAt(Directory root) async {
    for (final sub in [
      'originals',
      'thumbnails',
      'previews',
      'developed',
      'restored',
      'trimmed',
      'masks',
      'faces',
      'tiere',
      'vault_metadata',
      'luts',
      'trash',
    ]) {
      await Directory(p.join(root.path, sub)).create(recursive: true);
    }
    return StoragePaths._(root);
  }

  Directory get originalsDir => Directory(p.join(root.path, 'originals'));
  Directory get thumbnailsDir => Directory(p.join(root.path, 'thumbnails'));
  Directory get previewsDir => Directory(p.join(root.path, 'previews'));
  Directory get developedDir => Directory(p.join(root.path, 'developed'));
  Directory get restoredDir => Directory(p.join(root.path, 'restored'));

  /// Bilder aus Alben, die ein anderes Konto teilt (#105, #291) – nur in
  /// einer verbundenen Kopie, je Teilung ein Ordner. Zählt zum
  /// [Zwischenspeicher].
  Directory get geteiltDir => Directory(p.join(root.path, 'geteilt'));
  Directory get trimmedDir => Directory(p.join(root.path, 'trimmed'));

  /// Importierte Farbtabellen (`.cube`).
  ///
  /// Sie werden in die Bibliothek kopiert statt nur verwiesen: Eine
  /// Entwicklung, die auf eine Datei im Download-Ordner zeigt, sähe nach
  /// dem nächsten Aufräumen anders aus – und ein Backup enthielte den Look
  /// nicht.
  Directory get lutsDir => Directory(p.join(root.path, 'luts'));

  /// Mit `/` auf jedem System, wie alle Pfade der Datenbank (#739). Bis
  /// 3.89 stand unter Windows `luts\Film.cube` darin, und kein anderes
  /// Gerät fand die Datei (siehe `farbtabellenpfad`).
  String lutRelativePath(String dateiname) => p.posix.join('luts', dateiname);

  Directory get masksDir => Directory(p.join(root.path, 'masks'));
  Directory get facesDir => Directory(p.join(root.path, 'faces'));

  /// Die Ausschnitte der Tiere (#542) – wie [facesDir] für Gesichter.
  Directory get tiereDir => Directory(p.join(root.path, 'tiere'));
  Directory get vaultMetadataDir =>
      Directory(p.join(root.path, 'vault_metadata'));
  Directory get trashDir => Directory(p.join(root.path, 'trash'));

  /// Lokaler Stand, welche KI-Modellfassungen die gespeicherten Ergebnisse
  /// erzeugt haben. Enthält nur Katalog-Prüfsummen und Pipeline-Kennungen.
  File get modelProcessingStateFile =>
      File(p.join(root.path, 'model_processing_v1.json'));

  String originalRelativePath(
    DateTime fileCreatedAt,
    String assetId,
    String extension,
  ) {
    final yyyy = fileCreatedAt.year.toString().padLeft(4, '0');
    final mm = fileCreatedAt.month.toString().padLeft(2, '0');
    return p.posix.join('originals', yyyy, mm, '$assetId$extension');
  }

  ///
  /// [zusatz] hängt an den Namen an (`-2`), wenn eine Miniatur neu entsteht:
  /// Verbundene Geräte halten Dateien unter ihrem Namen vor, und eine neue
  /// Datei unter dem alten Namen erreichte sie nie.
  String thumbnailRelativePath(String assetId, [String zusatz = '']) =>
      p.posix.join('thumbnails', '$assetId$zusatz.jpg');

  /// Nur für Formate relevant, die Flutter nicht direkt rendern kann
  /// (HEIC/HEIF, DNG & Co.) – eine größere, konvertierte JPEG-Version für
  /// die Vollbildansicht (Thumbnails bleiben separat und kleiner). Am
  /// Server auch das Ansichtsbild eines grossen JPEG (#333, Zusatz
  /// `-ansicht`, siehe `hatAnsichtsbild`).
  String previewRelativePath(String assetId, [String zusatz = '']) =>
      p.posix.join('previews', '$assetId$zusatz.jpg');

  /// Gerendertes Ergebnis der nicht-destruktiven Entwicklung (siehe
  /// DevelopScreen) – separat von [previewRelativePath], damit sich beide
  /// unabhängig regenerieren lassen (die reine Vorschau z.B. beim
  /// HEIC/RAW-Import, das entwickelte Bild nur bei geänderten Reglern).
  String developedRelativePath(String assetId) =>
      p.posix.join('developed', '$assetId.jpg');

  /// Wohin eine neue Entwicklung von [assetId] kommt: ein neuer Name je
  /// Speichern (#258). Verbundene Geräte holen eine Datei nur, wenn sie
  /// unter ihrem Namen fehlt (siehe [bereit]) – eine neue Fassung unter
  /// [developedRelativePath] erreichte sie nie. Wie in der Handy-App und
  /// im Browser.
  String neuerEntwicklungspfad(String assetId) => p.posix.join(
    'developed',
    '$assetId-${DateTime.now().microsecondsSinceEpoch}.jpg',
  );

  /// Wohin ein neues Ergebnis einer KI-Restaurierung oder des
  /// KI-Entrauschens kommt (siehe RestoreQueueService) – separat von der
  /// Entwicklung, da beide unabhängig voneinander existieren können (die
  /// Restaurierung nimmt das entwickelte Bild als Eingabe). Ein neuer Name
  /// je Ergebnis wie bei [neuerEntwicklungspfad] (#284).
  String neuerRestaurierungspfad(String assetId) => p.posix.join(
    'restored',
    '$assetId-${DateTime.now().microsecondsSinceEpoch}.jpg',
  );

  /// Ergebnis des nicht-destruktiven Video-Zuschnitts (siehe
  /// VideoTrimScreen) – separat von [originalRelativePath], die
  /// Originaldatei wird nie angetastet.
  String trimmedRelativePath(String assetId) =>
      p.posix.join('trimmed', '$assetId.mp4');

  /// Wohin ein neuer Schnitt kommt – ein neuer Name je Speichern, wie bei
  /// [neuerEntwicklungspfad]: Verbundene Geräte halten eine Datei unter
  /// ihrem Namen vor und zeigten sonst den alten Schnitt (#109).
  String neuerSchnittpfad(String assetId) => p.posix.join(
    'trimmed',
    '$assetId-${DateTime.now().microsecondsSinceEpoch}.mp4',
  );

  /// [zusatz] hängt an den Namen an (`-2`), wenn ein Ausschnitt neu
  /// gezeichnet wird (#459) – aus demselben Grund wie bei
  /// [thumbnailRelativePath]: Verbundene Geräte halten Ausschnitte unter
  /// ihrem Namen vor.
  String faceRelativePath(String faceId, [String zusatz = '']) =>
      p.posix.join('faces', '$faceId$zusatz.jpg');

  /// Der Ausschnitt eines Tierfundes (siehe `Tierfunde.ausschnitt`).
  String tierRelativePath(String fundId) =>
      p.posix.join('tiere', '$fundId.jpg');
  String vaultMetadataRelativePath(String assetId) =>
      p.posix.join('vault_metadata', '$assetId.pvm');

  /// Grauwert-Alphamaske einer KI-Objektmaske (siehe MaskEditor,
  /// SegmentationService.maskToOriginalResolution). Nimmt bewusst eine vom
  /// Aufrufer erzeugte UUID statt der Auto-Increment-`id` der DevelopMasks-
  /// Zeile entgegen – die ist erst NACH dem Einfügen der Zeile bekannt, der
  /// Dateiname muss aber schon vorher feststehen, um die Datei zu schreiben.
  String maskRelativePath(String maskFileId) =>
      p.posix.join('masks', '$maskFileId.png');

  /// XMP-Sidecar-Pfad zu einer beliebigen bereits vorhandenen Datei (siehe
  /// xmp_writer.dart) – ein Sidecar muss denselben Basisnamen wie die
  /// tatsächlich auf der Platte liegende Datei tragen, damit Lightroom/
  /// darktable/digiKam ihn beim Ordner-Scan zuordnen. Nimmt bewusst
  /// [filePath] statt einer Asset-ID entgegen und tauscht nur die Endung
  /// aus – funktioniert dadurch gleichermaßen für relative Pfade innerhalb
  /// der Bibliothek (`{assetId}`-basiert) UND für absolute Export-/Backup-
  /// Zielpfade (`originalFileName`-basiert, siehe
  /// ExportService._uniqueDestinationPath), ohne eigene Fallunterscheidung.
  String xmpSidecarPath(String filePath) => p.setExtension(filePath, '.xmp');

  /// Wie darktable die Beilage nennt und sucht: `IMG_1234.CR3.xmp`, mit der
  /// Endung des Originals (#343). So gehören auch `IMG_1234.CR3` und
  /// `IMG_1234.JPG` im selben Ordner nicht zur selben Beilage.
  String xmpSidecarPathDarktable(String filePath) => '$filePath.xmp';

  /// Beide Namen, unter denen eine Beilage zu [filePath] liegen kann.
  List<String> xmpSidecarPfade(String filePath) => [
    xmpSidecarPath(filePath),
    xmpSidecarPathDarktable(filePath),
  ];

  /// Löst einen in der Datenbank gespeicherten Bibliothekspfad auf.
  ///
  /// Datenbankwerte sind auch dann keine vertrauenswürdigen Dateipfade, wenn
  /// die Oberfläche selbst nur von uns erzeugte Werte schreibt: Eine alte,
  /// beschädigte oder von außen eingespielte `library.sqlite` kann absolute
  /// Pfade oder `..`-Segmente enthalten. Ohne diese Grenze würden insbesondere
  /// [deletePermanently] und die Papierkorb-Automatik außerhalb der Bibliothek
  /// lesen oder löschen.
  File absolute(String relativePath) =>
      File(pfadUnter(wurzelpfad, relativePath));

  /// [root] normalisiert und absolut – die Grenze, die [absolute] zieht.
  String get wurzelpfad => p.normalize(p.absolute(root.path));

  /// Der Pfad, den [absolute] für [relativePath] bildet, unter [basis]
  /// (einem [wurzelpfad]). Ohne Instanz, damit ein eigener Isolate viele
  /// Pfade nach denselben Regeln auflösen kann; ihm lässt sich
  /// [StoragePaths] nicht mitgeben (siehe `Vorrat`, #641).
  static String pfadUnter(String basis, String relativePath) {
    if (relativePath.isEmpty || p.isAbsolute(relativePath)) {
      throw ArgumentError.value(
        relativePath,
        'relativePath',
        'Kein relativer Bibliothekspfad',
      );
    }
    final ziel = p.normalize(p.absolute(p.join(basis, relativePath)));
    if (!p.isWithin(basis, ziel)) {
      throw ArgumentError.value(
        relativePath,
        'relativePath',
        'Path leaves the library root',
      );
    }
    return ziel;
  }

  /// Holt eine Datei, die hier fehlt – gesetzt nur in einer mit einem
  /// Server verbundenen Bibliothek (siehe `Dateibeschaffung`). Dort liegen
  /// Originale und Vorschauen erst, wenn jemand sie braucht.
  Future<void> Function(String relativePath)? beschaffe;

  /// Bringt eine hier geschriebene Datei dorthin, wo die Bibliothek wirklich
  /// liegt – in einer verbundenen Kopie zum Server. `null` heisst: Die
  /// Bibliothek liegt hier, es gibt nichts zu tun.
  Future<void> Function(String relativePath)? ablege;

  /// Nach dem Schreiben einer abgeleiteten Datei (entwickeltes Bild, Maske,
  /// Schnitt): in der Kopie zum Server, sonst nichts. Wirft, wenn der
  /// Server sie nicht nimmt – dann darf die Datenbank nicht auf sie zeigen.
  Future<void> abgelegt(String relativePath) async {
    final hoch = ablege;
    if (hoch != null) await hoch(relativePath);
  }

  /// [relativePath] als Datei, die da ist: in einer verbundenen Bibliothek
  /// vorher vom Server geholt, sonst wie [absolute]. Für alles, was eine
  /// Datei ganz liest (Betrachter, Video, Export, Bearbeiten).
  Future<File> bereit(String relativePath) async {
    if (istReferenziert(relativePath)) {
      final katalog = referenzen;
      if (katalog == null) {
        throw const FormatException('pv_referenzen_unbekannt');
      }
      return katalog.lesen(relativePath);
    }
    final f = absolute(relativePath);
    final holen = beschaffe;
    if (holen == null) return f;
    if (!await f.exists()) {
      await holen(relativePath);
    } else {
      // In der Kopie ist die Datei Zwischenspeicher: Die Zeit des letzten
      // Zugriffs entscheidet, was beim Begrenzen zuerst geht.
      try {
        await f.setLastModified(DateTime.now());
      } on FileSystemException {
        // Nur ein Hinweis fürs Aufräumen, kein Grund zu scheitern.
      }
    }
    return f;
  }

  /// Verschiebt eine Originaldatei physisch in den Papierkorb-Ordner (wird
  /// beim "Papierkorb leeren" endgültig gelöscht). Gibt den neuen relativen
  /// Pfad zurück.
  Future<String> moveToPhysicalTrash(String currentRelativePath) async {
    if (istReferenziert(currentRelativePath)) return currentRelativePath;
    final source = absolute(currentRelativePath);
    final target = File(p.join(trashDir.path, p.basename(currentRelativePath)));
    if (await source.exists()) {
      await source.rename(target.path);
    }
    return p.join('trash', p.basename(currentRelativePath));
  }

  Future<void> deletePermanently(String relativePath) async {
    // Der Katalogeintrag darf verschwinden, eine fremd verwaltete Quelle nie.
    if (istReferenziert(relativePath)) {
      await referenzen?.entfernen(relativePath);
      return;
    }
    final file = absolute(relativePath);
    // Kein „gibt es sie?“ vorab: Zwischen Prüfen und Löschen kann ein
    // anderer dieselbe Datei wegräumen. Am Server tat das der Befehl
    // GesichterLoeschen, während ein Nachlauf (#226) dieselben Ausschnitte
    // löschte – der Nachlauf brach daran ab. Was schon weg ist, ist weg.
    try {
      await file.delete();
    } on PathNotFoundException {
      return;
    }
  }

  /// Gesamtgröße aller Originaldateien in Bytes.
  Future<int> totalOriginalsSizeBytes() async {
    var total = 0;
    if (!await originalsDir.exists()) return 0;
    await for (final entity in originalsDir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }

  /// Die Unterordner, die die Bibliothek anlegt – in der Reihenfolge, in
  /// der sie in der Aufstellung stehen sollen.
  static const List<String> belegungsordner = [
    'originals',
    'previews',
    'thumbnails',
    'developed',
    'restored',
    'trimmed',
    'masks',
    'faces',
    'tiere',
    'vault_metadata',
    'luts',
    'trash',
  ];

  /// Was die Bibliothek belegt – nach Teilen aufgeschlüsselt.
  ///
  /// **Warum es das braucht.** Die Anzeige in den Einstellungen zählte
  /// allein `originals/`. Aus dem Erstlauf-Bericht: „Es werden nur
  /// Originale ausgewiesen, Vorschauen und DB-Größe nicht. Speicherbedarf
  /// wird mit 1,57 GB angezeigt, real im Finder 1,75 GB." Die fehlenden
  /// 180 MB sind Vorschauen, Miniaturen, Gesichtsausschnitte und die
  /// Datenbank – alles Dinge, die die App selbst anlegt und die deshalb
  /// gerade interessant sind.
  ///
  /// `library.sqlite` liegt **neben** der Bibliothek, nicht darin, und
  /// wird deshalb eigens gesucht – samt ihrer WAL- und SHM-Nebendateien,
  /// die zusammen durchaus ein paar hundert Megabyte ausmachen können.
  Future<Bibliotheksbelegung> belegung() async {
    final teile = <String, int>{};
    var sonstiges = 0;
    if (await root.exists()) {
      await for (final eintrag in root.list(
        recursive: true,
        followLinks: false,
      )) {
        if (eintrag is! File) continue;
        final laenge = await eintrag.length();
        final rest = p.relative(eintrag.path, from: root.path);
        final erster = p.split(rest).first;
        if (belegungsordner.contains(erster)) {
          teile[erster] = (teile[erster] ?? 0) + laenge;
        } else {
          // Alles, was nicht in einen der bekannten Ordner gehört: eine
          // vergessene Datei, ein Rest aus einer früheren Fassung. Sie
          // unter den Tisch fallen zu lassen hiesse, die Summe wieder zu
          // klein zu machen – und genau das war der Fehler.
          sonstiges += laenge;
        }
      }
    }
    var datenbank = 0;
    final neben = root.parent;
    for (final endung in ['', '-wal', '-shm']) {
      final datei = File(p.join(neben.path, 'library.sqlite$endung'));
      if (await datei.exists()) datenbank += await datei.length();
    }
    return Bibliotheksbelegung(
      teile: teile,
      sonstiges: sonstiges,
      datenbank: datenbank,
    );
  }

  /// Entfernt ausschließlich abgebrochene Schreibreste, die kein gültiger
  /// Bibliotheksbestand sein können. Frische Dateien bleiben unangetastet,
  /// damit eine parallel laufende Einfuhr oder Verschlüsselung nicht gestört
  /// wird.
  Future<({int dateien, int bytes})> bereinigeSchreibreste({
    Duration mindestalter = const Duration(hours: 24),
  }) async {
    var dateien = 0;
    var bytes = 0;
    final grenze = DateTime.now().subtract(mindestalter);
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File ||
          !(entity.path.endsWith('.part') ||
              entity.path.endsWith('.vaulttmp'))) {
        continue;
      }
      try {
        final stat = await entity.stat();
        if (!stat.modified.isBefore(grenze)) continue;
        bytes += stat.size;
        await entity.delete();
        dateien++;
      } on FileSystemException {
        // Zwischen Prüfung und Löschen bereits verschwunden.
      }
    }
    return (dateien: dateien, bytes: bytes);
  }
}

/// Was die Bibliothek belegt, nach Teilen getrennt – siehe
/// [StoragePaths.belegung].
class Bibliotheksbelegung {
  const Bibliotheksbelegung({
    required this.teile,
    required this.sonstiges,
    required this.datenbank,
  });

  /// Bytes je Unterordner, Schlüssel wie der Ordnername.
  final Map<String, int> teile;

  /// Was in keinen der bekannten Ordner fiel.
  final int sonstiges;

  /// `library.sqlite` samt WAL/SHM.
  final int datenbank;

  int get gesamt =>
      datenbank + sonstiges + teile.values.fold<int>(0, (a, b) => a + b);

  /// Die Posten in der Reihenfolge der Aufstellung, ohne die leeren.
  ///
  /// Leere Posten wegzulassen ist kein Verstecken: Eine Zeile „Masken 0
  /// B" sagt nichts, und zehn davon machen die drei, auf die es ankommt,
  /// unauffindbar.
  List<({String name, int bytes})> get posten => [
    for (final ordner in StoragePaths.belegungsordner)
      if ((teile[ordner] ?? 0) > 0) (name: ordner, bytes: teile[ordner]!),
    if (datenbank > 0) (name: 'datenbank', bytes: datenbank),
    if (sonstiges > 0) (name: 'sonstiges', bytes: sonstiges),
  ];
}
