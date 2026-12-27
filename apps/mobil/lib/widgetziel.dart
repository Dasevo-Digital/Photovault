import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:teilen_ui/geteilte_alben.dart';

import 'seiten/betrachter.dart';
import 'seiten/geteilt_handy.dart';
import 'sitzung.dart';

/// Das Foto, auf das jemand im Widget „Fotos aus …“ getippt hat (#701).
///
/// Das Widget öffnet die App – unter iOS mit einer Adresse, die die Szene
/// abfängt (ios/Runner/Widgetziel.swift), unter Android über eine kurze
/// Zwischen-Activity (FotowidgetOeffner). Beide merken sich das Foto; die
/// App holt es hier ab, sobald sie steht und wenn sie zurückkommt.
@immutable
class Widgetziel {
  const Widgetziel({required this.aufnahme, this.geteilt});

  /// Die Kennung der Aufnahme.
  final String aufnahme;

  /// Die Kennung der Teilung, wenn das Foto aus einem geteilten Album kam –
  /// dann liegt es nicht in der eigenen Bibliothek.
  final String? geteilt;

  static Widgetziel? aus(Map<Object?, Object?>? m) {
    final a = m?['id'];
    if (a is! String || a.isEmpty) return null;
    final g = m?['geteilt'];
    return Widgetziel(
      aufnahme: a,
      geteilt: g is String && g.isNotEmpty ? g : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Widgetziel &&
      other.aufnahme == aufnahme &&
      other.geteilt == geteilt;

  @override
  int get hashCode => Object.hash(aufnahme, geteilt);
}

abstract final class Widgetkanal {
  static const _kanal = MethodChannel('de.dasevo.photovault/widgetziel');

  /// Das gemerkte Foto, und es ist danach vergessen – oder `null`.
  static Future<Widgetziel?> offenes() async {
    if (defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      return Widgetziel.aus(
        await _kanal.invokeMethod<Map<Object?, Object?>>('offen'),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      // In Tests und in der Hintergrund-Engine der Sicherung.
      return null;
    }
  }

  /// [neu] läuft, wenn ein Tipp kommt, während die App schon läuft.
  static void beiNeuem(VoidCallback? neu) => _kanal.setMethodCallHandler(
    neu == null
        ? null
        : (aufruf) async {
            if (aufruf.method == 'neu') neu();
          },
  );
}

/// Öffnet [ziel] im Betrachter: ein eigenes Foto aus der Kopie, eines aus
/// einem geteilten Album vom Server. Was nicht (mehr) zu sehen ist –
/// gesperrt, im Papierkorb, noch nicht abgeglichen –, öffnet nichts; die
/// App steht dann einfach offen. Ebenso, wenn inzwischen die Gastansicht
/// begonnen hat (#696).
Future<void> oeffneWidgetziel(
  BuildContext context,
  Sitzung sitzung,
  Widgetziel ziel,
) async {
  final navigator = Navigator.of(context);
  final geteilt = ziel.geteilt;
  if (geteilt == null) {
    final a = await sitzung.db.assetById(ziel.aufnahme);
    if (a == null || a.isLocked || a.isTrashed || sitzung.inGastansicht) {
      return;
    }
    await navigator.push(
      betrachterWeg(
        Betrachter(sitzung: sitzung, zeilen: [Rasterzeile.aus(a)], start: 0),
      ),
    );
    return;
  }
  final zugang = teilungszugang(sitzung);
  if (zugang == null) return;
  final Map<String, Object?> d;
  try {
    d = await zugang.verbindung.hole(
      'api/v1/geteilt/${Uri.encodeComponent(geteilt)}',
    );
  } on Exception {
    return;
  }
  final kopf = d['album'];
  if (kopf is! Map) return;
  final aufnahmen = [
    for (final x in (d['aufnahmen'] as List? ?? const []))
      if (x is Map) GeteilteAufnahme.aus(x.cast<String, Object?>()),
  ];
  final start = aufnahmen.indexWhere((x) => x.id == ziel.aufnahme);
  if (start < 0 || sitzung.inGastansicht) return;
  final album = GeteiltesAlbum.aus({
    ...kopf.cast<String, Object?>(),
    'anzahl': aufnahmen.length,
  });
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => GeteilterBetrachter(
        zugang: zugang,
        album: album,
        aufnahmen: aufnahmen,
        start: start,
      ),
    ),
  );
}
