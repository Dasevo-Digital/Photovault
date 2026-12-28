part of 'befehl.dart';

/// Diese Aufnahmen trotz des Hinweises auf einen heiklen Inhalt teilen –
/// und bei ihnen nicht wieder fragen (#727, siehe
/// `services/heikle_fotos.dart`).
///
/// Der Befehl trägt nur Kennungen und den Zeitpunkt, nie, was die Prüfung
/// gemeint hat: Er steht in der Warteschlange des Abgleichs und im
/// Protokoll des Servers.
final class TrotzdemTeilen extends Befehl<void> {
  const TrotzdemTeilen(this.ids, this.am);

  static TrotzdemTeilen aus(Map<String, Object?> w) =>
      TrotzdemTeilen(_kennungen(w['ids']), DateTime.parse(w['am']! as String));

  final List<String> ids;

  /// Wann gefragt wurde – aus dem Befehl, damit jede Kopie dieselbe Zeile
  /// hält.
  final DateTime am;

  @override
  String get art => 'trotzdemTeilen';

  @override
  Map<String, Object?> get werte => {
    'ids': ids,
    // In UTC, wie bei AlbumAnlegen: Sonst läse der Server die Zeit in
    // seiner eigenen Zone.
    'am': am.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.merkeTrotzdemGeteilt(ids, am);
}
