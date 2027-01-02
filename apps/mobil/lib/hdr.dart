// HDR-Fotos mit Gain Map im Betrachter (#669).
//
// Flutter malt in eine SDR-Fläche; heller als Weiss wird dort nichts. Auf
// einem HDR-Bildschirm legt der Betrachter deshalb eine native Ansicht
// (ios/Runner/HdrBild.swift) über das Foto, die das Original als
// EDR-Inhalt zeigt – solange es nicht vergrössert ist und keine
// Gesichtsrahmen darüber liegen. Der Schalter „HDR anzeigen“ gilt für
// dieses Gerät (Sitzung.hdrAnzeigen); Vorgabe an. Die Ansicht greift ohnehin
// nur auf einem HDR-Bildschirm und bei Fotos mit Gain Map.

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

abstract final class Hdr {
  static const _kanal = MethodChannel('de.dasevo.photovault/hdr');
  static const ansicht = 'de.dasevo.photovault/hdr-bild';

  /// Die native Ansicht gibt es nur am iPhone und iPad.
  static bool get moeglich =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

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
}

/// Das Foto unter [pfad] als EDR-Inhalt, eingepasst in die Fläche, über
/// dem Bild von Flutter. Nimmt keine Berührungen an: Wischen, Zoomen und
/// Halten gehen an das Bild darunter. Bis das Foto gerechnet ist, bleibt
/// die Ansicht durchsichtig.
class HdrBild extends StatelessWidget {
  const HdrBild({super.key, required this.pfad});

  final String pfad;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: UiKitView(
      viewType: Hdr.ansicht,
      creationParams: {'pfad': pfad},
      creationParamsCodec: const StandardMessageCodec(),
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
    ),
  );
}
