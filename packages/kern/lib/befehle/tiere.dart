part of 'befehl.dart';

// Tiere benennen (#542) – wie die Personen, nur ohne Stammbaum.

/// Ein neues Tier; die Kennung vergibt, wer den Befehl erzeugt.
final class TierAnlegen extends Befehl<void> {
  const TierAnlegen(this.tierId, this.name, {this.tierart});

  static TierAnlegen aus(Map<String, Object?> w) => TierAnlegen(
    w['tierId']! as String,
    w['name']! as String,
    tierart: w['tierart'] as String?,
  );

  final String tierId;
  final String name;

  /// `hund`, `katze`, `pferd` – oder `null`.
  final String? tierart;

  @override
  String get art => 'tierAnlegen';

  @override
  Map<String, Object?> get werte => {
    'tierId': tierId,
    'name': name,
    'tierart': ?tierart,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.tierAnlegen(tierId, name, art: tierart);
}

final class TierUmbenennen extends Befehl<void> {
  const TierUmbenennen(this.tierId, this.name);

  static TierUmbenennen aus(Map<String, Object?> w) =>
      TierUmbenennen(w['tierId']! as String, w['name']! as String);

  final String tierId;
  final String name;

  @override
  String get art => 'tierUmbenennen';

  @override
  Map<String, Object?> get werte => {'tierId': tierId, 'name': name};

  @override
  Future<void> anwenden(AppDatabase db) => db.tierUmbenennen(tierId, name);
}

/// Funde einem Tier zuordnen – auch beiseitegelegte, die damit
/// zurückkommen.
final class TierfundeZuordnen extends Befehl<void> {
  const TierfundeZuordnen(this.fundIds, this.tierId);

  static TierfundeZuordnen aus(Map<String, Object?> w) =>
      TierfundeZuordnen(_kennungen(w['fundIds']), w['tierId']! as String);

  final List<String> fundIds;
  final String tierId;

  @override
  String get art => 'tierfundeZuordnen';

  @override
  Map<String, Object?> get werte => {'fundIds': fundIds, 'tierId': tierId};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.tierfundeZuordnen(fundIds, tierId);
}

/// Funden den Namen wieder abnehmen.
final class TierfundeLoesen extends Befehl<void> {
  const TierfundeLoesen(this.fundIds);

  static TierfundeLoesen aus(Map<String, Object?> w) =>
      TierfundeLoesen(_kennungen(w['fundIds']));

  final List<String> fundIds;

  @override
  String get art => 'tierfundeLoesen';

  @override
  Map<String, Object?> get werte => {'fundIds': fundIds};

  @override
  Future<void> anwenden(AppDatabase db) => db.tierfundeLoesen(fundIds);
}

/// Funde beiseitelegen (kein Tier, ein fremdes) oder zurückholen.
final class TierfundeBeiseitelegen extends Befehl<void> {
  const TierfundeBeiseitelegen(this.fundIds, this.beiseite);

  static TierfundeBeiseitelegen aus(Map<String, Object?> w) =>
      TierfundeBeiseitelegen(_kennungen(w['fundIds']), w['beiseite']! as bool);

  final List<String> fundIds;
  final bool beiseite;

  @override
  String get art => 'tierfundeBeiseitelegen';

  @override
  Map<String, Object?> get werte => {'fundIds': fundIds, 'beiseite': beiseite};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.tierfundeBeiseitelegen(fundIds, beiseite);
}

/// Das Profilbild eines Tieres: der Ausschnitt eines seiner Funde.
final class TierTitelbildSetzen extends Befehl<void> {
  const TierTitelbildSetzen(this.tierId, this.ausschnitt);

  static TierTitelbildSetzen aus(Map<String, Object?> w) =>
      TierTitelbildSetzen(w['tierId']! as String, w['ausschnitt']! as String);

  final String tierId;

  /// Pfad des Ausschnitts, relativ zur Bibliothek.
  final String ausschnitt;

  @override
  String get art => 'tierTitelbildSetzen';

  @override
  Map<String, Object?> get werte => {
    'tierId': tierId,
    'ausschnitt': ausschnitt,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.tierTitelbildSetzen(tierId, ausschnitt);
}

/// Zwei Tiere sind dasselbe: [entfernen] geht in [behalten] auf.
final class TiereZusammenfuehren extends Befehl<void> {
  const TiereZusammenfuehren({required this.behalten, required this.entfernen});

  static TiereZusammenfuehren aus(Map<String, Object?> w) =>
      TiereZusammenfuehren(
        behalten: w['behalten']! as String,
        entfernen: w['entfernen']! as String,
      );

  final String behalten;
  final String entfernen;

  @override
  String get art => 'tiereZusammenfuehren';

  @override
  Map<String, Object?> get werte => {
    'behalten': behalten,
    'entfernen': entfernen,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.tiereZusammenfuehren(behalten: behalten, entfernen: entfernen);
}

/// Ein Tier löschen; seine Funde bleiben, nur ohne Namen.
final class TierLoeschen extends Befehl<void> {
  const TierLoeschen(this.tierId);

  static TierLoeschen aus(Map<String, Object?> w) =>
      TierLoeschen(w['tierId']! as String);

  final String tierId;

  @override
  String get art => 'tierLoeschen';

  @override
  Map<String, Object?> get werte => {'tierId': tierId};

  @override
  Future<void> anwenden(AppDatabase db) => db.tierLoeschen(tierId);
}
