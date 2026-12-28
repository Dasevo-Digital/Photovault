import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Das Recht, Benachrichtigungen zu zeigen (#731) – für alles, was die App
/// ausserhalb ihrer Oberfläche meldet: den Stand der Sicherung im
/// Hintergrund, die Streckenaufzeichnung, Erinnerungen.
///
/// **Warum.** Ab Android 13 braucht jede Benachrichtigung das Laufzeitrecht
/// `POST_NOTIFICATIONS`. Es kam nur über das Manifest von workmanager in
/// die App, gefragt hat niemand: Bei einer neu installierten App waren
/// Benachrichtigungen damit aus, und Sicherung und Aufzeichnung liefen
/// unsichtbar.
///
/// Die native Seite: `MainActivity.kt` (Android) und `AppDelegate.swift`
/// (iOS, Kanal `Benachrichtigungskanal`).
const _kanal = MethodChannel('de.dasevo.photovault/benachrichtigungen');

/// Fragt, wenn nötig, nach dem Recht für Benachrichtigungen und sagt, ob
/// die App danach welche zeigen darf.
///
/// - **Android 13 und neuer:** das Laufzeitrecht `POST_NOTIFICATIONS`. Hat
///   der Nutzer es zweimal abgelehnt, zeigt das System keinen Dialog mehr;
///   dann kommt ohne Rückfrage `false`, und nur die Einstellungen des
///   Systems helfen weiter ([oeffneBenachrichtigungseinstellungen]).
/// - **Android bis 12:** Das Recht gilt mit der Installation; `false` nur,
///   wenn der Nutzer Benachrichtigungen in den Einstellungen abgeschaltet
///   hat.
/// - **iOS:** nur mit [auchIos] die Erlaubnis für Mitteilungen (Hinweis,
///   Ton, Kennzeichen); sonst `true` ohne Frage – die Sicherung und die
///   Aufzeichnung brauchen unter iOS keine.
/// - Ohne native Seite (Tests, Hintergrund-Engine, Rechner): `true`.
Future<bool> frageNachBenachrichtigungen({bool auchIos = false}) =>
    _rufe('frage', auchIos: auchIos);

/// Ob die App gerade Benachrichtigungen zeigen darf – ohne zu fragen.
/// Sonst wie [frageNachBenachrichtigungen].
Future<bool> benachrichtigungenErlaubt({bool auchIos = false}) =>
    _rufe('erlaubt', auchIos: auchIos);

/// Öffnet die Einstellungen des Systems für die Benachrichtigungen dieser
/// App – nach einer Ablehnung der einzige Weg zurück.
Future<void> oeffneBenachrichtigungseinstellungen() async {
  try {
    await _kanal.invokeMethod<void>('einstellungen');
  } on PlatformException {
    // Kein Ziel für die Einstellungen – dann eben nicht.
  } on MissingPluginException {
    // In Tests und ohne native Seite.
  }
}

Future<bool> _rufe(String methode, {required bool auchIos}) async {
  // defaultTargetPlatform statt Platform: Es ist dasselbe, lässt sich in
  // Tests aber umstellen.
  final p = defaultTargetPlatform;
  if (p != TargetPlatform.android && !(p == TargetPlatform.iOS && auchIos)) {
    return true;
  }
  try {
    return await _kanal.invokeMethod<bool>(methode) ?? true;
  } on PlatformException {
    return true;
  } on MissingPluginException {
    return true; // in Tests und in der Hintergrund-Engine
  } on FlutterError {
    return true; // ohne Binding: Tests ohne Oberfläche
  }
}
