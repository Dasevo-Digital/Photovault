import 'package:abgleich_ui/l10n/sync_texte.dart';
import 'dart:io';
import 'services/farbverwaltung.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';

import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:gelaende/texte.dart' show GelaendeTexte;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'l10n/app_localizations.dart';
import 'screens/bibliothek_belegt_screen.dart';
import 'screens/bibliothek_unerreichbar_screen.dart';
import 'screens/fruehere_daten_screen.dart';
import 'services/zweitfenster.dart';
import 'screens/home_shell.dart';
import 'screens/initialisierungsfehler_screen.dart';
import 'services/tokenablage.dart';
import 'services/bilddekodierung.dart';
import 'services/beenden_waechter.dart';
import 'services/native_image_converter.dart' show AppBildwerkzeuge;
import 'package:kern/services/bildwerkzeuge.dart' show Bildwerkzeuge;
import 'state/library_state.dart';
import 'theme/app_theme.dart';
import 'theme/zierbaum_farben.dart' show zierschriftenLizenzenAnmelden;
import 'package:kern/services/eigenkarte.dart';
import 'services/schwebevorschau.dart';
import 'widgets/mini_location_map.dart'
    show
        kartenSpeicherEinrichten,
        setzeCartoSchluessel,
        setzeEigeneKarte,
        setzeKarteHochaufloesend;
import 'services/bearbeitungsprogramme.dart';
import 'services/meldungsdienst.dart';
import 'services/serversperre.dart';
import 'widgets/beenden_dialog.dart';
import 'widgets/meldungsfenster.dart';
import 'widgets/schwebevorschau.dart';
import 'widgets/stromhalter.dart';

/// Einstieg der zweiten Engine für das Fenster der Sichtung (#511), siehe
/// [Zweitfenster]. Sie zeigt nur an, was ihr das Hauptprogramm schickt, und
/// öffnet keine Bibliothek.
@pragma('vm:entry-point')
void zweitfensterEinstieg() => zweitfensterStarten();

Future<void> main([List<String> argumente = const []]) async {
  // Die zweite Engine unter Linux kommt hier herein (#512): Sie kennt
  // keinen eigenen Einstieg. Alles Weitere gehört nur dem Hauptprogramm.
  if (argumente.contains(zweitfensterArgument)) {
    zweitfensterStarten();
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  Farbverwaltung.registriereLizenz();
  // Meldungen aus dem Kern (package:kern) wie die der App: über
  // debugPrint, das lange Ausgaben nicht verschluckt.
  protokollZiel = debugPrint;
  // Import und Auswertungen im Kern nehmen den Bildweg der App: unter
  // macOS den nativen Kanal, sonst die Werkzeuge.
  Bildwerkzeuge.standard = const AppBildwerkzeuge();
  // Muss vor der ersten Videowiedergabe laufen (siehe widgets/video_playback.dart).
  MediaKit.ensureInitialized();
  // Ohne Argument werden alle Locales vorbereitet – nötig, weil die
  // Sprache zur Laufzeit umschaltbar ist und die Datumsnamen sonst für
  // die jeweils andere fehlten.
  await initializeDateFormatting();
  // Muss vor der ersten Karte laufen: Der Kachelspeicher ist ein
  // Einzelstueck, dessen Angaben nur beim ersten Anlegen wirken.
  kartenSpeicherEinrichten();
  // Der Bildspeicher, bevor die erste Kachel gezeichnet wird
  // (siehe bildspeicherEinrichten).
  bildspeicherEinrichten();
  // Die Lizenzen der mitgelieferten Schriften anmelden, damit sie in der
  // Lizenzuebersicht auftauchen (siehe zierschriftenLizenzenAnmelden).
  zierschriftenLizenzenAnmelden();
  // Was in einer verbundenen Bibliothek noch nicht geht, meldet sich als
  // Hinweis statt als Fehler (siehe serversperre.dart).
  richteServersperreEin();
  // Das Server-Token im Datenordner der App und nicht neben der Bibliothek
  // (siehe services/tokenablage.dart) – bevor die erste Verbindung gelesen
  // wird.
  // Geht das nicht (Datenordner nicht bestimmbar), bleibt es in der Datei –
  // den Fehler meldet der Start der Bibliothek gleich selbst.
  try {
    Verbindungsdatei.tokenablage = await AppTokenablage.imDatenordner();
  } catch (_) {}
  runApp(const PhotoVaultApp());
}

/// Meldet jede Bedienung an die Bibliothek (siehe
/// [LibraryState.benutzungMelden]): Die Restaurierungswarteschlange läuft
/// nur, wenn die App wirklich unbenutzt ist. Pointer-Signale decken das
/// Mausrad/Trackpad ab; Bewegung deckt Ziehen und Scrollen ab, ohne für
/// jede Geste eigene Spezialwege zu brauchen.
///
/// Liegt über jedem Bildschirm – auch über denen, die vor dem Öffnen der
/// Bibliothek stehen.
class Benutzungsmelder extends StatelessWidget {
  const Benutzungsmelder({
    super.key,
    required this.library,
    required this.child,
  });

  final LibraryState library;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => library.benutzungMelden(),
    onPointerMove: (_) => library.benutzungMelden(),
    onPointerSignal: (_) => library.benutzungMelden(),
    child: child,
  );
}

