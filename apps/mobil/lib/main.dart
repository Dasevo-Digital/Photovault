import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gelaende/texte.dart' show GelaendeTexte;
import 'package:zierbild/zierschrift.dart';
import 'package:kern/protokoll.dart';
import 'package:workmanager/workmanager.dart';

import 'app_sperre.dart';
import 'l10n/app_localizations.dart';
import 'seiten/anmelden.dart';
import 'seiten/start.dart';
import 'seiten/startfehler.dart';
import 'sicherung/hintergrund.dart';
import 'sitzung.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Ein Foto in Bildschirmgrösse belegt dekodiert rund 20 MB. Mit den üblichen
  // 100 MB verdrängten die Miniaturen des Rasters die vorgeladenen Nachbarn
  // im Betrachter (#331).
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 * 1024 * 1024;
  // Meldungen aus dem Kern über debugPrint, wie in der Desktop-App.
  protokollZiel = debugPrint;
  // Die Sicherung der Kamerarolle im Hintergrund (sicherung/hintergrund.dart).
  await Workmanager().initialize(sicherungImHintergrund);
  // Vor dem ersten Bild: Ist die App-Sperre an, zeigt die App nichts,
  // ehe Face ID oder der Gerätecode sie freigibt (#376).
  final sitzung = Sitzung()..appSperre = await AppSperre.lade();
  // Vor runApp, damit die Sperre vor dem Navigator gefragt wird (#385).
  WidgetsBinding.instance.addObserver(SperrZurueck(sitzung.appSperre!));
  WidgetsBinding.instance.addObserver(_Speicherdruck(sitzung));
  // Die Schriften des Lebensbaums stehen unter der SIL Open Font License.
  zierschriftenLizenzenAnmelden();
  runApp(PhotoVaultMobil(sitzung: sitzung));
  unawaited(sitzung.starte());
}

/// Gibt bei Speicherdruck frei, was sich neu laden lässt (#539).
class _Speicherdruck with WidgetsBindingObserver {
  _Speicherdruck(this.sitzung);

  final Sitzung sitzung;

  @override
  void didHaveMemoryPressure() => sitzung.gibSpeicherFrei();
}

/// Photo Vault auf dem Telefon (Issue #86, Stufe 3).
class PhotoVaultMobil extends StatelessWidget {
  const PhotoVaultMobil({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sitzung,
    builder: (context, _) => MaterialApp(
      title: 'Photo Vault',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF3B6EA8),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF3B6EA8),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      localizationsDelegates: const [
        SyncTexte.delegate,
        ...AppTexte.localizationsDelegates,
        GelaendeTexte.delegate,
      ],
      supportedLocales: AppTexte.supportedLocales,
      builder: (context, kind) => switch (sitzung.appSperre) {
        final sperre? => AppSperrschicht(sperre: sperre, child: kind!),
        null => kind!,
      },
      locale: switch (sitzung.sprache) {
        final s? => Locale(s),
        null => null,
      },
      home: switch (sitzung.zustand) {
        Sitzungszustand.laedt => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        Sitzungszustand.abgemeldet => Anmelden(sitzung: sitzung),
        Sitzungszustand.bereit => Start(sitzung: sitzung),
        Sitzungszustand.fehler => Startfehler(sitzung: sitzung),
      },
    ),
  );
}
