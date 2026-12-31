import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:teilen_ui/geteilte_alben.dart' show FernBild;

import '../bilder.dart' show videodauer;
import '../einfuegbares_menue.dart';
import '../fehlertext.dart';
import '../l10n/app_localizations.dart';
import '../seiten/heikel.dart';
import 'anfrage.dart';
import 'archiv.dart';
import 'holen.dart';

/// Was gerade gewählt ist, in welcher Fassung es hinausgeht und wie weit
/// das Holen ist – für alle Seiten der Auswahl (#761).
class Abgabezustand extends ChangeNotifier {
  Abgabezustand({
    required this.archiv,
    required this.kanal,
    required this._ladeverbindung,
    required this._zonen,
    required this._neuerOrdner,
    this.takt = const Duration(seconds: 1),
  });

  final Archiv archiv;
  final Abgabekanal kanal;

  /// Eine eigene Verbindung je Holen: Schliessen bricht die laufende
  /// Übertragung ab, ohne die Listen zu stören.
  final Serververbindung Function() _ladeverbindung;
  final Future<Privatzonen?> Function() _zonen;
  final Future<Directory> Function() _neuerOrdner;

  /// Wie oft beim Umwandeln eines Videos nachgefragt wird.
  final Duration takt;

  Abgabeanfrage get anfrage => archiv.anfrage;
  Serververbindung get verbindung => archiv.verbindung;

  final _gewaehlt = <String, Abgabezeile>{};
  var _original = false;

  /// Ob die Originale hinausgehen; sonst die Fassung ohne Ort (Vorgabe).
  bool get original => _original && anfrage.originalErlaubt;
  set original(bool wert) {
    if (wert == _original) return;
    _original = wert;
    notifyListeners();
  }

  /// In der Reihenfolge des Wählens.
  List<Abgabezeile> get gewaehlt => List.unmodifiable(_gewaehlt.values);

  bool istGewaehlt(String id) => _gewaehlt.containsKey(id);

  void umschalten(Abgabezeile z) {
    if (_gewaehlt.remove(z.id) == null) _gewaehlt[z.id] = z;
    notifyListeners();
  }

  /// Wie weit das Holen ist; `null`, solange nichts läuft. Mit `nr == 0`
  /// fragt die Auswahl noch, ob etwas heikel ist.
  final laden = ValueNotifier<Ladestand?>(null);

  bool get laeuft => laden.value != null;
  VoidCallback? _abbruch;

  /// Bricht das Holen ab; `false`, wenn nichts lief.
  bool brichLadenAb() {
    final a = _abbruch;
    if (a == null) return false;
    a();
    return true;
  }

  /// Holt [zeilen] in der gewählten Fassung (siehe [Abgabeholer]).
  Future<Abgabeergebnis> hole(List<Abgabezeile> zeilen) async {
    final v = _ladeverbindung();
    var abgebrochen = false;
    _abbruch = () {
      abgebrochen = true;
      v.schliesse();
    };
    laden.value = (
      nr: 1,
      von: zeilen.length,
      wandelt: false,
      erhalten: 0,
      gesamt: null,
    );
    try {
      final mitOriginal = original;
      final zonen = mitOriginal ? await _zonen() : null;
      final ordner = await _neuerOrdner();
      return await Abgabeholer(v, ordner: ordner, takt: takt).hole(
        zeilen,
        original: mitOriginal,
        zonen: zonen,
        stand: (s) {
          if (!abgebrochen) laden.value = s;
        },
        abgebrochen: () => abgebrochen,
      );
    } finally {
      _abbruch = null;
      laden.value = null;
      if (!abgebrochen) v.schliesse();
    }
  }

  @override
  void dispose() {
    laden.dispose();
    super.dispose();
  }
}