class PhotoVaultApp extends StatefulWidget {
  const PhotoVaultApp({super.key});

  @override
  State<PhotoVaultApp> createState() => _PhotoVaultAppState();
}

class _PhotoVaultAppState extends State<PhotoVaultApp> {
  /// Der Einstellungsstrom, festgehalten über die Neuaufbauten hinweg, die
  /// der [Consumer] unten bei jeder Meldung auslöst.
  final _einstellungen = Stromhalter<AppSettingsData?>();

  /// Nötig, um von ausserhalb des Widget-Baums einen Dialog zu zeigen: Die
  /// Frage nach dem Beenden kommt über einen Plattform-Kanal herein, nicht
  /// aus einem Knopfdruck – dort gibt es keinen BuildContext.
  final _navigator = GlobalKey<NavigatorState>();
  final _waechter = BeendenWaechter();

  @override
  void initState() {
    super.initState();
    // Nur macOS: Nur dort gibt es die native Gegenstelle. Unter Linux und
    // Windows bleibt es beim bisherigen Verhalten.
    if (!kIsWeb && Platform.isMacOS) _waechter.horche(_darfBeenden);
  }

  @override
  void dispose() {
    _waechter.schweige();
    super.dispose();
  }

  /// Beantwortet die Frage der nativen Seite. Läuft nichts, wird ohne
  /// Rückfrage beendet – eine Bestätigung, die immer erscheint, lernt man
  /// wegzuklicken.
  ///
  /// Darf beendet werden, schliesst die Bibliothek vorher ihre Datenbank
  /// (siehe [LibraryState.vorDemBeenden], #215). Danach endet die App:
  /// Fenster und Programm fragen nur ein einziges Mal (BeendenChannel).
  Future<bool> _darfBeenden() async {
    final kontext = _navigator.currentContext;
    if (kontext == null || !kontext.mounted) return true;
    final library = Provider.of<LibraryState>(kontext, listen: false);
    final darf =
        !library.etwasLaeuft || await zeigeBeendenFrage(kontext, library);
    if (darf) await library.vorDemBeenden();
    return darf;
  }

  /// Was zuletzt an die Kartenschicht und die Kachelwand ging – damit ein
  /// Neuaufbau ohne geänderte Einstellungen nichts erneut setzt.
  AppSettingsData? _weitergegeben;
  bool _schonWeitergegeben = false;

