/// AirPlay im Betrachter (#542): Videos auf den Fernseher.
///
/// **Der Knopf ist der des Systems** (AVRoutePickerView, als eingebettete
/// Ansicht): Die Liste der Geräte, das Koppeln und die Anzeige, was gerade
/// verbunden ist, macht iOS selbst. Gespielt wird mit dem Videospieler, den
/// der Betrachter ohnehin benutzt (AVPlayer); sobald ein Apple TV gewählt
/// ist, gibt iOS ihm das Video.
///
/// **Nur, wenn es ein Ziel gibt.** Der Knopf steht erst da, wenn iOS mehr
/// als ein Ausgabeziel kennt (AVRouteDetector) – so hält es auch der
/// Spieler des Systems; das kann auch ein Kopfhörer sein. Gesucht wird nur,
/// solange ein Video offen ist.
///
/// **Kein Google Cast:** Das ginge am iPhone nur mit dem Cast-SDK von
/// Google – einer grossen fremden Bibliothek, die dazu die Suche im
/// lokalen Netz und eigene Einträge in der Info.plist bräuchte.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Die Verbindung zu ios/Runner/Fernseher.swift.
abstract final class Fernseher {
  static const kanal = MethodChannel('de.dasevo.photovault/fernseher');
  static const ansicht = 'de.dasevo.photovault/airplay-knopf';

  /// Ob iOS gerade ein Ziel kennt – nur, solange jemand [beobachte].
  static final ziele = ValueNotifier<bool>(false);

  static var _beobachter = 0;
  static var _eingerichtet = false;

  /// Je Knopf (Kennung der eingebetteten Ansicht), was vor dem Aufgehen
  /// seiner Liste geschehen soll.
  static final _beimWaehlen = <int, VoidCallback>{};

  /// AirPlay gibt es nur am iPhone und iPad.
  static bool get moeglich =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static void _richteEin() {
    if (_eingerichtet) return;
    _eingerichtet = true;
    kanal.setMethodCallHandler((aufruf) async {
      switch (aufruf.method) {
        case 'ziele':
          if (_beobachter > 0) ziele.value = aufruf.arguments == true;
        case 'waehlt':
          _beimWaehlen[aufruf.arguments]?.call();
      }
      return null;
    });
  }

  /// Beginnt zu beobachten, ob es ein Ziel gibt. Gezählt: Jeder Aufruf
  /// braucht sein [beende].
  static Future<void> beobachte() async {
    if (!moeglich) return;
    _richteEin();
    if (_beobachter++ > 0) return;
    try {
      final da = await kanal.invokeMethod<bool>('beobachten', true);
      if (_beobachter > 0) ziele.value = da ?? false;
    } on Object {
      ziele.value = false;
    }
  }

  static Future<void> beende() async {
    if (!moeglich || _beobachter == 0) return;
    if (--_beobachter > 0) return;
    ziele.value = false;
    try {
      await kanal.invokeMethod<void>('beobachten', false);
    } on Object {
      // Ohne Gegenstelle (ein Test, eine alte App) ist nichts zu beenden.
    }
  }

  /// Ob Bild und Ton gerade über AirPlay gehen.
  static Future<bool> verbunden() async {
    if (!moeglich) return false;
    try {
      return await kanal.invokeMethod<bool>('verbunden') ?? false;
    } on Object {
      return false;
    }
  }
}

/// Der AirPlay-Knopf – nur, wenn es ein Ziel gibt, sonst nichts.
///
/// [beimWaehlen] kommt, bevor die Liste der Geräte aufgeht: Dann kann der
/// Betrachter das Video auf eine Adresse wechseln, die das Apple TV ohne
/// das Token der App abholen kann.
class AirPlayKnopf extends StatefulWidget {
  const AirPlayKnopf({super.key, this.beimWaehlen, this.groesse = 44});

  final VoidCallback? beimWaehlen;
  final double groesse;

  @override
  State<AirPlayKnopf> createState() => _AirPlayKnopfState();
}

class _AirPlayKnopfState extends State<AirPlayKnopf> {
  int? _kennung;

  @override
  void initState() {
    super.initState();
    unawaited(Fernseher.beobachte());
  }

  @override
  void dispose() {
    if (_kennung case final k?) Fernseher._beimWaehlen.remove(k);
    unawaited(Fernseher.beende());
    super.dispose();
  }

  void _erstellt(int kennung) {
    _kennung = kennung;
    Fernseher._beimWaehlen[kennung] = () => widget.beimWaehlen?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!Fernseher.moeglich) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: Fernseher.ziele,
      builder: (_, da, _) => da
          ? SizedBox.square(
              dimension: widget.groesse,
              child: UiKitView(
                viewType: Fernseher.ansicht,
                onPlatformViewCreated: _erstellt,
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