/// Gibt [zeilen] an die App, die gefragt hat: erst der Hinweis auf heikle
/// Fotos (#727), dann holen, dann zurück. Was nicht kam, wird vorher
/// gesagt; kam gar nichts, bleibt die Auswahl offen.
Future<void> uebergib(
  BuildContext context,
  Abgabezustand zustand,
  List<Abgabezeile> zeilen,
) async {
  if (zeilen.isEmpty || zustand.laeuft) return;
  final t = AppTexte.of(context);
  var auswahl = zeilen;
  // Kurz, solange der Server prüft – sonst geschähe nach dem Tipp nichts
  // Sichtbares.
  zustand.laden.value = (
    nr: 0,
    von: auswahl.length,
    wandelt: false,
    erhalten: 0,
    gesamt: null,
  );
  final List<Map<String, Object?>> heikel;
  try {
    heikel = await heikleFotos(zustand.verbindung, {
      'ids': [for (final z in auswahl) z.id],
    });
  } finally {
    zustand.laden.value = null;
  }
  if (heikel.isNotEmpty) {
    if (!context.mounted) return;
    final wahl = await frageHeikel(
      context,
      zustand.verbindung,
      heikel,
      text: t.abgabeHeikelText(heikel.length),
    );
    if (wahl == null) return;
    final ids = {for (final h in heikel) '${h['id']}'};
    if (wahl == Heikelwahl.weglassen) {
      auswahl = [
        for (final z in auswahl)
          if (!ids.contains(z.id)) z,
      ];
      if (auswahl.isEmpty) return;
    } else {
      try {
        await trotzdemTeilen(zustand.verbindung, ids.toList());
      } on Object catch (f) {
        // Dann wird beim nächsten Mal wieder gefragt.
        debugPrint('Trotzdem teilen nicht gemerkt: $f');
      }
    }
  }
  final r = await zustand.hole(auswahl);
  if (r.abgebrochen || !context.mounted) return;
  final privat = r.ausgelassen > 0
      ? t.teilenPrivatzoneAusgelassen(r.ausgelassen)
      : null;
  if (r.dateien.isEmpty) {
    final grund = switch (r.fehler) {
      null when privat != null => null,
      KeineVerbindung() => t.abgabeOhneNetz,
      Serverfehler(abgemeldet: true) => t.abgemeldetHinweis,
      _ => t.betrachterNichtGeladen,
    };
    await _melde(context, [?grund, ?privat].join('\n\n'));
    return;
  }
  if (r.gescheitert > 0 || privat != null) {
    final ja = await _frage(
      context,
      [
        if (r.gescheitert > 0) t.abgabeTeils(r.dateien.length, auswahl.length),
        ?privat,
      ].join('\n\n'),
      t.abgabeUebergeben(r.dateien.length),
    );
    if (ja != true) return;
  }
  try {
    await zustand.kanal.fertig(r.dateien);
  } on Object catch (f) {
    debugPrint('Auswahl nicht übergeben: $f');
    if (context.mounted) await _melde(context, t.fehlerAllgemein);
  }
}

Future<void> _melde(BuildContext context, String text) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    content: Text(text),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(MaterialLocalizations.of(context).okButtonLabel),
      ),
    ],
  ),
);

Future<bool?> _frage(BuildContext context, String text, String ja) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppTexte.of(context).abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(ja),
          ),
        ],
      ),
    );

/// Die Auswahl für eine andere App (#761): Fotos, Favoriten, Alben und
/// Suche aus dem Archiv beim Server, oben die Fassung, unten zum Übergeben.
///
/// Ein Tipp gibt das Foto gleich zurück; erlaubt die App mehrere
/// (`EXTRA_ALLOW_MULTIPLE`), wählt er aus, und der Knopf gibt alle.
class Abgabeseite extends StatefulWidget {
  const Abgabeseite({super.key, required this.zustand});

  final Abgabezustand zustand;

  @override
  State<Abgabeseite> createState() => _AbgabeseiteState();
}

class _AbgabeseiteState extends State<Abgabeseite> {
  var _reiter = 0;

  /// Erst beim ersten Besuch geladen – sonst fragte jeder Start vier
  /// Listen beim Server ab.
  final _besucht = {0};

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final z = widget.zustand;
    final aufrufer = z.anfrage.aufrufer;
    final seiten = <Widget Function()>[
      () => Abgaberaster(
        zustand: z,
        lade: z.archiv.zuletzt,
        leer: t.zeitleisteLeer,
      ),
      () => Abgaberaster(
        zustand: z,
        lade: z.archiv.favoriten,
        leer: t.bibFavoritenLeer,
      ),
      () => _Albenliste(zustand: z),
      () => _Suchseite(zustand: z),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => unawaited(z.kanal.abbrechen())),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.abgabeTitel),
            if (aufrufer != null && aufrufer.isNotEmpty)
              Text(
                t.abgabeFuer(aufrufer),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          _Fassungswahl(zustand: z),
          Expanded(
            child: IndexedStack(
              index: _reiter,
              children: [
                for (final (i, seite) in seiten.indexed)
                  _besucht.contains(i) ? seite() : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _Uebergabeknopf(zustand: z),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _reiter,
        onDestinationSelected: (i) => setState(() {
          _reiter = i;
          _besucht.add(i);
        }),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.photo_library_outlined),
            label: t.navZeitleiste,
          ),
          NavigationDestination(
            icon: const Icon(Icons.favorite_border),
            label: t.bibFavoriten,
          ),
          NavigationDestination(
            icon: const Icon(Icons.photo_album_outlined),
            label: t.navAlben,
          ),
          NavigationDestination(
            icon: const Icon(Icons.search),
            label: t.navSuche,
          ),
        ],
      ),
    );
  }
}

