import 'dart:ui';

/// Welche Sprache die App spricht – in ihrer Oberfläche und überall
/// ausserhalb: in Benachrichtigungen, im Widget und beim Teilen (#733).
///
/// **Die Regel.** Gilt eine Wahl aus den Einstellungen (Deutsch oder
/// Englisch), dann sie. Sonst die erste Sprache des Telefons, die die App
/// kann; kann sie keine davon, Englisch ([ersatz]).
///
/// **Warum.** Vorher galten drei Regeln: Die App fiel auf Deutsch zurück,
/// die iOS-Erweiterungen nahmen Deutsch nur bei deutscher Telefonsprache
/// und sonst Englisch, unter Android das Widget Englisch und die
/// Benachrichtigung Deutsch. Ein Telefon auf Französisch zeigte so die App
/// deutsch und Widget und Teilen englisch, und die Wahl in den
/// Einstellungen galt nur in der App. Englisch als Ersatz, weil die Texte,
/// die das System selbst auswählt (Widgetauswahl unter iOS, Ressourcen
/// unter Android), ohnehin darauf zurückfallen.
///
/// Dieselbe Regel steht in `ios/Gemeinsam/GemeinsameVerbindung.swift`
/// (`Sprache`) und in `android/app/src/main/kotlin/…/Sprachwahl.kt`; die
/// Wahl bekommen sie über `Gemeinsam.setzeSprache`.
abstract final class Sprachregel {
  /// Was die App kann.
  static const bekannt = {'de', 'en'};

  /// Für jede andere Sprache des Telefons.
  static const ersatz = 'en';

  /// Die Sprache für die Wahl [gewaehlt] (`null`: automatisch) und die
  /// Sprachen des Telefons [telefon], die wichtigste zuerst.
  static Locale fuer(String? gewaehlt, List<Locale> telefon) {
    if (gewaehlt != null && bekannt.contains(gewaehlt)) return Locale(gewaehlt);
    for (final l in telefon) {
      if (bekannt.contains(l.languageCode)) return Locale(l.languageCode);
    }
    return const Locale(ersatz);
  }

  /// Die Wahl aus den Einstellungen in diesem Prozess: Die App setzt sie
  /// beim Öffnen der Kopie und bei jeder Änderung, die Sicherung im
  /// Hintergrund aus der Verbindungsdatei.
  static String? gewaehlt;

  /// Die Sprache für Texte ohne Oberfläche – Benachrichtigungen und
  /// Anzeigen des Systems.
  static Locale get aktuell =>
      fuer(gewaehlt, PlatformDispatcher.instance.locales);

  /// Für `MaterialApp.localeListResolutionCallback`: Ohne Wahl fiel Flutter
  /// auf die erste unterstützte Sprache zurück, Deutsch.
  static Locale aufloesen(List<Locale>? telefon, Iterable<Locale> _) =>
      fuer(null, telefon ?? const []);
}
