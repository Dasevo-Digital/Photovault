import 'dart:async';

import 'package:abgleich_ui/abgleichsuebersicht.dart';
import 'package:flutter/material.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/services/groessentext.dart';
import 'package:zierbild/bibliothek_eintraege.dart';

import '../l10n/app_localizations.dart';
import '../rituale/ritualfoto.dart';
import '../rituale/ritualkanal.dart';
import '../rituale/ritualplan.dart';
import '../sitzung.dart';
import '../widgetziel.dart';
import 'fotokammer.dart';
import 'alben.dart';
import 'bibliothek.dart';
import 'konto.dart';
import 'suche.dart';
import 'zeitleiste.dart';

/// Die vier Bereiche der App, unten umzuschalten – wie in Immich: Fotos,
/// Suche, Alben und die Bibliothek mit Favoriten, Papierkorb, Karte und
/// Personen. Jeder behält seinen
/// Stand (Scrollposition, Suchtext), während man die anderen ansieht.
class Start extends StatefulWidget {
  const Start({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<Start> createState() => _StartState();
}

class _StartState extends State<Start> {
  var _bereich = 0;
  final _gebaut = <int>{0};

  /// Zurück in der App: sichern, was dazukam. In den Hintergrund: unter
  /// Android an den Vordergrunddienst übergeben, und Abgleich und Uhren
  /// ruhen lassen (#437).
  late final _lebenslauf = AppLifecycleListener(
    onShow: widget.sitzung.weckeInDerApp,
    onResume: () {
      // Die wartende Abfrage ist im Hintergrund abgerissen: gleich neu
      // fragen, statt bis zu einer Minute „nicht erreichbar“ zu zeigen.
      widget.sitzung.abgleich?.jetzt();
      widget.sitzung.sicherung?.zurueckInDerApp();
      _widgetziel();
      // Ein neuer Tag, ein Foto von einem anderen Gerät (#725).
      unawaited(_planer?.jetzt());
      unawaited(_ritualziel());
    },
    onHide: () {
      widget.sitzung.ruheImHintergrund();
      widget.sitzung.sicherung?.imHintergrund();
    },
  );

  @override
  void initState() {
    super.initState();
    _lebenslauf;
    widget.sitzung.neueFaelle.addListener(_neueFaelle);
    widget.sitzung.kammerErinnerung.addListener(_kammerErinnern);
    widget.sitzung.gastansichten.addListener(_nachGastansicht);
    // Ein Tipp auf das Widget „Fotos aus …“ (#701).
    Widgetkanal.beiNeuem(_widgetziel);
    _widgetziel();
    // Ein Tipp auf die Erinnerung eines Rituals (#725).
    widget.sitzung.appSperre?.addListener(_nachSperre);
    Ritualkanal.beiNeuem(() => unawaited(_ritualziel()));
    unawaited(_ritualziel());
  }

  /// Hält die Erinnerungen der Rituale aktuell (#725).
  Ritualplaner? _planer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _richtePlanerAus();
  }

  /// Text und Titel der Erinnerungen folgen Sprache, App-Sperre und
  /// Gastansicht: Auch der Name eines Albums gehört zur Bibliothek, und
  /// ein Gast sähe ihn sonst im Banner über der offenen App.
  void _richtePlanerAus() {
    final t = AppTexte.of(context);
    final s = widget.sitzung;
    final neutral = (s.appSperre?.an ?? false) || s.inGastansicht;
    final titel = neutral ? t.ritualMitteilungTitel : null;
    final p = _planer;
    if (p == null) {
      Ritualplaner.aktiv = _planer =
          Ritualplaner(
              db: () => s.db,
              text: t.ritualMitteilungText,
              offen: () => s.sicherung?.offeneRitualfotos ?? const [],
              uebernimm: () async => s.sicherung?.uebernimmRitualfotos(),
            )
            ..titel = titel
            ..starte();
    } else if (p.text != t.ritualMitteilungText || p.titel != titel) {
      p
        ..text = t.ritualMitteilungText
        ..titel = titel;
      unawaited(p.jetzt());
    }
  }

  /// Was in der Gastansicht aufs Widget getippt wurde, wartet bis danach
  /// (#696); solange tragen die Erinnerungen keinen Albumnamen (#725).
  void _nachGastansicht() {
    if (mounted) _richtePlanerAus();
    if (!widget.sitzung.inGastansicht) {
      unawaited(_widgetziel());
      unawaited(_ritualziel());
    }
  }

  /// Die Kamera eines Rituals wartet, bis die App entsperrt ist.
  void _nachSperre() {
    if (mounted) _richtePlanerAus();
    if (!(widget.sitzung.appSperre?.gesperrt ?? false)) {
      unawaited(_ritualziel());
    }
  }

  var _holtRitual = false;

  /// Öffnet die Kamera des Rituals, an das die Mitteilung erinnert hat.
  ///
  /// **Nicht über der Sperre und nicht in der Gastansicht.** Die Kamera
  /// legt das letzte Foto des Rituals über den Sucher – unter der Sperre
  /// oder für einen Gast wäre das ein Foto aus der Bibliothek ohne
  /// Freigabe. Der Tipp bleibt gemerkt, bis beides vorbei ist.
  Future<void> _ritualziel() async {
    final s = widget.sitzung;
    if (s.inGastansicht || (s.appSperre?.gesperrt ?? false) || _holtRitual) {
      return;
    }
    _holtRitual = true;
    try {
      final album = await Ritualkanal.offenes();
      if (album == null || !mounted) return;
      await nimmRitualfotoAuf(context, s, album);
    } finally {
      _holtRitual = false;
    }
  }

  /// Solange die Frage nach dem gemerkten Foto läuft – nicht, solange es
  /// offen ist: Sonst blieb ein zweiter Tipp nativ gemerkt und öffnete
  /// sich erst Stunden später beim nächsten Zurückkommen.
  var _holtZiel = false;

  /// Ein Tipp kam, während die Frage lief: gleich danach noch einmal.
  var _nochmalHolen = false;

  /// Öffnet das Foto, auf das im Widget getippt wurde.
  Future<void> _widgetziel() async {
    // Über der Gastansicht wäre der volle Betrachter offen (#696); das Ziel
    // bleibt gemerkt, bis sie endet.
    if (widget.sitzung.inGastansicht) return;
    if (_holtZiel) {
      _nochmalHolen = true;
      return;
    }
    _holtZiel = true;
    final Widgetziel? z;
    try {
      z = await Widgetkanal.offenes();
    } finally {
      _holtZiel = false;
    }
    if (_nochmalHolen && mounted) {
      _nochmalHolen = false;
      unawaited(_widgetziel());
    }
    if (z == null || !mounted) return;
    await oeffneWidgetziel(context, widget.sitzung, z);
  }

  /// Fotos, die seit Tagen in der Kammer liegen, fallen sonst nicht auf
  /// (#350).
  void _kammerErinnern() {
    final e = widget.sitzung.kammerErinnerung.value;
    final d = widget.sitzung.fotokammer;
    // Nicht in der Gastansicht (#696): Der Knopf führte aus ihr heraus.
    if (!mounted || e == null || d == null || widget.sitzung.inGastansicht) {
      return;
    }
    final t = AppTexte.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t.kammerWartet(e.anzahl, e.tage)),
        action: SnackBarAction(
          label: t.kammerTitel,
          onPressed: () {
            if (widget.sitzung.inGastansicht) return;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => FotokammerSeite(dienst: d),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Sagt, dass der Server eine Änderung nicht angenommen hat (#340).
  void _neueFaelle() {
    final a = widget.sitzung.abgleich;
    // Der Punkt an der Bibliothek bleibt; in der Gastansicht kein Hinweis
    // (#696).
    if (!mounted || a == null || widget.sitzung.inGastansicht) return;
    final t = AppTexte.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t.syncNichtUebernommen(widget.sitzung.letzteNeueFaelle)),
        action: SnackBarAction(
          label: t.syncAnsehen,
          onPressed: () {
            if (widget.sitzung.inGastansicht) return;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Abgleichsuebersicht(abgleich: a),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Ein Tipp auf „Fotos“ fährt die Zeitleiste zu den neuesten Aufnahmen
  /// zurück – auch wenn sie schon offen ist, wie am Rechner und im
  /// Browser. Ein Zähler statt eines Schalters: Zweimal tippen muss
  /// zweimal wirken.
  final _zeitleisteNachOben = ValueNotifier(0);

  @override
  void dispose() {
    widget.sitzung.neueFaelle.removeListener(_neueFaelle);
    widget.sitzung.kammerErinnerung.removeListener(_kammerErinnern);
    widget.sitzung.gastansichten.removeListener(_nachGastansicht);
    widget.sitzung.appSperre?.removeListener(_nachSperre);
    Widgetkanal.beiNeuem(null);
    Ritualkanal.beiNeuem(null);
    unawaited(_planer?.beende());
    _lebenslauf.dispose();
    _zeitleisteNachOben.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final s = widget.sitzung;
    final titel = [t.navZeitleiste, t.navSuche, t.navAlben, t.navBibliothek];
    Widget seite(int i) => switch (i) {
      0 => Zeitleiste(sitzung: s, nachOben: _zeitleisteNachOben),
      1 => Suche(sitzung: s),
      2 => Alben(sitzung: s),
      _ => Bibliothek(sitzung: s),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(titel[_bereich]),
        actions: [
          // Das Konto als Kreis mit dem Anfangsbuchstaben – wie im Browser.
          IconButton(
            tooltip: t.kontoTitel,
            icon: _Kontokreis(name: s.verbindung?.konto ?? ''),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => Konto(sitzung: s))),
          ),
        ],
      ),
      body: Column(
        children: [
          ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final z = s.abgleichszustand;
              final sp = s.serverspeicher;
              final verbindung = z == null
                  ? null
                  : z.schemaAnders
                  ? (z.appZuAlt ? t.appZuAlt : t.serverZuAlt)
                  : z.abgemeldet
                  ? t.abgemeldetHinweis
                  : !z.erreichbar && !z.ungeklaert
                  ? t.offline(z.ausstehend)
                  : null;
              final konto = sp?.konto;
              final speicher = sp == null
                  ? null
                  : sp.voll
                  ? t.speicherVoll
                  : sp.knapp
                  ? t.speicherKnapp(groessentext(sp.frei ?? 0))
                  // Die Grenze des eigenen Kontos (#698).
                  : switch (konto) {
                      Kontobelegung(:final grenze?, voll: true) =>
                        t.kontingentVoll(groessentext(grenze)),
                      Kontobelegung(:final grenze?, knapp: true) =>
                        t.kontingentKnapp(
                          groessentext(konto.belegt),
                          groessentext(grenze),
                        ),
                      _ => null,
                    };
              final sicherung = s.serversicherung?.warnt ?? false
                  ? t.serverSicherungWarnung
                  : null;
              final text = verbindung ?? speicher ?? sicherung;
              if (text == null) return const SizedBox.shrink();
              return Material(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    verbindung != null
                        ? Icons.cloud_off_outlined
                        : speicher != null
                        ? Icons.storage_outlined
                        : Icons.backup_outlined,
                  ),
                  title: Text(text),
                ),
              );
            },
          ),
          Expanded(
            child: IndexedStack(
              index: _bereich,
              children: [
                // Erst gebaut, wenn man ihn zum ersten Mal öffnet.
                for (var i = 0; i < titel.length; i++)
                  _gebaut.contains(i) ? seite(i) : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _bereich,
        // Die Glanzkachel zeigt die Wahl – siehe [Reiterkachel].
        indicatorColor: Colors.transparent,
        onDestinationSelected: (i) {
          if (i == 0) _zeitleisteNachOben.value++;
          setState(() {
            _bereich = i;
            _gebaut.add(i);
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Reiterkachel(Bibliothekssymbole.fotos),
            selectedIcon: const Reiterkachel(
              Bibliothekssymbole.fotosGewaehlt,
              aktiv: true,
            ),
            label: t.navZeitleiste,
          ),
          NavigationDestination(
            icon: const Reiterkachel(Bibliothekssymbole.suche),
            selectedIcon: const Reiterkachel(
              Bibliothekssymbole.suche,
              aktiv: true,
            ),
            label: t.navSuche,
          ),
          NavigationDestination(
            icon: const Reiterkachel(Bibliothekssymbole.alben),
            selectedIcon: const Reiterkachel(
              Bibliothekssymbole.albenGewaehlt,
              aktiv: true,
            ),
            label: t.navAlben,
          ),
          NavigationDestination(
            // Der Punkt bleibt, bis die Fälle unter „Änderungen und
            // Konflikte“ entschieden sind (#340). Die Bibliothek zeigt dann
            // oben den Weg dorthin (#366).
            icon: ListenableBuilder(
              listenable: widget.sitzung,
              builder: (context, _) => Badge(
                isLabelVisible:
                    (widget.sitzung.abgleichszustand?.faelle ?? 0) > 0,
                child: const Reiterkachel(Bibliothekssymbole.bibliothek),
              ),
            ),
            selectedIcon: const Reiterkachel(
              Bibliothekssymbole.bibliothekGewaehlt,
              aktiv: true,
            ),
            label: t.navBibliothek,
          ),
        ],
      ),
    );
  }
}

class _Kontokreis extends StatelessWidget {
  const _Kontokreis({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    final n = name.trim();
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Bibliotheksfarben.personen, farben.primary],
        ),
      ),
      child: Text(
        n.isEmpty ? '?' : n.characters.first.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
  }
}
