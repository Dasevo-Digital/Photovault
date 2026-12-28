import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/aufraeumen.dart';
import 'package:kern/services/groessentext.dart';

import '../bilder.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';

/// Aufräumen wie am Rechner und im Browser (#723): dieselben Listen aus
/// dem Kern, auf der Kopie der Bibliothek gerechnet, und dieselben Befehle.
/// Was hier behalten wird, bietet auch der Rechner nicht mehr an.
class Aufraeumen extends StatefulWidget {
  const Aufraeumen({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<Aufraeumen> createState() => _AufraeumenState();
}

String _titel(AppTexte t, Aufraeumliste l) => switch (l) {
  Aufraeumliste.bildschirmfotos => t.aufrListeBildschirmfotos,
  Aufraeumliste.empfangen => t.aufrListeEmpfangen,
  Aufraeumliste.unscharf => t.aufrListeUnscharf,
  Aufraeumliste.grosseVideos => t.aufrListeGrosseVideos,
  Aufraeumliste.monat => t.aufrListeMonat,
};

class _AufraeumenState extends State<Aufraeumen> {
  late Future<
    (Map<Aufraeumliste, ({int anzahl, int bytes})>, List<Aufraeummonat>)
  >
  _stand = _lade();

  Future<(Map<Aufraeumliste, ({int anzahl, int bytes})>, List<Aufraeummonat>)>
  _lade() async => (
    await widget.sitzung.db.aufraeumzahlen(),
    await widget.sitzung.db.aufraeummonate(),
  );

  Future<void> _oeffne(Aufraeumliste l, {int? jahr, int? monat}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AufraeumDurchsicht(
          sitzung: widget.sitzung,
          liste: l,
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
    return FutureBuilder(
      future: _stand,
      builder: (context, snap) {
        final stand = snap.data;
        if (stand == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final (zahlen, monate) = stand;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.aufrText),
            const SizedBox(height: 12),
            for (final l in Aufraeumliste.values)
              if (l != Aufraeumliste.monat)
                Card(
                  child: ListTile(
                    title: Text(_titel(t, l)),
                    subtitle: Text(
                      t.aufrAnzahl(
                        zahlen[l]!.anzahl,
                        groessentext(zahlen[l]!.bytes),
                      ),
                    ),
                    enabled: zahlen[l]!.anzahl > 0,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _oeffne(l),
                  ),
                ),
            const SizedBox(height: 12),
            Text(
              t.aufrListeMonat,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (monate.isEmpty) ListTile(title: Text(t.aufrNichts)),
            for (final m in monate)
              ListTile(
                title: Text(
                  DateFormat.yMMMM(sprache).format(DateTime(m.jahr, m.monat)),
                ),
                trailing: Text('${m.anzahl}'),
                onTap: () =>
                    _oeffne(Aufraeumliste.monat, jahr: m.jahr, monat: m.monat),
              ),
          ],
        );
      },
    );
  }
}

/// Eine Liste durchsehen, ein Foto nach dem anderen: wischen oder tippen.
/// Siehe [Aufraeumdurchgang] – der Papierkorb füllt sich erst nach der
/// Rückfrage.
class AufraeumDurchsicht extends StatefulWidget {
  const AufraeumDurchsicht({
    super.key,
    required this.sitzung,
    required this.liste,
    this.jahr,
    this.monat,
  });

  final Sitzung sitzung;
  final Aufraeumliste liste;
  final int? jahr;
  final int? monat;

  @override
  State<AufraeumDurchsicht> createState() => _AufraeumDurchsichtState();
}

class _AufraeumDurchsichtState extends State<AufraeumDurchsicht> {
  Aufraeumdurchgang? _durchgang;
  var _beschaeftigt = false;

  /// Was der Abschluss in den Papierkorb gelegt hat – für „Rückgängig“.
  List<String> _weg = const [];

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    final db = widget.sitzung.db;
    final posten = await db.aufraeumliste(
      widget.liste,
      jahr: widget.jahr,
      monat: widget.monat,
    );
    if (mounted) {
      setState(() => _durchgang = Aufraeumdurchgang(db, widget.liste, posten));
    }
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

  void _wisch(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (v.distance < 300) return;
    if (v.dy.abs() > v.dx.abs()) {
      if (v.dy < 0) _entscheide(Aufraeumentscheid.archiv);
      return;
    }
    _entscheide(
      v.dx > 0 ? Aufraeumentscheid.behalten : Aufraeumentscheid.papierkorb,
    );
  }

  /// Wie am Rechner: `false`, wenn weiter durchgesehen werden soll.
  Future<bool> _abschliessen({bool verlassen = false}) async {
    final d = _durchgang;
    if (d == null || d.abgeschlossen || d.vorgemerkt.isEmpty) return true;
    final t = AppTexte.of(context);
    final wahl = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.aufrVorgemerkt),
        content: Text(
          t.aufrPapierkorbFrage(
            d.vorgemerkt.length,
            groessentext(d.freiwerdendeBytes),
          ),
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
    if (wahl) {
      final ids = await d.abschliessen();
      if (mounted) setState(() => _weg = ids);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final d = _durchgang;
    final titel = widget.jahr != null && widget.monat != null
        ? DateFormat.yMMMM(
            Localizations.localeOf(context).toString(),
          ).format(DateTime(widget.jahr!, widget.monat!))
        : _titel(t, widget.liste);
    return PopScope(
      canPop: d == null || d.abgeschlossen || d.vorgemerkt.isEmpty,
      onPopInvokedWithResult: (weg, _) async {
        if (weg) return;
        final navigator = Navigator.of(context);
        if (await _abschliessen(verlassen: true) && navigator.mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titel),
          actions: [
            IconButton(
              tooltip: t.aufrRueckgaengig,
              onPressed: d == null || d.position == 0 || d.abgeschlossen
                  ? null
                  : () => _schritt((d) => d.rueckgaengig()),
              icon: const Icon(Icons.undo),
            ),
          ],
        ),
        body: d == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(child: d.amEnde ? _bilanz(t, d) : _aktuell(t, d)),
      ),
    );
  }

  Widget _aktuell(AppTexte t, Aufraeumdurchgang d) {
    final a = d.aktuell!;
    final paths = widget.sitzung.paths;
    final miniatur = Miniatur(
      paths: paths,
      relativ: a.thumbnailRelativePath,
      zeile: Rasterzeile.aus(a),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(t.aufrPosition(d.position + 1, d.posten.length)),
        ),
        Expanded(
          child: GestureDetector(
            onPanEnd: _wisch,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                key: ValueKey(a.id),
                child: a.type == 'VIDEO'
                    ? AspectRatio(aspectRatio: 1, child: miniatur)
                    : Image(
                        image: bildquelleVomServer(paths, a).ansicht,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => miniatur,
                      ),
              ),
            ),
          ),
        ),
        Text(
          '${a.originalFileName} · ${groessentext(a.fileSizeBytes)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (d.vorgemerkt.isNotEmpty)
          Text(
            '${t.aufrVorgemerkt}: ${d.vorgemerkt.length} · '
            '${groessentext(d.freiwerdendeBytes)}',
          ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonal(
                onPressed: _beschaeftigt
                    ? null
                    : () => _entscheide(Aufraeumentscheid.papierkorb),
                child: Text(t.aufrPapierkorb),
              ),
              OutlinedButton(
                onPressed: _beschaeftigt
                    ? null
                    : () => _entscheide(Aufraeumentscheid.spaeter),
                child: Text(t.aufrSpaeter),
              ),
              FilledButton.tonal(
                onPressed: _beschaeftigt
                    ? null
                    : () => _entscheide(Aufraeumentscheid.archiv),
                child: Text(t.aufrArchiv),
              ),
              FilledButton(
                onPressed: _beschaeftigt
                    ? null
                    : () => _entscheide(Aufraeumentscheid.behalten),
                child: Text(t.aufrBehalten),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            t.aufrWischen,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _bilanz(AppTexte t, Aufraeumdurchgang d) {
    final bytes = d.freiwerdendeBytes;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              d.posten.isEmpty ? t.aufrNichts : t.aufrFertigTitel,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (d.posten.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                t.aufrBilanz(
                  d.anzahl(Aufraeumentscheid.behalten),
                  d.anzahl(Aufraeumentscheid.archiv),
                  d.anzahl(Aufraeumentscheid.papierkorb),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              if (!d.abgeschlossen && d.vorgemerkt.isNotEmpty)
                FilledButton(
                  onPressed: _abschliessen,
                  child: Text(t.aufrInDenPapierkorb),
                )
              else ...[
                Text(
                  bytes > 0 && _weg.isNotEmpty
                      ? t.aufrGewonnen(groessentext(bytes))
                      : t.aufrNichtsGewonnen,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (_weg.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final ids = _weg;
                      setState(() => _weg = const []);
                      await widget.sitzung.db.fuehreAus(AusDemPapierkorb(ids));
                    },
                    child: Text(t.aufrRueckgaengig),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