  /// Reicht die Einstellungen, die ausserhalb des Widget-Baums gelten, an
  /// ihre Stellen weiter.
  ///
  /// Das geschieht im Aufbau und nicht in einem eigenen Abo, weil dies die
  /// einzige Stelle ist, die IMMER von einer Änderung erfährt, und zwar
  /// **bevor** die Karten darunter neu gebaut werden: Die Einstellungen
  /// schreiben in dieselbe Zeile, die der Strom beobachtet. Es sind reine
  /// Zuweisungen ohne Rückwirkung auf den Aufbau, und sie laufen nur, wenn
  /// sich die Zeile wirklich geändert hat.
  void _einstellungenWeitergeben(AppSettingsData? e) {
    if (_schonWeitergegeben && e == _weitergegeben) return;
    _schonWeitergegeben = true;
    _weitergegeben = e;
    // Der CARTO-Schlüssel für die dunkle Karte.
    setzeCartoSchluessel(e?.cartoSchluessel);
    // Die doppelte Auflösung: Wer sie umlegt, soll die Karte danach sofort
    // anders sehen und nicht erst nach einem Neustart.
    setzeKarteHochaufloesend(e?.karteHochaufloesend ?? true);
    // Die Schwebe-Vorschau: Wer sie abschaltet, soll die Kachelwand danach
    // sofort still haben.
    setzeSchwebevorschau(e?.schwebeVorschau ?? true);
    // Die eigene Kartenquelle.
    setzeEigeneKarte(
      Eigenkarte.aus(
        name: e?.eigeneKarteName,
        url: e?.eigeneKarteUrl,
        nennung: e?.eigeneKarteNennung,
        stufe: e?.eigeneKarteStufe,
        zugestimmt: e?.eigeneKarteZugestimmt ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LibraryState()..initialize(),
      child: Consumer<LibraryState>(
        builder: (context, library, _) {
          // Kein Stream, solange die DB noch nicht bereit ist (initialize()
          // noch nicht durchgelaufen) – StreamBuilder bleibt dann einfach im
          // Anfangszustand (kein Fehler), themeModeFromString(null) liefert
          // ThemeMode.system als Default.
          return StreamBuilder<AppSettingsData?>(
            // Festgehalten (siehe [Stromhalter]): Dieser Aufbau läuft bei
            // JEDER Meldung des Bibliothekszustands erneut, und ein neu
            // erzeugter Strom hiesse jedes Mal ein neues Abo samt frischer
            // Abfrage.
            stream: library.isReady
                ? _einstellungen.hole(true, () => library.db.watchAppSettings())
                : null,
            builder: (context, settingsSnapshot) {
              _einstellungenWeitergeben(settingsSnapshot.data);
              return MaterialApp(
                title: 'Photo Vault',
                navigatorKey: _navigator,
                debugShowCheckedModeBanner: false,
                // Der Meldungsstapel liegt über allem, was der Navigator
                // zeigt: Eine Meldung, die beim Bildschirmwechsel
                // verschwände, wäre keine – und ein Blatt, das sie
                // verdeckte, auch nicht.
                builder: (context, kind) {
                  meldeAbgleichsgrenze = () =>
                      melde.hinweis(AppTexte.of(context).syncAuswahlZuGross);
                  meldeServersperre = () =>
                      melde.hinweis(AppTexte.of(context).nurOhneServer);
                  // Arbeitskopien für andere Programme (#499) gehen beim
                  // Sperren und endgültigen Löschen mit.
                  library.beiKlartextFort = (ids) async {
                    final geblieben = await Bearbeitungsprogramme.standard
                        .raeumeKlartextWeg(ids);
                    if (geblieben.isEmpty || !context.mounted) return;
                    melde.warnung(
                      AppTexte.of(context).fremdArbeitsdateienGeblieben(
                        geblieben.map((d) => d.path).join(', '),
                      ),
                    );
                  };
                  return Benutzungsmelder(
                    library: library,
                    child: mitMeldungen(kind),
                  );
                },
                theme: buildLightTheme(),
                darkTheme: buildDarkTheme(),
                themeMode: themeModeFromString(
                  settingsSnapshot.data?.themeMode,
                ),
                // null = Systemsprache, siehe localeFromString.
                locale: localeFromString(settingsSnapshot.data?.sprache),
                supportedLocales: AppTexte.supportedLocales,
                localizationsDelegates: const [
                  SyncTexte.delegate,
                  AppTexte.delegate,
                  GelaendeTexte.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                // Reihenfolge mit Bedacht: Gesperrte Daten einer früheren
                // Kennung zuerst (vor ihnen ist nichts bestimmt, nicht
                // einmal der Datenordner), dann die belegte Bibliothek.
                // `isReady` bleibt in diesen Fällen dauerhaft falsch – wer
                // nur darauf prüft, zeigt einen Ladekreis, der sich nie
                // dreht (siehe LibraryState.initialize).
                home: library.fruehereGesperrt != null
                    ? FruehereDatenScreen(library: library)
                    : library.bibliothekBelegt
                    ? BibliothekBelegtScreen(library: library)
                    : library.unerreichbar != null
                    ? BibliothekUnerreichbarScreen(library: library)
                    : library.initialisierungsfehler != null
                    ? InitialisierungsfehlerScreen(
                        fehler: library.initialisierungsfehler!,
                        erneutVersuchen: library.initialize,
                        ohneKopieUmstufen: library.ohneKopieUmstufen,
                        abgebrocheneUmstufung: library.abgebrocheneUmstufung,
                        umstufungNeuBeginnen: library.umstufungNeuBeginnen,
                      )
                    : !library.isReady
                    ? Scaffold(
                        body: Center(
                          child: library.kopieVorUmstufung == null
                              ? const CircularProgressIndicator()
                              : const _KopieVorUmstufung(),
                        ),
                      )
                    // Der Bereich fuer die Schwebe-Vorschau liegt
                    // ueber allem, was Kacheln zeigt - und es gibt
                    // genau einen davon, weil es genau einen
                    // Abspieler geben soll.
                    : SchwebevorschauBereich(
                        db: library.db,
                        paths: library.paths,
                        child: HomeShell(library: library),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Der Ladekreis, während der Start vor dem Umstufen die Bibliothek
/// kopiert (#789): Bei einigen hundert MB dauert das, und ohne Satz sähe
/// es aus wie ein hängender Start.
class _KopieVorUmstufung extends StatelessWidget {
  const _KopieVorUmstufung();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 24),
        Text(
          AppTexte.of(context).startKopieVorUmstufung,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
