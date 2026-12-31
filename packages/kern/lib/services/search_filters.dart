/// Bedeutung des freien Textfelds im Suchoptionen-Panel – exklusiv wählbar,
/// analog zu Immichs "Suche nach Typ". "Voller Ordnerpfad oder Ordner" fehlt
/// bewusst: passt nicht zu PhotoVaults Datenmodell (die App organisiert die
/// Bibliothek selbst, es gibt keine vom Nutzer sichtbaren Ordner).
/// Wo ein Suchbegriff gesucht wird. [transkript] ist das in Videos
/// Gesprochene (siehe WhisperService). [ueberall] ist die Textsuche von
/// Browser und Handy: jedes Wort als Wortanfang in Namen, Beschreibungen,
/// erkanntem Text, Schlagwörtern, Orten und Personen (siehe
/// `textfundstellen`) – seit #187 auch am Rechner.
enum SearchTextMode {
  context,
  filename,
  description,
  ocr,
  caption,
  transkript,
  ueberall,
}

enum MediaTypeFilter { all, image, video }

/// Bündelt alle Filter des Suchoptionen-Panels. Unveränderlich – Änderungen
/// laufen über [copyWith], damit der Panel-Zustand sich wie ein einzelner
/// Wert handhaben lässt.
class SearchFilters {
  final List<String> personIds;

  /// Personen, die **nicht** auf dem Foto sein dürfen („Anna ohne Max").
  final List<String> ohnePersonIds;

  /// Tiere, die auf dem Foto sein müssen (#542) – wie [personIds].
  final List<String> tierIds;
  final SearchTextMode textMode;
  final String query;
  final List<String> tagIds;

  /// Schlagwörter, die das Foto **nicht** tragen darf.
  final List<String> ohneTagIds;
  final bool noTag;
  final String? cameraMake;
  final String? cameraModel;
  final String? lensModel;
  final String? locationCountry;
  final String? locationState;
  final String? locationCity;

  /// Ein eigener Ort („Zuhause“, #542) als Kennung – gespeichert wird die
  /// Kennung und nicht der Kreis, damit eine gemerkte Suche dem Ort folgt,
  /// wenn er verschoben wird.
  final String? eigenerOrtId;
  final DateTime? startDate;
  final DateTime? endDate;
  final MediaTypeFilter mediaType;
  final bool favoritesOnly;

  /// Nur, was im Archiv liegt (#304) – für die Ansicht „Archiv“.
  final bool nurArchiv;
  final bool notInAnyAlbum;
  final int? minRating;
  final Set<String> colorLabels;

  /// Dateiformate, kleingeschrieben und ohne Punkt (`dng`, `cr3`).
  /// Leer heisst „alle" – wie bei [colorLabels].
  ///
  /// Bewusst KEIN eigenes Feld für „nur RAW": Die Gruppe füllt in der
  /// Oberfläche nur diesen Satz mit den RAW-Endungen, die in der
  /// Bibliothek tatsächlich vorkommen. So bleibt in der Abfrage eine
  /// einzige Wahrheit – und eine gespeicherte Suche findet morgen
  /// dasselbe wie heute, statt sich mit jedem neuen Format zu ändern.
  final Set<String> formate;
  final int? minIso;
  final int? maxIso;
  final double? minFNumber;
  final double? maxFNumber;
  final double? minFocalLengthMm;
  final double? maxFocalLengthMm;

  /// "Nur unscharfe anzeigen" – Fotos mit `sharpnessScore <= maxSharpnessScore`.
  final double? maxSharpnessScore;

  /// Nur Aufnahmen, deren Datum geraten ist (siehe
  /// [Assets.datumGeschaetzt]).
  ///
  /// Der Weg, die 1097 betroffenen Aufnahmen dieser Bibliothek überhaupt
  /// zu Gesicht zu bekommen – und, zusammen mit der Sammelbearbeitung,
  /// gleich einem Datum von Hand zuzuführen. Es gibt bewusst keinen
  /// Umkehrfilter „nur mit gemessenem Datum": Das ist der Normalfall, und
  /// ein Filter dafür wäre ein Kreuz, das man einmal setzt und nie wieder
  /// findet.
  final bool nurGeschaetztesDatum;

  /// Aus einer Kamera oder empfangen – siehe [Aufnahmeherkunft].
  final Aufnahmeherkunft herkunft;

