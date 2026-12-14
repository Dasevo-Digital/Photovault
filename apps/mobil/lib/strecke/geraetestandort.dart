import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'streckenaufzeichnung.dart';

/// Die Standorte des Geräts – auch, wenn die App im Hintergrund ist.
///
/// iOS: Erlaubnis „beim Verwenden“ genügt. Wer die Aufzeichnung in der
/// App startet und das Handy wegsteckt, behält sie dank des
/// Hintergrundmodus `location`; oben zeigt das System dabei den blauen
/// Hinweis. Eine Erlaubnis „immer“ fragt die App nicht an.
///
/// Android: ein Vordergrunddienst mit Mitteilung, sonst endet die
/// Ortung, sobald der Bildschirm aus ist.
class Geraetestandort implements Standortquelle {
  const Geraetestandort({
    required this.mitteilungTitel,
    required this.mitteilungText,
  });

  /// Die Mitteilung, die Android während der Aufzeichnung zeigt.
  final String mitteilungTitel;
  final String mitteilungText;

  @override
  Future<Standorterlaubnis> erlaube() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return Standorterlaubnis.dienstAus;
    }
    var e = await Geolocator.checkPermission();
    if (e == LocationPermission.denied) {
      e = await Geolocator.requestPermission();
    }
    return switch (e) {
      LocationPermission.always ||
      LocationPermission.whileInUse => Standorterlaubnis.ja,
      LocationPermission.deniedForever => Standorterlaubnis.nieMehr,
      _ => Standorterlaubnis.nein,
    };
  }

  @override
  Stream<Standort> folge() {
    // Alle zehn Meter ein Punkt: genug für ein Foto, das am Wegrand
    // entstand, und wenig genug für einen Akku, der den Tag halten soll.
    // Wer steht, bekommt so gar keinen Punkt; bei einer Rast wiederholt
    // die Aufzeichnung den letzten selbst (`streckeStillstand`, #619).
    const abstand = 10;
    final einstellungen = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: abstand,
        activityType: ActivityType.fitness,
        // Sonst hält iOS bei einer Rast die Ortung an – und nimmt sie
        // nicht von selbst wieder auf.
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      ),
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: abstand,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: mitteilungTitel,
          notificationText: mitteilungText,
          enableWakeLock: true,
        ),
      ),
      _ => const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: abstand,
      ),
    };
    return Geolocator.getPositionStream(locationSettings: einstellungen).map(
      (p) => (
        zeit: p.timestamp.toUtc(),
        breite: p.latitude,
        laenge: p.longitude,
        // Null Meter mit Genauigkeit null heisst: keine Höhe gemessen.
        hoehe: p.altitudeAccuracy > 0 ? p.altitude : null,
        genauigkeit: p.accuracy,
      ),
    );
  }
}