/// Ohne Ort (Vorgabe) oder Original – und was das heisst.
class _Fassungswahl extends StatelessWidget {
  const _Fassungswahl({required this.zustand});

  final Abgabezustand zustand;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final stil = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return ListenableBuilder(
      listenable: zustand,
      builder: (context, _) {
        final erlaubt = zustand.anfrage.originalErlaubt;
        final original = zustand.original;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (erlaubt)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.location_off_outlined),
                      label: Text(t.abgabeOhneOrt),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.insert_drive_file_outlined),
                      label: Text(t.teilenOriginal),
                    ),
                  ],
                  selected: {original},
                  onSelectionChanged: (w) => zustand.original = w.first,
                ),
              const SizedBox(height: 4),
              Text(
                !erlaubt
                    ? t.abgabeNurOhneOrt
                    : original
                    ? t.abgabeOriginalHinweis
                    : t.abgabeOhneOrtHinweis,
                style: stil,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Gibt die gewählten zurück – nur, wenn die App mehrere nimmt.
class _Uebergabeknopf extends StatelessWidget {
  const _Uebergabeknopf({required this.zustand});

  final Abgabezustand zustand;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zustand,
    builder: (context, _) {
      final n = zustand.gewaehlt.length;
      if (!zustand.anfrage.mehrere || n == 0) return const SizedBox.shrink();
      return FloatingActionButton.extended(
        onPressed: () => uebergib(context, zustand, zustand.gewaehlt),
        icon: const Icon(Icons.check),
        label: Text(AppTexte.of(context).abgabeUebergeben(n)),
      );
    },
  );
}

/// Was die Seite zu einem Fehler beim Laden sagt, mit „Erneut versuchen“.
class _Fehlerbild extends StatelessWidget {
  const _Fehlerbild({required this.fehler, required this.erneut});

  final Object fehler;
  final VoidCallback erneut;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final text = switch (fehler) {
      KeineVerbindung() => t.abgabeOhneNetz,
      Serverfehler(abgemeldet: true) => t.abgemeldetHinweis,
      _ => fehlertext(t, fehler),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              fehler is KeineVerbindung ? Icons.cloud_off : Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: erneut, child: Text(t.abgabeErneut)),
          ],
        ),
      ),
    );
  }
}

/// Eine Liste des Archivs als Kacheln, seitenweise geladen.
class Abgaberaster extends StatefulWidget {
  const Abgaberaster({
    super.key,
    required this.zustand,
    required this.lade,
    required this.leer,
  });

  final Abgabezustand zustand;

  /// Die Seite nach [weiter] – `null` für die erste.
  final Future<Archivseite> Function(String? weiter) lade;

  /// Was dasteht, wenn die Liste leer ist.
  final String leer;

  @override
  State<Abgaberaster> createState() => _AbgaberasterState();
}

