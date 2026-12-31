import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ritualplan.dart';

/// Warum die Kamera eines Rituals nicht aufging.
enum Kamerafehler {
  /// Das Gerät hat keine (der Simulator, manche Tablets).
  keineKamera,

  /// Der Nutzer hat der App die Kamera nicht erlaubt.
  keinZugriff,

  /// Das Foto liess sich nicht ablegen.
  anderer,
}

/// Der Weg zu den Mitteilungen und zur Kamera der Rituale (#725) –
/// `ios/Runner/Rituale.swift` und `android/…/Ritualerinnerung.kt`.
///
/// Ausserhalb von iOS und Android, in Tests und in der Engine der
/// Hintergrundaufgabe tut er nichts.
abstract final class Ritualkanal {
  static const _kanal = MethodChannel('de.dasevo.photovault/rituale');

  static bool get _telefon =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  /// Plant genau [erinnerungen] ein – was vorher geplant war, fällt weg –
  /// und nimmt die schon gezeigten Mitteilungen [zurueck], deren Foto
  /// inzwischen da ist.
  ///
  /// Wirft [PlatformException], wenn das System Erinnerungen ablehnt (iOS
  /// ohne Erlaubnis für Mitteilungen): Der `Ritualplaner` merkt sich den
  /// Plan dann nicht und versucht es beim nächsten Anlass wieder.
  static Future<void> plane(
    List<Ritualerinnerung> erinnerungen, {
    List<Ritualerinnerung> zurueck = const [],
  }) async {
    if (!_telefon) return;
    try {
      await _kanal.invokeMethod<void>('plane', {
        'erinnerungen': [for (final e in erinnerungen) e.alsKarte()],
        'zurueck': [for (final e in zurueck) e.alsKarte()],
      });
    } on MissingPluginException {
      // In Tests und in der Hintergrund-Engine der Sicherung.
    } on FlutterError {
      // Ohne Binding.
    }
  }

  /// Ruft [methode]; ohne Gegenstück `null`.
  static Future<T?> _rufe<T>(String methode, [Object? werte]) async {
    if (!_telefon) return null;
    try {
      return await _kanal.invokeMethod<T>(methode, werte);
    } on MissingPluginException {
      // In Tests und in der Hintergrund-Engine der Sicherung.
    } on FlutterError {
      // Ohne Binding: Tests der Sitzung ohne Oberfläche.
    } on PlatformException catch (f) {
      debugPrint('Rituale ($methode): $f');
    }
    return null;
  }

  /// Ob Mitteilungen erlaubt sind; `null`, wenn es sich nicht sagen lässt.
  static Future<bool?> erlaubt() => _rufe<bool>('erlaubt');

  /// Fragt nach der Erlaubnis für Mitteilungen – unter iOS beim ersten Mal,
  /// unter Android ab 13. Die kleinste Abfrage für die Rituale; die
  /// Sicherung fragt für ihre Meldung selbst.
  ///
  /// Fragt das System nicht mehr, weil der Nutzer abgelehnt hat, öffnen
  /// mit [einstellungen] die Einstellungen der App für Mitteilungen.
  static Future<bool?> erlaube({bool einstellungen = false}) =>
      _rufe<bool>('erlaube', {'einstellungen': einstellungen});

  /// Das Album des Rituals, auf dessen Mitteilung getippt wurde – danach
  /// ist es vergessen. `null`, wenn keine wartet.
  static Future<String?> offenes() async {
    final a = await _rufe<String>('offen');
    return a == null || a.isEmpty ? null : a;
  }

  /// [neu] läuft, wenn ein Tipp kommt, während die App schon läuft.
  static void beiNeuem(VoidCallback? neu) {
    if (!_telefon) return;
    try {
      _kanal.setMethodCallHandler(
        neu == null
            ? null
            : (aufruf) async {
                if (aufruf.method == 'neu') neu();
              },
      );
    } on FlutterError {
      // Ohne Binding.
    }
  }

  /// Öffnet die Kamera und gibt den Pfad des Fotos zurück (ein JPEG im
  /// Zwischenspeicher der App); `null`, wenn der Nutzer abbricht.
  ///
  /// Unter iOS liegt [vorlage], das letzte Foto des Rituals, halb
  /// durchsichtig über dem Sucher; die [texte] beschriften die Knöpfe für
  /// VoiceOver. Unter Android öffnet sich die Kamera des Systems, ohne
  /// Vorlage; ging dort der Bildschirm aus, solange sie offen war, ruft es
  /// [bildschirmAus] (für die App-Sperre, #746). Wirft [Kamerafehler].
  static Future<String?> nimmAuf({
    String? vorlage,
    required Map<String, String> texte,
    void Function()? bildschirmAus,
  }) async {
    if (!_telefon) return null;
    try {
      return aufnahme(
        await _kanal.invokeMethod<Object?>('aufnehmen', {
          'vorlage': ?vorlage,
          'texte': texte,
        }),
        bildschirmAus: bildschirmAus,
      );
    } on PlatformException catch (f) {
      debugPrint('Ritualkamera: $f');
      throw switch (f.code) {
        'keinZugriff' => Kamerafehler.keinZugriff,
        'keineKamera' => Kamerafehler.keineKamera,
        _ => Kamerafehler.anderer,
      };
    } on MissingPluginException {
      return null;
    } on FlutterError {
      return null;
    }
  }

  /// Die Antwort von `aufnehmen`: unter iOS der Pfad, unter Android eine
  /// Karte mit `pfad` und `bildschirmAus` (#746).
  @visibleForTesting
  static String? aufnahme(Object? antwort, {void Function()? bildschirmAus}) {
    if (antwort is Map) {
      if (antwort['bildschirmAus'] == true) bildschirmAus?.call();
      return antwort['pfad'] as String?;
    }
    return antwort as String?;
  }
}