  const SearchFilters({
    this.personIds = const [],
    this.ohnePersonIds = const [],
    this.tierIds = const [],
    this.textMode = SearchTextMode.context,
    this.query = '',
    this.tagIds = const [],
    this.ohneTagIds = const [],
    this.noTag = false,
    this.cameraMake,
    this.cameraModel,
    this.lensModel,
    this.locationCountry,
    this.locationState,
    this.locationCity,
    this.eigenerOrtId,
    this.startDate,
    this.endDate,
    this.mediaType = MediaTypeFilter.all,
    this.favoritesOnly = false,
    this.nurArchiv = false,
    this.notInAnyAlbum = false,
    this.minRating,
    this.colorLabels = const {},
    this.formate = const {},
    this.minIso,
    this.maxIso,
    this.minFNumber,
    this.maxFNumber,
    this.minFocalLengthMm,
    this.maxFocalLengthMm,
    this.maxSharpnessScore,
    this.nurGeschaetztesDatum = false,
    this.herkunft = Aufnahmeherkunft.alle,
  });

  bool get isEmpty =>
      personIds.isEmpty &&
      ohnePersonIds.isEmpty &&
      tierIds.isEmpty &&
      query.trim().isEmpty &&
      tagIds.isEmpty &&
      ohneTagIds.isEmpty &&
      !noTag &&
      cameraMake == null &&
      cameraModel == null &&
      lensModel == null &&
      locationCountry == null &&
      locationState == null &&
      locationCity == null &&
      eigenerOrtId == null &&
      startDate == null &&
      endDate == null &&
      mediaType == MediaTypeFilter.all &&
      !favoritesOnly &&
      !nurArchiv &&
      !notInAnyAlbum &&
      minRating == null &&
      colorLabels.isEmpty &&
      formate.isEmpty &&
      minIso == null &&
      maxIso == null &&
      minFNumber == null &&
      maxFNumber == null &&
      minFocalLengthMm == null &&
      maxFocalLengthMm == null &&
      maxSharpnessScore == null &&
      !nurGeschaetztesDatum &&
      herkunft == Aufnahmeherkunft.alle;

