import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/material.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/protokoll.dart';

import '../app_sperre.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import '../sprache.dart';
import 'anfrage.dart';
import 'archiv.dart';
import 'holen.dart';
import 'seite.dart';

/// Fotos aus dem Archiv für andere Apps (#761) – der Einstieg der Activity
/// `Abgabe.kt` (`abgabe` in main.dart), eine eigene Engine neben der App.
///
/// **Warum.** Nach „Speicher freigeben“ liegen ältere Fotos nur noch in
/// Photo Vault. Fragte ein Messenger, eine Mail-App oder ein Formular nach
/// einem Foto, bot das System nur die Kamerarolle an; es blieb „Aufs
/// Gerät“, das Dubletten in die Rolle legte.
///
/// **Was sie braucht.** Die Verbindungsdatei der Kopie (Server und Token,
/// wie die Sicherung im Hintergrund), die Einstellung der App-Sperre –
/// sie gilt auch hier – und von der Kopie nur die Privatzonen
/// ([privatzonenAusKopie]). Alles andere fragt sie den Server ([Archiv]).
Future<void> starteAbgabe({
  required ThemeData hell,
  required ThemeData dunkel,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  protokollZiel = debugPrint;
  const kanal = Systemabgabe();
  Abgabeanfrage anfrage;
  try {
    anfrage = await kanal.anfrage();
  } on Object catch (f) {
    debugPrint('Auswahl: Anfrage nicht gelesen: $f');
    anfrage = const Abgabeanfrage();
  }
  final sperre = await AppSperre.lade();
  final ordner = await Sitzung.vorgabeOrdner();
  Verbindungsdatei? v;
  try {
    v = await Verbindungsdatei.lies(ordner);
  } on Object catch (f) {
    debugPrint('Auswahl: keine Verbindung gelesen: $f');
  }
  Sprachregel.gewaehlt = v?.sprache;
  unawaited(raeumeAbgabenAuf(aelterAls: const Duration(days: 1)));
  Abgabezustand? zustand;
  if (v case final v?) {
    final heim = Heimnetz(v.heimadresse);
    Serververbindung neu() =>
        Serververbindung(v.server, v.token, heimnetz: heim);
    zustand = Abgabezustand(
      archiv: Archiv(
        neu(),
        anfrage,
        // Höchstens kurz: Die Prüfung hat eigene Fristen, und ohne
        // Heimnetz geht es über die Adresse von aussen.
        bereit: heim
            .pruefe()
            .timeout(const Duration(seconds: 5), onTimeout: () => false)
            .then((_) {}),
      ),
      kanal: kanal,
      ladeverbindung: neu,
      zonen: () => privatzonenAusKopie(ordner),
      neuerOrdner: neuerAbgabeordner,
    );
  }
  WidgetsBinding.instance.addObserver(
    AbgabeZurueck(kanal: kanal, sperre: sperre, zustand: zustand),
  );
  runApp(
    AbgabeApp(
      kanal: kanal,
      anfrage: anfrage,
      zustand: zustand,
      sperre: sperre,
      sprache: v?.sprache,
      hell: hell,
      dunkel: dunkel,
    ),
  );
}

/// Zurück unter Android: Steht die App-Sperre vorne, geht es zurück zur
/// App, die gefragt hat – in der App selbst schluckt [SperrZurueck] es,
/// hier stünde man sonst vor einem Schloss ohne Ausweg. Läuft das Holen,
/// bricht es ab.
class AbgabeZurueck with WidgetsBindingObserver {
  AbgabeZurueck({required this.kanal, this.sperre, this.zustand});

  final Abgabekanal kanal;
  final AppSperre? sperre;
  final Abgabezustand? zustand;

  @override
  Future<bool> didPopRoute() async {
    final s = sperre;
    if (s != null && s.an && (s.gesperrt || s.verdeckt)) {
      unawaited(kanal.abbrechen().catchError((Object _) {}));
      return true;
    }
    return zustand?.brichLadenAb() ?? false;
  }
}

/// Die Oberfläche der Auswahl: dieselben Farben und Sprachen wie die App,
/// die App-Sperre darüber.
class AbgabeApp extends StatelessWidget {
  const AbgabeApp({
    super.key,
    required this.kanal,
    required this.anfrage,
    required this.zustand,
    this.sperre,
    this.sprache,
    this.hell,
    this.dunkel,
  });

  final Abgabekanal kanal;
  final Abgabeanfrage anfrage;

  /// `null`, wenn das Telefon mit keinem Server verbunden ist.
  final Abgabezustand? zustand;
  final AppSperre? sperre;
  final String? sprache;
  final ThemeData? hell;
  final ThemeData? dunkel;

  @override
  Widget build(BuildContext context) {
    final z = zustand;
    return MaterialApp(
      title: 'Photo Vault',
      debugShowCheckedModeBanner: false,
      theme: hell,
      darkTheme: dunkel,
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      locale: switch (sprache) {
        final s? => Locale(s),
        null => null,
      },
      localeListResolutionCallback: Sprachregel.aufloesen,
      builder: (context, kind) {
        final innen = z == null
            ? kind!
            : Stack(
                children: [
                  kind!,
                  Ladeschicht(zustand: z),
                ],
              );
        return switch (sperre) {
          final s? => AppSperrschicht(sperre: s, child: innen),
          null => innen,
        };
      },
      home: switch (z) {
        null => _Hinweis(kanal: kanal, text: (t) => t.abgabeNichtAngemeldet),
        _ when anfrage.nichtsPassendes => _Hinweis(
          kanal: kanal,
          text: (t) => t.abgabeNichtsPassend,
        ),
        final z => Abgabeseite(zustand: z),
      },
    );
  }
}

/// Statt der Auswahl ein Satz, warum es keine gibt.
class _Hinweis extends StatelessWidget {
  const _Hinweis({required this.kanal, required this.text});

  final Abgabekanal kanal;
  final String Function(AppTexte t) text;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => unawaited(kanal.abbrechen())),
        title: Text(t.abgabeTitel),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text(t), textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