class _AbgaberasterState extends State<Abgaberaster> {
  final _zeilen = <Abgabezeile>[];
  String? _weiter;
  var _erste = true;
  var _laedt = false;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    unawaited(_mehr());
  }

  Future<void> _mehr() async {
    if (_laedt || (!_erste && _weiter == null)) return;
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      // Fragt die App nur nach Fotos, bleiben von einer Seite womöglich
      // nur wenige: dann gleich die nächste, bis der Bildschirm voll ist.
      var runden = 0;
      do {
        final s = await widget.lade(_erste ? null : _weiter);
        if (!mounted) return;
        _zeilen.addAll(s.zeilen);
        _weiter = s.weiter;
        _erste = false;
        runden++;
      } while (_weiter != null && _zeilen.length < 60 && runden < 5);
    } on Object catch (f) {
      if (!mounted) return;
      _fehler = f;
    }
    if (mounted) setState(() => _laedt = false);
  }

  void _neu() {
    setState(() {
      _zeilen.clear();
      _weiter = null;
      _erste = true;
    });
    unawaited(_mehr());
  }

  @override
  Widget build(BuildContext context) {
    final fehler = _fehler;
    if (_erste) {
      if (fehler != null) return _Fehlerbild(fehler: fehler, erneut: _neu);
      return const Center(child: CircularProgressIndicator());
    }
    if (_zeilen.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(widget.leer, textAlign: TextAlign.center),
        ),
      );
    }
    final mehrDa = _weiter != null || fehler != null;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 800 && fehler == null) unawaited(_mehr());
        return false;
      },
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(2, 2, 2, 88),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 128,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemCount: _zeilen.length + (mehrDa ? 1 : 0),
        itemBuilder: (context, i) {
          if (i < _zeilen.length) {
            return _Kachel(zustand: widget.zustand, zeile: _zeilen[i]);
          }
          if (fehler != null) {
            return IconButton(
              onPressed: _mehr,
              tooltip: AppTexte.of(context).abgabeErneut,
              icon: const Icon(Icons.refresh),
            );
          }
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }
}

class _Kachel extends StatelessWidget {
  const _Kachel({required this.zustand, required this.zeile});

  final Abgabezustand zustand;
  final Abgabezeile zeile;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final z = zeile;
    final mehrere = zustand.anfrage.mehrere;
    final leer = ColoredBox(
      color: farben.surfaceContainerHighest,
      child: Icon(
        z.video ? Icons.movie_outlined : Icons.image_outlined,
        color: farben.onSurfaceVariant,
      ),
    );
    return ListenableBuilder(
      listenable: zustand,
      builder: (context, _) {
        final gewaehlt = zustand.istGewaehlt(z.id);
        return Semantics(
          button: true,
          selected: mehrere ? gewaehlt : null,
          label: [
            if (z.video) ...[
              t.kachelVideo,
              if (z.dauer != null) videodauer(z.dauer!),
            ] else
              t.kachelFoto,
            z.name,
          ].join(' '),
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => mehrere
                ? zustand.umschalten(z)
                : uebergib(context, zustand, [z]),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (z.miniatur)
                  Image(
                    image: ResizeImage.resizeIfNeeded(
                      384,
                      null,
                      FernBild(zustand.verbindung, z.miniaturpfad),
                    ),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => leer,
                  )
                else
                  leer,
                if (z.video)
                  Positioned(
                    left: 4,
                    bottom: 4,
                    child: _Marke(
                      icon: Icons.play_arrow,
                      text: z.dauer == null ? null : videodauer(z.dauer!),
                    ),
                  ),
                if (gewaehlt)
                  ColoredBox(color: farben.primary.withValues(alpha: 0.25)),
                if (mehrere)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Icon(
                      gewaehlt ? Icons.check_circle : Icons.circle_outlined,
                      color: gewaehlt ? farben.primary : Colors.white,
                      shadows: const [Shadow(blurRadius: 3)],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Marke extends StatelessWidget {
  const _Marke({required this.icon, this.text});

  final IconData icon;
  final String? text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          if (text != null)
            Text(
              text!,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
        ],
      ),
    ),
  );
}

class _Albenliste extends StatefulWidget {
  const _Albenliste({required this.zustand});

  final Abgabezustand zustand;

  @override
  State<_Albenliste> createState() => _AlbenlisteState();
}

class _AlbenlisteState extends State<_Albenliste> {
  List<Archivalbum>? _alben;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    unawaited(_lade());
  }

  Future<void> _lade() async {
    setState(() {
      _alben = null;
      _fehler = null;
    });
    try {
      final a = await widget.zustand.archiv.alben();
      if (mounted) setState(() => _alben = a);
    } on Object catch (f) {
      if (mounted) setState(() => _fehler = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final fehler = _fehler;
    if (fehler != null) return _Fehlerbild(fehler: fehler, erneut: _lade);
    final alben = _alben;
    if (alben == null) return const Center(child: CircularProgressIndicator());
    if (alben.isEmpty) return Center(child: Text(t.albenLeer));
    final farben = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: alben.length,
      itemBuilder: (context, i) {
        final a = alben[i];
        final bild = a.titelbild;
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox.square(
              dimension: 48,
              child: bild == null
                  ? ColoredBox(color: farben.surfaceContainerHighest)
                  : Image(
                      image: ResizeImage.resizeIfNeeded(
                        160,
                        null,
                        FernBild(
                          widget.zustand.verbindung,
                          Abgabezeile(id: bild, name: '').miniaturpfad,
                        ),
                      ),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          ColoredBox(color: farben.surfaceContainerHighest),
                    ),
            ),
          ),
          title: Text(a.name),
          subtitle: Text(t.linkAnzahl(a.anzahl)),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _Albumseite(zustand: widget.zustand, album: a),
            ),
          ),
        );
      },
    );
  }
}