  /// Da `null` bei den optionalen String-/Zahlen-Feldern eine gültige
  /// Bedeutung hat ("kein Filter"), braucht `copyWith` für sie explizite
  /// "soll gelöscht werden"-Flags statt einfach `value ?? oldValue` – sonst
  /// ließe sich ein einmal gesetzter Filter nie wieder entfernen.
  SearchFilters copyWith({
    List<String>? personIds,
    List<String>? ohnePersonIds,
    List<String>? tierIds,
    SearchTextMode? textMode,
    String? query,
    List<String>? tagIds,
    List<String>? ohneTagIds,
    bool? noTag,
    String? cameraMake,
    bool clearCameraMake = false,
    String? cameraModel,
    bool clearCameraModel = false,
    String? lensModel,
    bool clearLensModel = false,
    String? locationCountry,
    bool clearLocationCountry = false,
    String? locationState,
    bool clearLocationState = false,
    String? locationCity,
    bool clearLocationCity = false,
    String? eigenerOrtId,
    bool clearEigenerOrt = false,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    MediaTypeFilter? mediaType,
    bool? favoritesOnly,
    bool? nurArchiv,
    bool? nurGeschaetztesDatum,
    Aufnahmeherkunft? herkunft,
    bool? notInAnyAlbum,
    int? minRating,
    bool clearMinRating = false,
    Set<String>? colorLabels,
    Set<String>? formate,
    int? minIso,
    bool clearMinIso = false,
    int? maxIso,
    bool clearMaxIso = false,
    double? minFNumber,
    bool clearMinFNumber = false,
    double? maxFNumber,
    bool clearMaxFNumber = false,
    double? minFocalLengthMm,
    bool clearMinFocalLengthMm = false,
    double? maxFocalLengthMm,
    bool clearMaxFocalLengthMm = false,
    double? maxSharpnessScore,
    bool clearMaxSharpnessScore = false,
  }) {
    return SearchFilters(
      personIds: personIds ?? this.personIds,
      ohnePersonIds: ohnePersonIds ?? this.ohnePersonIds,
      tierIds: tierIds ?? this.tierIds,
      textMode: textMode ?? this.textMode,
      query: query ?? this.query,
      tagIds: tagIds ?? this.tagIds,
      ohneTagIds: ohneTagIds ?? this.ohneTagIds,
      noTag: noTag ?? this.noTag,
      cameraMake: clearCameraMake ? null : (cameraMake ?? this.cameraMake),
      cameraModel: clearCameraModel ? null : (cameraModel ?? this.cameraModel),
      lensModel: clearLensModel ? null : (lensModel ?? this.lensModel),
      locationCountry: clearLocationCountry
          ? null
          : (locationCountry ?? this.locationCountry),
      locationState: clearLocationState
          ? null
          : (locationState ?? this.locationState),
      locationCity: clearLocationCity
          ? null
          : (locationCity ?? this.locationCity),
      eigenerOrtId: clearEigenerOrt
          ? null
          : (eigenerOrtId ?? this.eigenerOrtId),
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      mediaType: mediaType ?? this.mediaType,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      nurArchiv: nurArchiv ?? this.nurArchiv,
      nurGeschaetztesDatum: nurGeschaetztesDatum ?? this.nurGeschaetztesDatum,
      herkunft: herkunft ?? this.herkunft,
      notInAnyAlbum: notInAnyAlbum ?? this.notInAnyAlbum,
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      colorLabels: colorLabels ?? this.colorLabels,
      formate: formate ?? this.formate,
      minIso: clearMinIso ? null : (minIso ?? this.minIso),
      maxIso: clearMaxIso ? null : (maxIso ?? this.maxIso),
      minFNumber: clearMinFNumber ? null : (minFNumber ?? this.minFNumber),
      maxFNumber: clearMaxFNumber ? null : (maxFNumber ?? this.maxFNumber),
      minFocalLengthMm: clearMinFocalLengthMm
          ? null
          : (minFocalLengthMm ?? this.minFocalLengthMm),
      maxFocalLengthMm: clearMaxFocalLengthMm
          ? null
          : (maxFocalLengthMm ?? this.maxFocalLengthMm),
      maxSharpnessScore: clearMaxSharpnessScore
          ? null
          : (maxSharpnessScore ?? this.maxSharpnessScore),
    );
  }

  /// Für "Gespeicherte Suchen" (siehe AppDatabase.createSavedSearch): der
  /// komplette Filter-Zustand wird als JSON in der DB abgelegt, statt (wie
  /// ein normales Album) eine feste Foto-Liste zu speichern – beim erneuten
  /// Öffnen läuft die Suche live gegen die aktuelle Bibliothek.
  Map<String, dynamic> toJson() => {
    'personIds': personIds,
    'ohnePersonIds': ohnePersonIds,
    'tierIds': tierIds,
    'textMode': textMode.name,
    'query': query,
    'tagIds': tagIds,
    'ohneTagIds': ohneTagIds,
    'noTag': noTag,
    'cameraMake': cameraMake,
    'cameraModel': cameraModel,
    'lensModel': lensModel,
    'locationCountry': locationCountry,
    'locationState': locationState,
    'locationCity': locationCity,
    'eigenerOrtId': ?eigenerOrtId,
    'startDate': startDate?.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'mediaType': mediaType.name,
    'favoritesOnly': favoritesOnly,
    'nurArchiv': nurArchiv,
    'nurGeschaetztesDatum': nurGeschaetztesDatum,
    'herkunft': herkunft.name,
    'notInAnyAlbum': notInAnyAlbum,
    'minRating': minRating,
    'colorLabels': colorLabels.toList(),
    'formate': formate.toList(),
    'minIso': minIso,
    'maxIso': maxIso,
    'minFNumber': minFNumber,
    'maxFNumber': maxFNumber,
    'minFocalLengthMm': minFocalLengthMm,
    'maxFocalLengthMm': maxFocalLengthMm,
    'maxSharpnessScore': maxSharpnessScore,
  };

