import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

import '../services/hdr_anzeige.dart';

/// Das Foto unter [pfad] als EDR-Inhalt einer nativen Ansicht (#669),
/// über das Bild von Flutter gelegt und so gross wie es (eingepasst).
///
/// Nimmt keine Eingaben an: Klicks, Ziehen, Rad und Zoomgesten gehen an
/// das Bild darunter – hier über [IgnorePointer], auf der nativen Seite
/// über `hitTest`, das nichts trifft. Bis das Foto gerechnet ist, bleibt
/// die Ansicht durchsichtig.
class HdrBild extends StatelessWidget {
  const HdrBild({super.key, required this.pfad});

  final String pfad;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AppKitView(
      viewType: HdrAnzeige.ansicht,
      creationParams: {'pfad': pfad},
      creationParamsCodec: const StandardMessageCodec(),
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
    ),
  );
}
