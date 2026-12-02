import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/storage_paths.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../widgets/color_label_picker.dart' show colorLabelSwatches;
import 'bilddekodierung.dart';

/// Wer gerade bestimmt, was das zweite Fenster zeigt, und dessen Tasten
/// bekommt: das Vollbild bzw. die Sichtung oder ein Fotoraster.
abstract interface class Zweitquelle {
  /// Eine Taste aus dem zweiten Fenster – Pfeile, Ziffern, F wirken dort,
  /// wo die Quelle sie auch selbst bekäme.
  KeyEventResult zweitTaste(KeyEvent event);
}

/// Die Sichtung in einem zweiten Fenster, auf Wunsch auf einem anderen
/// Bildschirm (#511, angeregt von digiKam 9.0 „Survey“).
///
/// Das Fenster zeigt das Foto, auf dem das Hauptfenster gerade steht – die
/// Seite des Vollbilds oder die Kachel mit dem Tastaturrahmen im Raster –,
/// und reicht seine Tasten dorthin weiter. Bewertet man im zweiten
/// Fenster, wirkt das wie im Hauptfenster.
///
/// **Eine eigene kleine Engine, die nur anzeigt.** Eine zweite Ansicht
/// derselben Engine wäre einfacher, verlangt unter macOS aber den
/// Mehrfensterbetrieb der Engine, und den schaltet nur Flutters noch
/// gesperrte Fensterverwaltung frei (gemessen: `-[FlutterEngine
/// addViewController:]` bricht sonst mit einer Zusicherung ab). Die zweite
/// Engine öffnet keine Datenbank – sie stünde sonst an der
/// Bibliothekssperre – sondern bekommt von hier Bilddatei, Name, Sterne,
/// Farbe und Favorit geschickt ([ZweitfensterFernApp]) und schickt Tasten
/// zurück. Datei und Sandbox-Freigaben teilt sie, weil sie im selben
/// Prozess läuft.
///
/// Der native Teil steht in macos/Runner/MainFlutterWindow.swift,
/// linux/runner/zweitfenster.cc und windows/runner/zweitfenster.cpp
/// (#512). Unter macOS und Windows startet die zweite Engine mit dem
/// Einstieg `zweitfensterEinstieg`; die Linux-Engine kennt keinen eigenen
/// Einstieg und ruft `main` mit [zweitfensterArgument] auf.
class Zweitfenster extends ChangeNotifier {
  Zweitfenster._();

  static final instanz = Zweitfenster._();

  static const _kanal = MethodChannel('photo_vault/zweitfenster');

  static bool get verfuegbar =>
      !kIsWeb && (Platform.isMacOS || Platform.isLinux || Platform.isWindows);

  bool _offen = false;
  bool get offen => _offen;

  /// Ob die zweite Engine gestartet ist und zuhört.
  bool _bereit = false;
  bool get bereit => _bereit;

  String? _kennung;
  AppDatabase? _db;
  StoragePaths? _pfade;
  Zweitquelle? _quelle;
  StreamSubscription<AssetData?>? _abo;

  String? get kennung => _kennung;

  bool _beschaeftigt = false;

  /// Das Foto [kennung] zeigen; [quelle] bekommt die Tasten.
  void zeige(
    String kennung, {
    required AppDatabase db,
    required StoragePaths pfade,
    required Zweitquelle quelle,
  }) {
    _quelle = quelle;
    if (kennung == _kennung && identical(db, _db)) return;
    _kennung = kennung;
    _db = db;
    _pfade = pfade;
    _beobachte();
  }

  /// Die Quelle verschwindet (Vollbild zu); das Foto bleibt stehen, bis
  /// eine andere Quelle etwas zeigt.
  void meldeAb(Zweitquelle quelle) {
    if (identical(_quelle, quelle)) _quelle = null;
  }

  KeyEventResult taste(KeyEvent event) =>
      _quelle?.zweitTaste(event) ?? KeyEventResult.ignored;

  /// Folgt der Aufnahme in der Datenbank: Bewertung, Farbe und Favorit,
  /// die im Hauptfenster gesetzt werden, gehen sofort hinüber.
  void _beobachte() {
    unawaited(_abo?.cancel());
    _abo = null;
    final kennung = _kennung, db = _db, pfade = _pfade;
    if (!_offen || kennung == null || db == null || pfade == null) return;
    _abo = db.beobachteAufnahme(kennung).listen((asset) async {
      if (asset == null || asset.id != _kennung) return;
      try {
        final datei = await pfade.bereit(
          displayRelativePath(asset, mitAnsichtsbild: false),
        );
        if (asset.id != _kennung || !_offen) return;
        await _sende(Zweitinhalt.ausAufnahme(asset, datei.path).alsKarte());
      } catch (_) {
        // Ohne Datei (offline) bleibt das vorige Foto stehen.
      }
    });
  }

