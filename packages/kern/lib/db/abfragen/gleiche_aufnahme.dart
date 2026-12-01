part of '../database.dart';

/// Dieselbe Aufnahme ein zweites Mal aus der Kamerarolle (#516).
///
/// Die Sicherung des Telefons erkennt Vorhandenes an der SHA-256 der Datei.
/// iOS liefert ein Original aber nicht immer mit denselben Bytes: Nach
/// Monaten kam dasselbe Foto mit anders geschriebenen Metadaten (XMP,
/// IPTC-Block, Reihenfolge der Segmente, 70 Bytes bis 2 KB Unterschied) –
/// die Bilddaten gleich, die Prüfsumme nicht. Solange die App sich jedes
/// gesicherte Foto merkte, fiel das nicht auf. Eine neu eingerichtete App
/// prüft alles nur nach Prüfsumme und lud 53 solcher Fotos ein zweites
/// Mal hoch.
///
/// Deshalb gilt eine Datei aus der Kamerarolle auch dann als vorhanden,
/// wenn eine Aufnahme mit denselben Angaben schon da ist und ihre Miniatur
/// dasselbe Bild zeigt (`services/gleiche_aufnahme.dart`). Hier stehen
/// die Angaben:
/// derselbe Name (ohne Gross- und Kleinschreibung), dieselbe Art, dasselbe
/// Format, derselbe Aufnahmezeitpunkt, dieselbe Kamera und dieselben Masse.
///
/// Nur für Dateien aus der Kamerarolle: Das Telefon schickt dort immer das
/// unveränderte Original (eine Bearbeitung kommt als eigener Teil). Am
/// Rechner dagegen kann eine Datei mit demselben Namen und denselben
/// Angaben eine eigene Fassung sein, etwa ein Export ohne Zuschnitt.
extension GleicheAufnahme on AppDatabase {
  /// Aufnahmen mit denselben Angaben, die zuerst, die nicht im Papierkorb
  /// liegen, dann die ältesten. Ohne Masse keine: Daran hängt die Probe.
  Future<List<AssetData>> aufnahmenMitGleichenAngaben({
    required String name,
    required String type,
    required String? dateiformat,
    required DateTime fileCreatedAt,
    required String? kamera,
    required String? modell,
    required int? breite,
    required int? hoehe,
    String? ausser,
  }) async {
    if (breite == null || hoehe == null || name.isEmpty) return const [];
    return customSelect(
      'SELECT * FROM assets '
      'WHERE original_file_name = ? COLLATE NOCASE AND type = ? '
      "AND coalesce(dateiformat, '') = ? AND file_created_at = ? "
      "AND coalesce(camera_make, '') = ? AND coalesce(camera_model, '') = ? "
      'AND width_px = ? AND height_px = ? AND id <> ? '
      'ORDER BY is_trashed, imported_at, rowid',
      variables: [
        Variable<String>(name),
        Variable<String>(type),
        Variable<String>(dateiformat ?? ''),
        Variable<DateTime>(fileCreatedAt),
        Variable<String>(kamera ?? ''),
        Variable<String>(modell ?? ''),
        Variable<int>(breite),
        Variable<int>(hoehe),
        Variable<String>(ausser ?? ''),
      ],
      readsFrom: {assets},
    ).map((z) => assets.map(z.data)).get();
  }
}
