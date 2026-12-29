import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kern/abgleich/heimnetz.dart' show Heimadresse;

/// Teilt die Verbindung zum Server mit den Erweiterungen der App auf dem
/// iPhone – dem Widget „Fotos aus …“ und „An Photo Vault“ im
/// Teilen-Menü. Sie liegt dort im gemeinsamen Schlüsselbund
/// (ios/Gemeinsam/GemeinsameVerbindung.swift).
///
/// Unter Android braucht nur das Widget (#701) Verbindung und App-Sperre
/// (Fotowidget.kt); es liest sie aus dem Speicher der App, der nicht ins
/// Backup geht.
abstract final class Gemeinsam {
  static const _kanal = MethodChannel('de.dasevo.photovault/gemeinsam');

  /// Mit [heim] auch die Heimadresse samt Fingerabdruck (#699): Widget und
  /// Teilen sprechen dann im Heimnetz direkt mit dem Server.
  static Future<void> setze(Uri server, String token, {Heimadresse? heim}) =>
      _rufe('setze', {
        'server': server.toString(),
        'token': token,
        if (heim != null) ...{
          'heim': heim.adresse.toString(),
          'fingerabdruck': heim.fingerabdruck,
        },
      });

  static Future<void> loesche() => _rufe('loesche');

  /// Ob die App-Sperre an ist (#467). Dann zeigt das Widget „Vor x Jahren“
  /// nur ein Schloss, kein Foto und kein Datum – sonst stünden die Fotos
  /// auf dem Home-Bildschirm, in der Heute-Ansicht und in StandBy, auch auf
  /// dem gesperrten iPhone. Ändert sich der Zustand, zeichnet iOS das
  /// Widget neu.
  static Future<void> setzeAppSperre(bool an) => _rufe('appSperre', an);

  /// Nimmt [ordner] samt Inhalt aus den Backups des iPhones (#595): aus
  /// iCloud und aus Backups am Rechner. Darin liegen die Kopie der
  /// Bibliothek, das Token der Verbindung und die Schlüssel des Geräts –
  /// das Token im Klartext. Ein unverschlüsseltes Backup am Rechner ist
  /// lesbar, und ein daraus wiederhergestelltes Telefon spräche mit
  /// derselben Gerätekennung wie das alte. Die Kopie lässt sich jederzeit
  /// neu vom Server holen. Unter Android regeln das die Backup-Regeln im
  /// Manifest.
  ///
  /// Scheitert es, sagt das der Rückgabewert, und das Protokoll nennt den
  /// Grund (#753): Vorher verschwand der Fehler mit denen von Widget und
  /// Teilen, und Kopie und Token gingen unbemerkt mit ins Backup. Ein
  /// zweiter Versuch folgt sofort; jeder Start der App setzt es neu.
  static Future<bool> ohneBackup(String ordner) async {
    for (var versuch = 1; ; versuch++) {
      try {
        await _rufe('ohneBackup', ordner, true);
        return true;
      } on PlatformException catch (e) {
        if (versuch >= 2) {
          debugPrint(
            'Kopie nicht aus den Gerätesicherungen genommen: '
            '${e.code} ${e.message ?? ''}',
          );
          return false;
        }
      }
    }
  }

  /// Die Sprache aus den Einstellungen der App (#733), `null` für
  /// automatisch: Widget, Teilen und unter iOS auch die Anzeigen der
  /// Erweiterungen folgen ihr (lib/sprache.dart).
  static Future<void> setzeSprache(String? sprache) =>
      _rufe('sprache', sprache);

  /// Was das Widget unter Android braucht.
  static const _auchAndroid = {'setze', 'loesche', 'appSperre', 'sprache'};

  /// Mit [kritisch] kommt eine [PlatformException] beim Aufrufer an; sonst
  /// gehen ohne gemeinsamen Schlüsselbund nur Widget und Teilen nicht.
  static Future<void> _rufe(
    String methode, [
    Object? werte,
    bool kritisch = false,
  ]) async {
    // defaultTargetPlatform statt Platform.isIOS: Es ist dasselbe, lässt
    // sich in Tests aber umstellen.
    final p = defaultTargetPlatform;
    if (p != TargetPlatform.iOS &&
        !(p == TargetPlatform.android && _auchAndroid.contains(methode))) {
      return;
    }
    try {
      await _kanal.invokeMethod<void>(methode, werte);
    } on PlatformException {
      // Ohne gemeinsamen Schlüsselbund gehen nur Widget und Teilen nicht.
      if (kritisch) rethrow;
    } on MissingPluginException {
      // In Tests und in der Hintergrund-Engine der Sicherung.
    } on FlutterError {
      // Ohne Binding: Tests der Sitzung ohne Oberfläche, die unter dem
      // vorgegebenen Android laufen.
    }
  }
}