  Future<void> _sende(Map<String, Object?> inhalt) async {
    try {
      await _kanal.invokeMethod<void>('zeige', inhalt);
    } on PlatformException {
      // Das Fenster schliesst gerade.
    } on MissingPluginException {
      // Keine Anbindung.
    }
  }

  Future<void> umschalten({required String titel}) =>
      offen ? schliessen() : oeffnen(titel: titel);

  /// Öffnet das Fenster – auf einem anderen Bildschirm im Vollbild, wenn es
  /// einen gibt, sonst als eigenes Fenster. Liefert, ob es offen ist.
  Future<bool> oeffnen({required String titel}) async {
    if (!verfuegbar) return false;
    if (_offen) return true;
    if (_beschaeftigt) return false;
    _beschaeftigt = true;
    try {
      _kanal.setMethodCallHandler(_vonNativ);
      final ok = await _kanal.invokeMethod<bool>('oeffne', {
        'titel': titel,
        'vollbild': true,
      });
      _offen = ok == true;
      if (_offen) {
        notifyListeners();
        _beobachte();
      }
      return _offen;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } finally {
      _beschaeftigt = false;
    }
  }

  Future<void> schliessen() async {
    if (!_offen) return;
    _geschlossen();
    try {
      await _kanal.invokeMethod<void>('schliesse');
    } on PlatformException {
      // Schon zu.
    } on MissingPluginException {
      // Keine Anbindung – dann gibt es auch kein Fenster.
    }
  }

  void _geschlossen() {
    unawaited(_abo?.cancel());
    _abo = null;
    if (!_offen) return;
    _offen = false;
    _bereit = false;
    notifyListeners();
  }

  Future<Object?> _vonNativ(MethodCall aufruf) async {
    switch (aufruf.method) {
      case 'taste':
        final werte = (aufruf.arguments as Map).cast<String, Object?>();
        final event = tasteAusKarte(werte);
        if (event != null) taste(event);
      case 'bereit':
        _bereit = true;
        notifyListeners();
      case 'geschlossen':
        _geschlossen();
    }
    return null;
  }

  @visibleForTesting
  Future<Object?> vonNativ(MethodCall aufruf) => _vonNativ(aufruf);

  @visibleForTesting
  void zuruecksetzen() {
    unawaited(_abo?.cancel());
    _abo = null;
    _offen = false;
    _bereit = false;
    _kennung = null;
    _db = null;
    _pfade = null;
    _quelle = null;
  }
}

/// Was das zweite Fenster zeigt – als Karte über den Kanal.
@immutable
class Zweitinhalt {
  const Zweitinhalt({
    required this.pfad,
    required this.name,
    required this.sterne,
    this.farbe,
    this.favorit = false,
  });

  factory Zweitinhalt.ausAufnahme(AssetData a, String pfad) => Zweitinhalt(
    pfad: pfad,
    name: a.originalFileName,
    sterne: a.rating,
    farbe: a.colorLabel,
    favorit: a.isFavorite,
  );

  static Zweitinhalt? ausKarte(Object? roh) {
    if (roh is! Map) return null;
    final m = roh.cast<String, Object?>();
    final pfad = m['pfad'], name = m['name'], sterne = m['sterne'];
    if (pfad is! String || name is! String || sterne is! int) return null;
    return Zweitinhalt(
      pfad: pfad,
      name: name,
      sterne: sterne,
      farbe: m['farbe'] as String?,
      favorit: m['favorit'] == true,
    );
  }

  final String pfad;
  final String name;
  final int sterne;
  final String? farbe;
  final bool favorit;

  Map<String, Object?> alsKarte() => {
    'pfad': pfad,
    'name': name,
    'sterne': sterne,
    'farbe': farbe,
    'favorit': favorit,
  };
}

/// Eine Taste als Karte für den Kanal – und zurück. Gebraucht werden nur
/// die logische Taste und ob sie gehalten wird; Umschalt- und Befehlstasten
/// gehören dem Fenster, in dem sie gedrückt sind.
@visibleForTesting
Map<String, Object?>? tasteAlsKarte(KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;
  return {
    'schluessel': event.logicalKey.keyId,
    'wiederholung': event is KeyRepeatEvent,
  };
}

@visibleForTesting
KeyEvent? tasteAusKarte(Map<String, Object?> werte) {
  final id = werte['schluessel'];
  if (id is! int) return null;
  final logisch = LogicalKeyboardKey(id);
  const physisch = PhysicalKeyboardKey(0);
  return werte['wiederholung'] == true
      ? KeyRepeatEvent(
          physicalKey: physisch,
          logicalKey: logisch,
          timeStamp: Duration.zero,
        )
      : KeyDownEvent(
          physicalKey: physisch,
          logicalKey: logisch,
          timeStamp: Duration.zero,
        );
}