  factory SearchFilters.fromJson(Map<String, dynamic> json) => SearchFilters(
    personIds: (json['personIds'] as List<dynamic>? ?? const []).cast<String>(),
    ohnePersonIds: (json['ohnePersonIds'] as List<dynamic>? ?? const [])
        .cast<String>(),
    tierIds: (json['tierIds'] as List<dynamic>? ?? const []).cast<String>(),
    textMode: SearchTextMode.values.byName(
      json['textMode'] as String? ?? 'context',
    ),
    query: json['query'] as String? ?? '',
    tagIds: (json['tagIds'] as List<dynamic>? ?? const []).cast<String>(),
    ohneTagIds: (json['ohneTagIds'] as List<dynamic>? ?? const [])
        .cast<String>(),
    noTag: json['noTag'] as bool? ?? false,
    cameraMake: json['cameraMake'] as String?,
    cameraModel: json['cameraModel'] as String?,
    lensModel: json['lensModel'] as String?,
    locationCountry: json['locationCountry'] as String?,
    locationState: json['locationState'] as String?,
    locationCity: json['locationCity'] as String?,
    eigenerOrtId: json['eigenerOrtId'] as String?,
    startDate: json['startDate'] != null
        ? DateTime.parse(json['startDate'] as String)
        : null,
    endDate: json['endDate'] != null
        ? DateTime.parse(json['endDate'] as String)
        : null,
    mediaType: MediaTypeFilter.values.byName(
      json['mediaType'] as String? ?? 'all',
    ),
    favoritesOnly: json['favoritesOnly'] as bool? ?? false,
    nurArchiv: json['nurArchiv'] as bool? ?? false,
    nurGeschaetztesDatum: json['nurGeschaetztesDatum'] as bool? ?? false,
    // Unbekannt (ältere Fassung oder Tippfehler) heisst: kein Filter.
    herkunft:
        Aufnahmeherkunft.values.asNameMap()[json['herkunft']] ??
        Aufnahmeherkunft.alle,
    notInAnyAlbum: json['notInAnyAlbum'] as bool? ?? false,
    minRating: json['minRating'] as int?,
    colorLabels: (json['colorLabels'] as List<dynamic>? ?? const [])
        .cast<String>()
        .toSet(),
    formate: (json['formate'] as List<dynamic>? ?? const [])
        .cast<String>()
        .toSet(),
    minIso: json['minIso'] as int?,
    maxIso: json['maxIso'] as int?,
    minFNumber: (json['minFNumber'] as num?)?.toDouble(),
    maxFNumber: (json['maxFNumber'] as num?)?.toDouble(),
    minFocalLengthMm: (json['minFocalLengthMm'] as num?)?.toDouble(),
    maxFocalLengthMm: (json['maxFocalLengthMm'] as num?)?.toDouble(),
    maxSharpnessScore: (json['maxSharpnessScore'] as num?)?.toDouble(),
  );
}

/// Woher eine Aufnahme kommt – Apples „Von mir aufgenommen“ (iOS 27),
/// hier ohne Gerätebindung.
///
/// **Aus einer Kamera** heisst: Die Datei trägt Hersteller und Modell
/// einer Kamera, und ihr Name ist keiner, den ein Bote vergibt. Alles
/// andere gilt als **empfangen**: was über WhatsApp, Signal oder Telegram
/// kam (die Boten streichen die Kameradaten und benennen um), Bildschirm-
/// fotos und Bilder aus dem Netz.
///
/// Ein Foto, das jemand anderes mit seiner Kamera gemacht und unverändert
/// geschickt hat – per AirDrop, als Datei –, trägt dessen Kameradaten und
/// zählt als „aus einer Kamera“. Wem die Kamera gehörte, steht nicht in
/// der Datei.
enum Aufnahmeherkunft { alle, kamera, empfangen }

