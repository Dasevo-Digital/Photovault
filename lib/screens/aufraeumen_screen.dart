import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/aufraeumen.dart';
import 'package:kern/services/groessentext.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/bibliotheksbild.dart';

/// Aufräumen (#723): die Listen zum Durchsehen, jede mit dem, was sie noch
/// anbietet. Was behalten wurde, fehlt beim nächsten Öffnen – auf jedem
/// Gerät, denn das Behalten wird abgeglichen.
class AufraeumenScreen extends StatefulWidget {
  const AufraeumenScreen({super.key, required this.library});

  final LibraryState library;

  @override
  State<AufraeumenScreen> createState() => _AufraeumenScreenState();
}

/// Titel und Erklärung einer Liste – auch für den Bibliothekszustand.
(String, String) aufraeumlisteTexte(AppTexte t, Aufraeumliste l) => switch (l) {
  Aufraeumliste.bildschirmfotos => (
    t.aufrListeBildschirmfotos,
    t.aufrListeBildschirmfotosText,
  ),
  Aufraeumliste.empfangen => (t.aufrListeEmpfangen, t.aufrListeEmpfangenText),
  Aufraeumliste.unscharf => (t.aufrListeUnscharf, t.aufrListeUnscharfText),
  Aufraeumliste.grosseVideos => (
    t.aufrListeGrosseVideos,
    t.aufrListeGrosseVideosText,
  ),
  Aufraeumliste.monat => (t.aufrListeMonat, t.aufrListeMonatText),
};

IconData _symbol(Aufraeumliste l) => switch (l) {
  Aufraeumliste.bildschirmfotos => Icons.screenshot_outlined,
  Aufraeumliste.empfangen => Icons.forward_to_inbox_outlined,
  Aufraeumliste.unscharf => Icons.blur_on_outlined,
  Aufraeumliste.grosseVideos => Icons.video_file_outlined,
  Aufraeumliste.monat => Icons.calendar_month_outlined,
};

class _AufraeumenScreenState extends State<AufraeumenScreen> {
  late Future<
    (Map<Aufraeumliste, ({int anzahl, int bytes})>, List<Aufraeummonat>)
  >
  _stand = _lade();

  Future<(Map<Aufraeumliste, ({int anzahl, int bytes})>, List<Aufraeummonat>)>
  _lade() async => (
    await widget.library.db.aufraeumzahlen(),
    await widget.library.db.aufraeummonate(),
  );

