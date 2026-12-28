part of '../database.dart';

// Tabellen: Entscheidungen zu heiklen Fotos beim Teilen (#727).

/// Fotos, die trotz des Hinweises auf einen heiklen Inhalt geteilt werden
/// dürfen – siehe `services/heikle_fotos.dart`.
///
/// **Nur die Entscheidung, nie das Ergebnis der Prüfung.** Was die Prüfung
/// über ein Foto meint, wird bei jedem Teilen neu gerechnet und nirgends
/// abgelegt: keine Spalte, kein Schlagwort, nichts, was mit einer Aufnahme
/// in einen Export, eine XMP-Datei oder einen Link wandern könnte. Hier
/// steht nur „gefragt und mit Ja beantwortet“.
///
/// **Je Aufnahme und abgeglichen.** Wer einmal „Trotzdem teilen“ gesagt
/// hat, wird bei diesem Foto weder am Rechner noch im Browser noch auf dem
/// Telefon wieder gefragt.
class TrotzdemGeteilt extends Table {
  TextColumn get assetId => text()();
  DateTimeColumn get am => dateTime()();

  @override
  Set<Column> get primaryKey => {assetId};
}

/// Fotos, die beim Teilen eines Albums über einen Link „weggelassen“
/// wurden (#727): Der Link zeigt das Album ohne sie.
///
/// **Nur auf dem Server.** Links gibt es nur dort, und ihre Kennung
/// bedeutet auf keinem anderen Gerät etwas; deshalb steht die Tabelle in
/// `Abgleichsplan.nurLokal`. In der Bibliothek des Kontos statt in der
/// Kontendatenbank des Servers, weil sie neben den Aufnahmen stehen muss,
/// auf die sie zeigt: Wird ein Foto endgültig gelöscht, geht seine Zeile
/// mit ([AuswahlAbfragen.deleteAssetRows]).
///
/// Eine Auswahl braucht das nicht: Dort fehlt das Foto einfach in der
/// Liste des Links.
class FreigabeAusnahmen extends Table {
  /// Die Kennung der Freigabe (nicht der Link).
  TextColumn get freigabe => text()();
  TextColumn get assetId => text()();

  @override
  Set<Column> get primaryKey => {freigabe, assetId};
}