// ---------------------------------------------------------------------------
// Die Seite der zweiten Engine
// ---------------------------------------------------------------------------

/// Womit die zweite Engine unter Linux `main` aufruft: Die Linux-Engine
/// kennt keinen eigenen Einstieg, nur Argumente für `main`.
const zweitfensterArgument = '--pv-zweitfenster';

/// Startet die App der zweiten Engine. Die Engines unter macOS und Windows
/// suchen ihren Einstieg in der Wurzelbibliothek; deshalb steht
/// `zweitfensterEinstieg` in main.dart (und im Integrationstest) und ruft
/// nur dies hier auf. Unter Linux ruft `main` es auf, wenn es
/// [zweitfensterArgument] bekommt.
void zweitfensterStarten() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ZweitfensterFernApp());
}

/// Die App der zweiten Engine (Einstieg `zweitfensterEinstieg` in
/// main.dart). Sie kennt weder Datenbank noch Bibliothek: Was sie zeigt,
/// kommt über den Kanal `photo_vault/zweitfenster/inhalt`.
class ZweitfensterFernApp extends StatefulWidget {
  const ZweitfensterFernApp({super.key});

  @override
  State<ZweitfensterFernApp> createState() => _ZweitfensterFernAppState();
}

class _ZweitfensterFernAppState extends State<ZweitfensterFernApp> {
  static const _kanal = MethodChannel('photo_vault/zweitfenster/inhalt');
  final _inhalt = ValueNotifier<Zweitinhalt?>(null);

  @override
  void initState() {
    super.initState();
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'zeige') {
        _inhalt.value = Zweitinhalt.ausKarte(aufruf.arguments);
      }
      return null;
    });
    // Erst jetzt hört jemand zu; vorher Geschicktes ginge verloren.
    unawaited(_meldeBereit());
  }

  /// Meldet „bereit“, bis die native Seite zuhört. Unter Windows läuft die
  /// Engine schon, bevor der Kanal dort angemeldet ist; eine Meldung ohne
  /// Zuhörer kommt als [MissingPluginException] zurück.
  Future<void> _meldeBereit() async {
    for (var versuch = 0; versuch < 50 && mounted; versuch++) {
      try {
        await _kanal.invokeMethod<void>('bereit');
        return;
      } on MissingPluginException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  @override
  void dispose() {
    _inhalt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildDarkTheme(),
    localizationsDelegates: AppTexte.localizationsDelegates,
    supportedLocales: AppTexte.supportedLocales,
    home: ZweitfensterSeite(
      inhalt: _inhalt,
      beiTaste: (event) {
        final karte = tasteAlsKarte(event);
        if (karte == null) return false;
        unawaited(_kanal.invokeMethod<void>('taste', karte));
        return true;
      },
      beiSchliessen: () => unawaited(_kanal.invokeMethod<void>('schliessen')),
    ),
  );
}

/// Was im zweiten Fenster steht: das Foto auf schwarzem Grund, darunter
/// Name, Sterne, Farbe und Favorit.
class ZweitfensterSeite extends StatelessWidget {
  const ZweitfensterSeite({
    super.key,
    required this.inhalt,
    required this.beiTaste,
    required this.beiSchliessen,
  });

  final ValueListenable<Zweitinhalt?> inhalt;

  /// Liefert, ob die Taste weitergereicht wurde.
  final bool Function(KeyEvent event) beiTaste;
  final VoidCallback beiSchliessen;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          beiSchliessen();
          return KeyEventResult.handled;
        }
        return beiTaste(event)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ValueListenableBuilder<Zweitinhalt?>(
          valueListenable: inhalt,
          builder: (context, i, _) {
            if (i == null) {
              return Center(
                child: Text(
                  AppTexte.of(context).zweitLeer,
                  style: const TextStyle(color: Colors.white70),
                ),
              );
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  image: begrenztesBild(File(i.pfad)),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _Angaben(inhalt: i),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Angaben extends StatelessWidget {
  const _Angaben({required this.inhalt});

  final Zweitinhalt inhalt;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.black54,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            inhalt.name,
            style: const TextStyle(color: Colors.white),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (inhalt.favorit)
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.sm),
            child: Icon(Icons.favorite, color: Colors.redAccent),
          ),
        if (inhalt.farbe case final farbe?)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color:
                    colorLabelSwatches[farbe] ??
                    Theme.of(context).colorScheme.outline,
                shape: BoxShape.circle,
              ),
            ),
          ),
        for (var n = 1; n <= 5; n++)
          Icon(
            n <= inhalt.sterne ? Icons.star : Icons.star_border,
            color: Colors.amber,
            size: 20,
          ),
      ],
    ),
  );
}
