import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/sicherung/dienst.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Für alle Tests der Handy-App: Ein Tipp, der nicht dort ankommt, wo der
/// Sucher hinzeigt, ist ein Fehler und keine Warnung im Protokoll (#238).
/// Zwei solche Tipps liefen hier monatelang mit, weil der Eintrag
/// zufällig unter dem Text lag.
///
/// Netzwechsel kommen in Tests nie vom Telefon: Ein Lauf oder eine Sitzung
/// abonnierte sonst den Ereigniskanal von connectivity_plus, den es im Test
/// nicht gibt. Die MissingPluginException kam erst nach dem Abonnieren an
/// und liess je nach Zeitpunkt einen beliebigen Test scheitern, zuletzt
/// „Server voll“ in sicherung_servergrenzen_test. Wer Wechsel prüfen will,
/// setzt die Haken selbst.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  Sicherungsdienst.netzwechsel = () => const Stream<Object?>.empty();
  Sitzung.netzwechsel = () => const Stream<Object?>.empty();
  await testMain();
}
