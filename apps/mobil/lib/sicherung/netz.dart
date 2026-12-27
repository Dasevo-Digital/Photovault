import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Wie das Telefon gerade im Netz hängt – so, wie „Nur im WLAN“ es braucht
/// (#705).
enum Netzlage {
  /// Kein Netz.
  keins,

  /// Mobilfunk, ein persönlicher Hotspot eines anderen Telefons oder ein
  /// WLAN im Datensparmodus: Hier kostet jedes Byte womöglich Geld.
  teuer,

  /// WLAN oder Ethernet ohne Kosten.
  frei,
}

const _kanal = MethodChannel('de.dasevo.photovault/netz');

/// Ob das System das Netz als teuer kennzeichnet: unter iOS
/// `NWPath.isExpensive` oder `isConstrained`, unter Android ein Netz ohne
/// `NET_CAPABILITY_NOT_METERED`. `null`, wenn die native Seite fehlt (in
/// Tests, in der Hintergrund-Engine unter Android – dort hält WorkManager
/// mit der Bedingung `unmetered` an) oder keine Antwort gibt.
Future<bool?> netzTeuer() async {
  try {
    return await _kanal.invokeMethod<bool>('teuer');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// Fragt das Telefon nach seiner [Netzlage]. connectivity_plus meldet nur
/// die Art der Schnittstelle: Ein Hotspot eines anderen Telefons hängt per
/// WLAN an und hiess darum bisher „WLAN“, obwohl er über dessen Mobilfunk
/// geht. Darum zusätzlich [teuer].
Future<Netzlage> netzlageDesTelefons({
  Future<List<ConnectivityResult>> Function()? arten,
  Future<bool?> Function() teuer = netzTeuer,
}) async {
  final a = await (arten ?? Connectivity().checkConnectivity)();
  if (_ohneNetz(a)) return Netzlage.keins;
  return bewerteNetz(a, teuer: _imWlan(a) ? await teuer() : true);
}

/// Die [Netzlage] aus den Schnittstellen [arten] und der Angabe des
/// Systems [teuer] (`null`: unbekannt, dann zählt nur die Schnittstelle).
Netzlage bewerteNetz(List<ConnectivityResult> arten, {bool? teuer}) {
  if (_ohneNetz(arten)) return Netzlage.keins;
  if (!_imWlan(arten) || teuer == true) return Netzlage.teuer;
  return Netzlage.frei;
}

bool _ohneNetz(List<ConnectivityResult> a) =>
    a.isEmpty || a.contains(ConnectivityResult.none);

bool _imWlan(List<ConnectivityResult> a) =>
    a.contains(ConnectivityResult.wifi) ||
    a.contains(ConnectivityResult.ethernet);
