part of '../database.dart';

// Tabellen: Tiere und wo sie zu sehen sind (#542).

/// Ein benanntes Tier – „Bello“, „Minka“.
///
/// **Eigene Tabellen statt einer Art-Spalte an [People] und [Faces].**
/// Was an einer Person hängt, gilt für ein Tier fast nie: Stammbaum,
/// Lebensereignisse, Geschlecht für Verwandtschaftsbezeichnungen, die
/// lernende Schwelle aus [FaceMatchFeedback], Augenzustand und
/// Gesichtsschärfe. Vor allem sind die Einbettungen andere: Gesichter
/// tragen 128 Zahlen aus SFace, Tiere 384 aus DINOv2. Eine Art-Spalte
/// hätte jede der rund achtzig Abfragen auf `faces` und `people` zu
/// einer Stelle gemacht, an der ein vergessener Filter ein Tier in den
/// Stammbaum stellt oder eine Tier-Einbettung mit einem Gesichtskern
/// vergleicht – Vektoren verschiedener Länge, deren Ähnlichkeit nichts
/// bedeutet. Getrennt kann die Wiedererkennung der Personen nichts davon
/// treffen, und die wenigen Stellen, an denen Tiere neben Personen
/// erscheinen (Suche nach dem Namen, Angaben zu einer Aufnahme), fragen
/// beide Tabellen ausdrücklich.
@DataClassName('TierData')
class Tiere extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// `hund`, `katze`, `pferd` (siehe `Tierart`), oder `null`, solange es
  /// niemand weiss. Nur zur Anzeige: Die Erkennung verwechselt eine
  /// getigerte Katze gelegentlich mit einem Hund, und deshalb vergleicht
  /// die Wiedererkennung über alle Arten hinweg.
  TextColumn get art => text().nullable()();

  /// Der Ausschnitt eines seiner Funde als Profilbild (relativer Pfad).
  TextColumn get titelbild => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Ein Tier auf einer Aufnahme: wo es steht, sein Ausschnitt und seine
/// Einbettung – wie [Faces] für Gesichter.
///
/// [tierId] ist `null`, solange niemand gesagt hat, wer das ist.
/// Gerechnet wird nur vorgeschlagen; zugeordnet wird von Hand.
@DataClassName('TierfundData')
class Tierfunde extends Table {
  TextColumn get id => text()();
  TextColumn get assetId => text()();
  TextColumn get tierId => text().nullable()();

  /// Was die Erkennung gesehen hat (`hund`, `katze`, `pferd`).
  TextColumn get art => text()();

  /// Wie sicher die Erkennung war (0..1).
  RealColumn get sicherheit => real()();

  /// Der Kasten, relativ zum Bild (0..1) – wie bei [Faces].
  RealColumn get boxX => real()();
  RealColumn get boxY => real()();
  RealColumn get boxW => real()();
  RealColumn get boxH => real()();

  /// Der quadratische Ausschnitt (relativer Pfad, `tiere/<id>.jpg`).
  TextColumn get ausschnitt => text().nullable()();

  /// 384 Zahlen aus DINOv2 (siehe `Tiererkennung.einbetten`), als Blob
  /// wie die übrigen Einbettungen.
  BlobColumn get einbettung => blob().nullable()();

  /// Beiseitegelegt: kein Tier, ein fremdes, eines, das niemand benennen
  /// will. Wie [Faces.isIgnored] ein Merkmal statt eines Löschens – der
  /// nächste Lauf fände die Stelle sonst wieder.
  BoolColumn get beiseite => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