class _Albumseite extends StatelessWidget {
  const _Albumseite({required this.zustand, required this.album});

  final Abgabezustand zustand;
  final Archivalbum album;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(album.name)),
    body: Column(
      children: [
        _Fassungswahl(zustand: zustand),
        Expanded(
          child: Abgaberaster(
            zustand: zustand,
            lade: (_) => zustand.archiv.album(album.id),
            leer: AppTexte.of(context).sucheNichts,
          ),
        ),
      ],
    ),
    floatingActionButton: _Uebergabeknopf(zustand: zustand),
  );
}

class _Suchseite extends StatefulWidget {
  const _Suchseite({required this.zustand});

  final Abgabezustand zustand;

  @override
  State<_Suchseite> createState() => _SuchseiteState();
}

class _SuchseiteState extends State<_Suchseite> {
  final _feld = TextEditingController();
  var _inhalt = true;

  /// Zählt die Suchen: Jede neue baut ihr Raster neu.
  var _lauf = 0;
  String? _text;
  List<String> _kennungen = const [];

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  void _suche() {
    final text = _feld.text.trim();
    setState(() {
      _text = text.isEmpty ? null : text;
      _lauf++;
    });
  }

  Future<Archivseite> _lade(String text, bool inhalt, String? weiter) async {
    final archiv = widget.zustand.archiv;
    if (weiter != null) return archiv.suchtreffer(_kennungen, weiter);
    final r = await archiv.suche(text, inhalt: inhalt);
    _kennungen = r.kennungen;
    if (!r.inhaltGeht && mounted) {
      setState(() => _inhalt = false);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppTexte.of(context).sucheKeinModell)),
      );
    }
    return r.seite;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final text = _text;
    final inhalt = _inhalt;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: TextField(
            controller: _feld,
            contextMenuBuilder: einfuegbaresMenue,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _suche(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: inhalt ? t.sucheHinweisInhalt : t.sucheHinweisText,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(t.sucheInhalt),
                selected: inhalt,
                onSelected: (_) {
                  setState(() => _inhalt = true);
                  if (_text != null) _suche();
                },
              ),
              ChoiceChip(
                label: Text(t.sucheText),
                selected: !inhalt,
                onSelected: (_) {
                  setState(() => _inhalt = false);
                  if (_text != null) _suche();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: text == null
              ? const SizedBox.shrink()
              : Abgaberaster(
                  key: ValueKey(_lauf),
                  zustand: widget.zustand,
                  lade: (weiter) => _lade(text, inhalt, weiter),
                  leer: t.sucheNichts,
                ),
        ),
      ],
    );
  }
}

/// Was über allem liegt, solange geholt wird: Fortschritt und Abbrechen.
class Ladeschicht extends StatelessWidget {
  const Ladeschicht({super.key, required this.zustand});

  final Abgabezustand zustand;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Ladestand?>(
    valueListenable: zustand.laden,
    builder: (context, s, _) {
      if (s == null) return const SizedBox.shrink();
      final t = AppTexte.of(context);
      final gesamt = s.gesamt;
      return Stack(
        children: [
          const ModalBarrier(dismissible: false, color: Colors.black45),
          Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      value: gesamt != null && gesamt > 0 && !s.wandelt
                          ? (s.erhalten / gesamt).clamp(0.0, 1.0)
                          : null,
                    ),
                    if (s.nr > 0) ...[
                      const SizedBox(height: 16),
                      Text(
                        s.wandelt
                            ? t.abgabeWandelt
                            : t.abgabeLaedt(s.nr, s.von),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: zustand.brichLadenAb,
                        child: Text(t.abbrechen),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
