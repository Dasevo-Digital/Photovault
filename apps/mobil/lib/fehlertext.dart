import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/verbindung.dart';

import 'l10n/app_localizations.dart';

/// Was die Oberfläche zu einem Fehler sagt – nie die rohe Ausnahme wie
/// „KeineVerbindung(ClientException with SocketException …)“ oder
/// „Serverfehler(400): {"fehler": …}“. Nennt der Server einen Grund, steht
/// der da.
String fehlertext(AppTexte t, Object fehler) => switch (fehler) {
  KeineVerbindung() => t.fehlerOhneServer,
  AbzugOhnePlatz() => t.fehlerServerOhnePlatz,
  Serverfehler() => grundAus(fehler) ?? t.fehlerAllgemein,
  _ => t.fehlerAllgemein,
};

/// Der technische Grund eines Verbindungs- oder Serverfehlers in einer
/// Zeile – klein unter der verständlichen Meldung, für die Fehlersuche:
/// etwa „TimeoutException after 0:01:00.000000: Download stockt“ oder
/// „HTTP 503 {"fehler":"pv_abzug_belegt"}“. `null` für alles andere.
String? technischerGrund(Object fehler) {
  final roh = switch (fehler) {
    KeineVerbindung(:final grund) => '$grund',
    Serverfehler(:final status, :final text) =>
      text.trim().isEmpty ? 'HTTP $status' : 'HTTP $status $text',
    _ => null,
  };
  if (roh == null) return null;
  final zeile = roh.replaceAll(RegExp(r'\s+'), ' ').trim();
  return zeile.length > 300 ? '${zeile.substring(0, 299)}…' : zeile;
}
