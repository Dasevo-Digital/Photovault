import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'library_location.dart';

/// „Nach dem Bewerten weiter“ in Sichtung und Fotokammer (#790): Ziffern
/// und X gehen dann auch ohne Umschalt gleich zum nächsten Foto.
///
/// Gemerkt wie die Pinnnadel der Seitenleiste als kleine Datei im
/// Datenordner der App – es gilt für diesen Rechner, nicht für die
/// Bibliothek, und braucht so keine Schemastufe. Was nicht zu lesen oder
/// zu schreiben ist, bleibt aus und wird nicht gemeldet.
abstract final class Sichtungsmerker {
  static const _datei = 'sichtung_weiter';

  /// Der Schalter; beide Ansichten hören darauf.
  static final weiter = ValueNotifier<bool>(false);

  static Future<void>? _geladen;

  /// Liest den gemerkten Stand einmal je Programmlauf.
  static Future<void> lade() => _geladen ??= () async {
    final f = await _ort();
    if (f == null) return;
    try {
      weiter.value = await f.exists() && (await f.readAsString()).trim() == '1';
    } catch (_) {}
  }();

  static Future<void> setze(bool an) async {
    weiter.value = an;
    final f = await _ort();
    if (f == null) return;
    try {
      await f.writeAsString(an ? '1' : '0', flush: true);
    } catch (_) {}
  }

  /// Unter `flutter test` nie der Datenordner der App – wie beim Verlauf
  /// von „Zuletzt“: Ein Test, der den Schalter umlegt, schriebe sonst
  /// dorthin.
  static Future<File?> _ort() async {
    if (Platform.environment['FLUTTER_TEST'] == 'true') return null;
    try {
      return File(p.join((await LibraryLocation.datenordner()).path, _datei));
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static void zuruecksetzenFuerTests() {
    _geladen = null;
    weiter.value = false;
  }
}