  Future<void> _oeffne(Aufraeumliste liste, {int? jahr, int? monat}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AufraeumDurchsichtScreen(
          library: widget.library,
          liste: liste,
          jahr: jahr,
          monat: monat,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _stand = _lade();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    return Scaffold(
      appBar: AppBar(title: Text(t.aufrTitel)),
      body: FutureBuilder(
        future: _stand,
        builder: (context, snap) {
          final stand = snap.data;
          if (stand == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (zahlen, monate) = stand;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(t.aufrText),
              const SizedBox(height: AppSpacing.md),
              for (final l in Aufraeumliste.values)
                if (l != Aufraeumliste.monat)
                  Card(
                    child: ListTile(
                      leading: Icon(_symbol(l)),
                      title: Text(aufraeumlisteTexte(t, l).$1),
                      subtitle: Text(
                        '${aufraeumlisteTexte(t, l).$2}\n'
                        '${t.aufrAnzahl(zahlen[l]!.anzahl, groessentext(zahlen[l]!.bytes))}',
                      ),
                      isThreeLine: true,
                      enabled: zahlen[l]!.anzahl > 0,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _oeffne(l),
                    ),
                  ),
              const SizedBox(height: AppSpacing.md),
              Text(
                t.aufrListeMonat,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(t.aufrListeMonatText),
              Card(
                child: Column(
                  children: [
                    if (monate.isEmpty) ListTile(title: Text(t.aufrNichts)),
                    for (final m in monate)
                      ListTile(
                        leading: Icon(_symbol(Aufraeumliste.monat)),
                        title: Text(
                          DateFormat.yMMMM(
                            sprache,
                          ).format(DateTime(m.jahr, m.monat)),
                        ),
                        trailing: Text('${m.anzahl}'),
                        onTap: () => _oeffne(
                          Aufraeumliste.monat,
                          jahr: m.jahr,
                          monat: m.monat,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Eine Liste durchsehen: ein Foto nach dem anderen, per Taste, Knopf oder
/// Wischen. Siehe [Aufraeumdurchgang] – der Papierkorb füllt sich erst nach
/// der Rückfrage am Ende.
class AufraeumDurchsichtScreen extends StatefulWidget {
  const AufraeumDurchsichtScreen({
    super.key,
    required this.library,
    required this.liste,
    this.jahr,
    this.monat,
  });

  final LibraryState library;
  final Aufraeumliste liste;
  final int? jahr;
  final int? monat;

  @override
  State<AufraeumDurchsichtScreen> createState() =>
      _AufraeumDurchsichtScreenState();
}

class _AufraeumDurchsichtScreenState extends State<AufraeumDurchsichtScreen> {
  Aufraeumdurchgang? _durchgang;
  bool _beschaeftigt = false;
  final _fokus = FocusNode();

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void dispose() {
    _fokus.dispose();
    super.dispose();
  }

  Future<void> _lade() async {
    final db = widget.library.db;
    final posten = await db.aufraeumliste(
      widget.liste,
      jahr: widget.jahr,
      monat: widget.monat,
    );
    if (!mounted) return;
    setState(() => _durchgang = Aufraeumdurchgang(db, widget.liste, posten));
  }

  Future<void> _schritt(Future<void> Function(Aufraeumdurchgang d) was) async {
    final d = _durchgang;
    if (d == null || _beschaeftigt || d.abgeschlossen) return;
    setState(() => _beschaeftigt = true);
    try {
      await was(d);
    } finally {
      if (mounted) setState(() => _beschaeftigt = false);
    }
  }

  void _entscheide(Aufraeumentscheid e) => _schritt((d) => d.entscheide(e));

  void _rueckgaengig() => _schritt((d) => d.rueckgaengig());

  KeyEventResult _taste(FocusNode _, KeyEvent ereignis) {
    if (ereignis is! KeyDownEvent && ereignis is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final taste = ereignis.logicalKey;
    final mitBefehl =
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed;
    if (taste == LogicalKeyboardKey.keyZ) {
      _rueckgaengig();
      return KeyEventResult.handled;
    }
    if (mitBefehl) return KeyEventResult.ignored;
    final e = switch (taste) {
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.keyB => Aufraeumentscheid.behalten,
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.keyA => Aufraeumentscheid.archiv,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.delete ||
      LogicalKeyboardKey.backspace => Aufraeumentscheid.papierkorb,
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.space => Aufraeumentscheid.spaeter,
      _ => null,
    };
    if (e == null) return KeyEventResult.ignored;
    _entscheide(e);
    return KeyEventResult.handled;
  }

  void _wisch(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (v.distance < 400) return;
    if (v.dy.abs() > v.dx.abs()) {
      if (v.dy < 0) _entscheide(Aufraeumentscheid.archiv);
      return;
    }
    _entscheide(
      v.dx > 0 ? Aufraeumentscheid.behalten : Aufraeumentscheid.papierkorb,
    );
  }

  /// Fragt, ob die vorgemerkten Aufnahmen in den Papierkorb sollen, und
  /// legt sie hinein. `false`, wenn weiter durchgesehen werden soll.
  Future<bool> _abschliessen({bool verlassen = false}) async {
    final d = _durchgang;
    if (d == null || d.abgeschlossen) return true;
    final t = AppTexte.of(context);
    final vorgemerkt = d.vorgemerkt.length;
    if (vorgemerkt == 0) return true;
    final wahl = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.aufrVorgemerkt),
        content: Text(
          t.aufrPapierkorbFrage(vorgemerkt, groessentext(d.freiwerdendeBytes)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.aufrWeiter),
          ),
          if (verlassen)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(t.aufrVerwerfen),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.aufrInDenPapierkorb),
          ),
        ],
      ),
    );
    if (wahl == null) return false;
    if (!wahl) return true;
    final db = widget.library.db;
    final ids = await d.abschliessen();
    if (mounted) setState(() {});
    melde.hinweis(
      t.aufrInPapierkorbGelegt(ids.length),
      aktion: (
        beschriftung: t.allgRueckgaengig,
        beiDruck: () => db.fuehreAus(AusDemPapierkorb(ids)),
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final d = _durchgang;
    final (titel, _) = aufraeumlisteTexte(t, widget.liste);
    return PopScope(
      canPop: d == null || d.abgeschlossen || d.vorgemerkt.isEmpty,
      onPopInvokedWithResult: (weg, _) async {
        if (weg) return;
        final navigator = Navigator.of(context);
        // Verworfen oder erledigt: Jetzt darf die Seite gehen. `pop` fragt
        // [PopScope] nicht noch einmal.
        if (await _abschliessen(verlassen: true) && navigator.mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.jahr != null && widget.monat != null
                ? DateFormat.yMMMM(
                    Localizations.localeOf(context).toString(),
                  ).format(DateTime(widget.jahr!, widget.monat!))
                : titel,
          ),
          actions: [
            if (d != null && !d.amEnde)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text(t.aufrPosition(d.position + 1, d.posten.length)),
                ),
              ),
            IconButton(
              tooltip: t.allgRueckgaengig,
              onPressed: d == null || d.position == 0 || d.abgeschlossen
                  ? null
                  : _rueckgaengig,
              icon: const Icon(Icons.undo),
            ),
          ],
        ),
        body: d == null
            ? const Center(child: CircularProgressIndicator())
            : Focus(
                focusNode: _fokus,
                autofocus: true,
                onKeyEvent: _taste,
                child: d.amEnde ? _bilanz(t, d) : _aktuell(t, d),
              ),
      ),
    );
  }

  Widget _aktuell(AppTexte t, Aufraeumdurchgang d) {
    final a = d.aktuell!;
    final paths = widget.library.paths;
    final vorschau = Rasterzeile.aus(a);
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onPanEnd: _wisch,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                key: ValueKey(a.id),
                child: a.type == 'VIDEO'
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: AssetThumbnailTile(
                              asset: vorschau,
                              paths: paths,
                              onTap: () {},
                            ),
                          ),
                          const Icon(Icons.play_circle_outline, size: 64),
                        ],
                      )
                    : bibliotheksbild(
                        paths,
                        displayRelativePath(a),
                        fit: BoxFit.contain,
                        cacheWidth: 1600,
                        errorBuilder: (_, _, _) => AssetThumbnailTile(
                          asset: vorschau,
                          paths: paths,
                          onTap: () {},
                        ),
                      ),
              ),
            ),
          ),
        ),
        Text(
          '${a.originalFileName} · ${groessentext(a.fileSizeBytes)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: _beschaeftigt
                  ? null
                  : () => _entscheide(Aufraeumentscheid.papierkorb),
              icon: const Icon(Icons.delete_outline),
              label: Text(t.aufrPapierkorb),
            ),
            OutlinedButton.icon(
              onPressed: _beschaeftigt
                  ? null
                  : () => _entscheide(Aufraeumentscheid.spaeter),
              icon: const Icon(Icons.skip_next_outlined),
              label: Text(t.aufrSpaeter),
            ),
            FilledButton.tonalIcon(
              onPressed: _beschaeftigt
                  ? null
                  : () => _entscheide(Aufraeumentscheid.archiv),
              icon: const Icon(Icons.archive_outlined),
              label: Text(t.aufrArchiv),
            ),
            FilledButton.icon(
              onPressed: _beschaeftigt
                  ? null
                  : () => _entscheide(Aufraeumentscheid.behalten),
              icon: const Icon(Icons.check),
              label: Text(t.aufrBehalten),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (d.vorgemerkt.isNotEmpty)
          Text(
            '${t.aufrVorgemerkt}: ${d.vorgemerkt.length} · '
            '${groessentext(d.freiwerdendeBytes)}',
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            t.aufrTasten,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _bilanz(AppTexte t, Aufraeumdurchgang d) {
    final bytes = d.freiwerdendeBytes;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                d.posten.isEmpty ? t.aufrNichts : t.aufrFertigTitel,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (d.posten.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  t.aufrBilanz(
                    d.anzahl(Aufraeumentscheid.behalten),
                    d.anzahl(Aufraeumentscheid.archiv),
                    d.anzahl(Aufraeumentscheid.papierkorb),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                if (!d.abgeschlossen && d.vorgemerkt.isNotEmpty) ...[
                  Text(
                    '${t.aufrVorgemerkt}: ${d.vorgemerkt.length} · '
                    '${groessentext(bytes)}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    onPressed: _abschliessen,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(t.aufrInDenPapierkorb),
                  ),
                ] else
                  Text(
                    bytes > 0
                        ? t.aufrGewonnen(groessentext(bytes))
                        : t.aufrNichtsGewonnen,
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