/// Namen, die Boten, Bildschirmfotos und Bildschirmaufnahmen vergeben – als
/// `LIKE`-Muster auf den kleingeschriebenen Dateinamen.
///
/// Bildschirmaufnahmen sind Videos und zählen seit #722 nur über den Namen
/// als empfangen (#744). Ohne ihre Muster galten sie als Kameravideo: Die
/// Regel „Ins Archiv legen“ und die Aufräumliste „Empfangenes“ übersahen sie.
const botennamen = [
  'img-%-wa%', // WhatsApp: IMG-20240512-WA0003.jpg
  'vid-%-wa%',
  'signal-%', // Signal: signal-2024-05-12-101500.jpg
  'photo_____-__-__%', // Telegram: photo_2024-05-12_10-15-00.jpg
  'video_____-__-__%',
  'screenshot%',
  'screen shot%',
  'bildschirmfoto%',
  'scr-%', // Samsung: Screenshot als SCR-…
  // Bildschirmaufnahmen (#744):
  'rpreplay_%', // iPhone bis iOS 17: RPReplay_Final1715508900.MP4
  'screenrecording%', // iPhone ab iOS 18: ScreenRecording_05-12-2024 10-15-00_1.MP4
  // Samsung und Pixel: Screen_Recording_20240512-101500_Chrome.mp4; der
  // Unterstrich steht für ein Zeichen, trifft also auch den Mac
  // („Screen Recording 2024-05-12 at 10.15.00.mov“).
  'screen_recording%',
  'screenrecorder%', // Xiaomi: Screenrecorder-2024-05-12-10-15-00-123.mp4
  'screen-________-______%', // Android ab 11: screen-20240512-101500.mp4
  'bildschirmaufnahme%', // Mac auf Deutsch: Bildschirmaufnahme 2024-05-12 um …
];

/// Die Muster aus [botennamen], die Bildschirmfotos meinen – für die
/// Aufräumliste „Bildschirmfotos“ (#723), getrennt von „Empfangen“.
const bildschirmfotonamen = [
  'screenshot%',
  'screen shot%',
  'bildschirmfoto%',
  'scr-%',
];

/// Die Muster aus [botennamen] als Ausdrücke – `%` heisst beliebig viel,
/// `_` genau ein Zeichen, wie bei `LIKE`.
final _botenmuster = [
  for (final m in botennamen)
    RegExp(
      '^${m.split('').map((z) => switch (z) {
        '%' => '.*',
        '_' => '.',
        _ => RegExp.escape(z),
      }).join()}\$',
      dotAll: true,
      unicode: true,
    ),
];

/// Woher eine Aufnahme kommt – in Dart, was der Suchfilter in SQL prüft
/// (siehe [Aufnahmeherkunft], `kameraSql` und `empfangenSql`): empfangen
/// mit einem Namen aus [botennamen], sonst ein Foto ohne Hersteller.
///
/// **Videos nur nach dem Namen.** Viele Kameras schreiben den Hersteller
/// nicht dorthin, wo `kameraAusMoov` ihn liest (Canon und Olympus etwa in
/// einen eigenen Block). Ohne Hersteller galt jedes solche Video als
/// empfangen: Die Regel „Ins Archiv legen“ räumte eigene Kameravideos weg,
/// und das Aufräumen bot sie unter „Empfangenes“ zum Löschen an.
///
/// Für die Regeln beim Import (#722), die eine Aufnahme einzeln ansehen.
Aufnahmeherkunft herkunftVon({
  required String? hersteller,
  required String dateiname,
  required bool istVideo,
}) {
  final name = dateiname.toLowerCase();
  if (_botenmuster.any((m) => m.hasMatch(name))) {
    return Aufnahmeherkunft.empfangen;
  }
  return istVideo || (hersteller != null && hersteller.isNotEmpty)
      ? Aufnahmeherkunft.kamera
      : Aufnahmeherkunft.empfangen;
}

/// „Aus einer Kamera“ als SQL-Bedingung auf `assets` – dieselbe Regel wie
/// [herkunftVon]: ein Video oder ein Foto mit Hersteller, beide ohne einen
/// Namen aus [botennamen]. Nie `NULL`, darf also verneint werden: Ohne
/// Hersteller wäre `<> ''` NULL, darum steht `IS NOT NULL` davor.
/// [spalten] steht vor den Spaltennamen, etwa `assets.`.
String kameraSql([String spalten = '']) =>
    "((${spalten}type = 'VIDEO' OR (${spalten}camera_make IS NOT NULL "
    "AND ${spalten}camera_make <> '')) "
    'AND NOT (${[for (final m in botennamen) "lower(${spalten}original_file_name) LIKE '$m'"].join(' OR ')}))';

/// „Empfangen“ als SQL-Bedingung auf `assets` – dieselbe wie der Suchfilter
/// (`Aufnahmeherkunft.empfangen`), für Abfragen in rohem SQL: die
/// Zeitleiste ohne Empfangenes und die Aufräumlisten (#722, #723).
/// [spalten] steht vor den Spaltennamen, etwa `assets.`.
String empfangenSql([String spalten = '']) => '(NOT ${kameraSql(spalten)})';
