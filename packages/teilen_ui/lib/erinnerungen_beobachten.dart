import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/neuester_stand.dart';

/// Auch ein von einem anderen Gerät übernommener Ausschluss verwirft die
/// bereits geladene Auswahl. Beim Schließen endet der Datenbankhorcher.
///
/// **Gedrosselt wie Entdecken** (#679, siehe [neuesterStand]): Die erste
/// Änderung nach dem Öffnen lädt sofort – ein ausgeschlossener Mensch
/// verschwindet ohne Verzug –, danach höchstens ein Laden je
/// [erinnerungsFenster], mit dem Stand von dann. Vorher lud die Seite bei
/// jeder Meldung neu, während eines Imports oder einer Gesichtsanalyse
/// also alle 400 ms, und ein Laden konnte das nächste überholen.
mixin ErinnerungenBeobachten<T extends StatefulWidget> on State<T> {
  AppDatabase get erinnerungsDb;

  /// Lädt die Seite neu. Die Zukunft endet mit dem Laden: Erst danach
  /// darf das nächste beginnen.
  Future<void> erinnerungenNeuLaden();

  /// Wie lange nach einem Laden weitere Änderungen gesammelt werden.
  Duration get erinnerungsFenster => const Duration(seconds: 5);

  late final StreamSubscription<void> _horcher;

  @override
  void initState() {
    super.initState();
    _horcher =
        neuesterStand<void>(
          // Die erste Meldung kommt beim Abonnieren; geladen hat die Seite
          // da schon selbst.
          aenderungen: erinnerungsDb.erinnerungsAenderungen().skip(1),
          laden: (_) async {
            if (mounted) await erinnerungenNeuLaden();
          },
          fenster: erinnerungsFenster,
        ).listen(
          (_) {},
          // Einen Fehler zeigt die Seite selbst, an ihrer Zukunft.
          onError: (Object _) {},
        );
  }

  @override
  void dispose() {
    unawaited(_horcher.cancel());
    super.dispose();
  }
}
