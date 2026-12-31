import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gelaende/texte.dart' show GelaendeTexte;
import 'package:zierbild/zierschrift.dart';
import 'package:kern/protokoll.dart';
import 'package:workmanager/workmanager.dart';

import 'abgabe/abgabe.dart';
import 'app_sperre.dart';
import 'l10n/app_localizations.dart';
import 'seiten/anmelden.dart';
import 'seiten/start.dart';
import 'seiten/startfehler.dart';
import 'sicherung/hintergrund.dart';
import 'sitzung.dart';
import 'sprache.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Ein Foto in Bildschirmgrösse belegt dekodiert rund 20 MB. Mit den üblichen
  // 100 MB verdrängten die Miniaturen des Rasters die vorgeladenen Nachbarn
  // im Betrachter (#331).
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 256 * 1024 * 1024
    // Die Zahl begrenzt sonst früher als die Bytes (#595): 1000 Bilder sind
    // bei Miniaturen zu je rund 0,6 MB nur ein gutes Drittel davon, und
    // beim Zurückblättern lud das Raster seine Kacheln neu.
    ..maximumSize = 3000;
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

/// Der Einstieg der Auswahl für andere Apps unter Android (#761,
/// `Abgabe.kt`): eine eigene Engine ohne Sitzung, siehe [starteAbgabe].
@pragma('vm:entry-point')
Future<void> abgabe() => starteAbgabe(hell: _hell, dunkel: _dunkel);

/// Gibt bei Speicherdruck frei, was sich neu laden lässt (#539).
class _Speicherdruck with WidgetsBindingObserver {
  _Speicherdruck(this.sitzung);

  final Sitzung sitzung;

  @override
  void didHaveMemoryPressure() => sitzung.gibSpeicherFrei();
}

/// Photo Vault auf dem Telefon (Issue #86, Stufe 3).
///
/// **Nur Zustand und Sprache bauen die App neu (#595).** Bis 3.84 baute
/// jede Meldung der [Sitzung] das ganze `MaterialApp` neu – ein Favorit,
/// der Stand der Sicherung, nachgeladene Miniaturen, der Serverspeicher.
/// Ein neuer Navigator baut dabei jede offene Seite neu, die Zeitleiste
/// samt Liste aller Kennungen und den Betrachter. Was eine Seite von der
/// Sitzung zeigt, hört sie selbst ab (`ListenableBuilder`).
class PhotoVaultMobil extends StatefulWidget {
  const PhotoVaultMobil({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<PhotoVaultMobil> createState() => _PhotoVaultMobilState();
}

/// Einmal angelegt statt bei jedem Neubau: `colorSchemeSeed` rechnet das
/// ganze Farbschema aus.
final _hell = ThemeData(
  colorSchemeSeed: const Color(0xFF3B6EA8),
  useMaterial3: true,
);
final _dunkel = ThemeData(
  colorSchemeSeed: const Color(0xFF3B6EA8),
  brightness: Brightness.dark,
  useMaterial3: true,
);

class _PhotoVaultMobilState extends State<PhotoVaultMobil> {
  late Sitzungszustand _zustand;
  String? _sprache;

  Sitzung get sitzung => widget.sitzung;

  @override
  void initState() {
    super.initState();
    _zustand = sitzung.zustand;
    _sprache = sitzung.sprache;
    sitzung.addListener(_gemeldet);
  }

  @override
  void dispose() {
    sitzung.removeListener(_gemeldet);
    super.dispose();
  }

  void _gemeldet() {
    if (sitzung.zustand == _zustand && sitzung.sprache == _sprache) return;
    setState(() {
      _zustand = sitzung.zustand;
      _sprache = sitzung.sprache;
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Photo Vault',
    debugShowCheckedModeBanner: false,
    theme: _hell,
    darkTheme: _dunkel,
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
    locale: switch (_sprache) {
      final s? => Locale(s),
      null => null,
    },
    // Ohne Wahl dieselbe Regel wie ausserhalb der App (#733): Sprachen
    // ausser Deutsch und Englisch auf Englisch.
    localeListResolutionCallback: Sprachregel.aufloesen,
    home: switch (_zustand) {
      Sitzungszustand.laedt => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      Sitzungszustand.abgemeldet => Anmelden(sitzung: sitzung),
      Sitzungszustand.bereit => Start(sitzung: sitzung),
      Sitzungszustand.fehler => Startfehler(sitzung: sitzung),
    },
  );
}
