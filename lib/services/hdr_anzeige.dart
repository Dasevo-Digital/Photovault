import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'library_location.dart';

/// HDR-Fotos mit Gain Map im Vollbild am Mac (#669).
///
/// Flutter malt in eine SDR-Fläche; heller als Weiss wird dort nichts.
/// Auf einem HDR-Bildschirm legt das Vollbild deshalb eine native Ansicht
/// über das Foto (`macos/Runner/HdrBild.swift`, `widgets/hdr_bild.dart`),
/// die es als EDR-Inhalt zeigt – solange es nicht vergrössert ist.
///
/// Der Schalter „HDR anzeigen“ gilt für diesen Rechner und steht in einer
/// eigenen Datei im Datenordner, wie die fixierte Seitenleiste: Ob ein
/// Bildschirm HDR kann, ist eine Sache des Geräts, nicht der Bibliothek.
/// **Vorgabe an**: Nur eine Datei mit `0` schaltet es aus. Die Ansicht
/// greift ohnehin nur auf einem HDR-Bildschirm und bei Fotos mit Gain Map.
abstract final class HdrAnzeige {
  static const _kanal = MethodChannel('photo_vault/hdr');

  /// Der Name der nativen Ansicht (siehe `HdrBildKanal`).
  static const ansicht = 'photo_vault/hdr_bild';
  static const _datei = 'hdr_anzeigen';

  /// Der Schalter; gelesen mit [lies].
  static final an = ValueNotifier<bool>(true);
  static Future<void>? _gelesen;

  /// Nur macOS hat die native Ansicht.
  static bool get moeglich => moeglichFuerTests ?? Platform.isMacOS;

  /// Nur für Tests: gibt es die native Ansicht auf diesem System?
  @visibleForTesting
  static bool? moeglichFuerTests;

  /// Liest den Schalter einmal je Programmlauf.
  static Future<void> lies() => _gelesen ??= () async {
    try {
      final f = File(
        p.join((await LibraryLocation.datenordner()).path, _datei),
      );
      an.value = !await f.exists() || (await f.readAsString()).trim() != '0';
    } catch (_) {
      // Unlesbar: bleibt bei der Vorgabe.
    }
  }();

  static Future<void> setze(bool wert) async {
    an.value = wert;
    try {
      await File(
        p.join((await LibraryLocation.datenordner()).path, _datei),
      ).writeAsString(wert ? '1' : '0', flush: true);
    } catch (_) {
      // Gilt dann bis zum Neustart.
    }
  }

  /// Ob der Bildschirm mehr als SDR zeigen kann.
  static Future<bool> bildschirmKann() async {
    if (!moeglich) return false;
    try {
      return await _kanal.invokeMethod<bool>('kannHdr') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Nur für Tests: vergisst, was [lies] gelesen hat.
  @visibleForTesting
  static void zuruecksetzen() {
    _gelesen = null;
    an.value = true;
  }
}
