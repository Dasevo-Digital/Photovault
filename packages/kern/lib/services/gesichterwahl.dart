/// **Welche Gesichter beim Export verdeckt werden** (#604).
///
/// Der Datenschutzexport verdeckte bisher jedes erkannte Gesicht. Das ist
/// sicher, aber oft zu viel: Wer Fotos vom Sommerfest an die Grosseltern
/// schickt, will die Familie sehen und nur die Fremden im Hintergrund
/// verbergen; wer sie in einen Vereinsrundbrief gibt, nur die Kinder.
/// Hier steht, wer verdeckt wird – rein, ohne Bilder.
library;

/// Die Wahl beim Export. [alle] verdeckt jedes Gesicht wie bisher; sonst
/// gilt: verdeckt, wer zu mindestens einer der Gruppen gehört.
class Gesichterwahl {
  const Gesichterwahl.alle()
    : alle = true,
      unbenannte = false,
      kinderUnter = null,
      personen = const {};

  const Gesichterwahl({
    this.unbenannte = false,
    this.kinderUnter,
    this.personen = const {},
  }) : alle = false;

  final bool alle;

  /// Gesichter ohne Namen – meist Fremde im Hintergrund.
  final bool unbenannte;

  /// Personen, die zur Aufnahme jünger waren als so viele Jahre. Wer kein
  /// Geburtsdatum hat, bleibt unverdeckt – die App weiss sein Alter nicht.
  final int? kinderUnter;

  /// Bestimmte Personen, nach Kennung.
  final Set<String> personen;

  /// Ob überhaupt etwas verdeckt wird.
  bool get leer =>
      !alle && !unbenannte && kinderUnter == null && personen.isEmpty;

  /// Ob das Gesicht der Person [personId] (`null` = unbenannt), geboren am
  /// [geburt], auf einer Aufnahme vom [aufnahme] verdeckt wird.
  bool verdeckt({
    required String? personId,
    DateTime? geburt,
    required DateTime aufnahme,
  }) {
    if (alle) return true;
    if (personId == null) return unbenannte;
    if (personen.contains(personId)) return true;
    final grenze = kinderUnter;
    if (grenze != null && geburt != null) {
      return alterAm(geburt, aufnahme) < grenze;
    }
    return false;
  }
}

/// Das Alter in vollen Jahren am Tag [am].
int alterAm(DateTime geburt, DateTime am) {
  var jahre = am.year - geburt.year;
  if (am.month < geburt.month ||
      (am.month == geburt.month && am.day < geburt.day)) {
    jahre--;
  }
  return jahre;
}
