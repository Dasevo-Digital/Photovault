import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:kern/berechne.dart';
import 'package:kern/db/database.dart';
import '../l10n/app_localizations.dart';
import '../services/google_zeitachse.dart';
import '../services/gpx.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../services/meldungsdienst.dart';

/// Fotos aus einer GPX-Spur verorten.
///
/// Der zweite – und größere – Nutzen des GPX-Einlesens: An der echten
/// Bibliothek tragen nur 1092 von 7988 Aufnahmen eine Koordinate. Alles
/// andere ist für Karte, Globus, Reiseerkennung und Länderzähler
/// unsichtbar. Eine Aufzeichnung vom Handy oder vom Wanderlogger holt
/// einen Teil davon zurück.
class GpxVerortungScreen extends StatefulWidget {
  final LibraryState library;
  const GpxVerortungScreen({super.key, required this.library});

  @override
  State<GpxVerortungScreen> createState() => _GpxVerortungScreenState();
}

class _GpxVerortungScreenState extends State<GpxVerortungScreen> {
  Zeitspur? _spur;

  /// Aufnahmen ohne Koordinate – die einzigen, um die es hier geht.
  List<({String id, DateTime zeit})> _kandidaten = const [];

  Duration _versatz = Duration.zero;
  String? _fehler;
  bool _arbeitet = false;

  int get _treffer => _spur == null
      ? 0
      : verorteAusSpur(_spur!, _kandidaten, versatz: _versatz).length;

  Future<void> _waehlen() async {
    final t = AppTexte.of(context);
    final wahl = await FilePicker.pickFile(
      dialogTitle: t.gpxDateiWaehlen,
      type: FileType.custom,
      // Auch die Zeitachse aus Google Maps (#603) – als JSON exportiert.
      allowedExtensions: const ['gpx', 'json'],
    );
    final pfad = wahl?.path;
    if (pfad == null || !mounted) return;

    setState(() {
      _arbeitet = true;
      _fehler = null;
    });
    final alle = await widget.library.db.aufnahmenOhneKoordinate();
    final Verortungsvorschlag vorschlag;
    try {
      // Lesen, Zerlegen und die Suche nach dem Versatz abseits der
      // Oberfläche – und das Isolat bekommt den Pfad, nicht den Inhalt:
      // Eine Records.json hat hunderte MB, schon das Dekodieren des Texts
      // fror die App ein, und der Text wurde dann noch ins Isolat kopiert
      // (#617).
      vorschlag = await berechne(_vorschlagAusDatei, (
        pfad: pfad,
        fotozeiten: _zeitenVon(alle),
      ));
    } on Object catch (f) {
      // Auch was nicht als GpxFehler ankommt – etwa ein Isolat, dem der
      // Speicher ausging: sonst blieben Kreisel und Knopf stehen.
      if (!mounted) return;
      setState(() {
        _arbeitet = false;
        _spur = null;
        _fehler = gpxFehlertext(
          t,
          f is GpxFehler ? f : const GpxFehler(GpxAbbruch.unlesbar),
        );
      });
      return;
    }
    if (!mounted) return;
    _uebernimm(vorschlag, alle);
  }

  /// Eine Spur, die schon in der Bibliothek liegt – vor allem die Strecke,
  /// die das Handy für eine Kamera ohne GPS aufgezeichnet hat (#611).
  Future<void> _ausBibliothek() async {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    final db = widget.library.db;
    final spuren = [
      for (final s in await db.alleSpuren())
        if (s.von != null) s,
    ]..sort((a, b) => b.von!.compareTo(a.von!));
    if (!mounted) return;
    if (spuren.isEmpty) {
      setState(() {
        _spur = null;
        _fehler = t.gpxKeineSpuren;
      });
      return;
    }
    final datum = DateFormat.yMMMd(sprache).add_Hm();
    final km = NumberFormat.decimalPatternDigits(
      locale: sprache,
      decimalDigits: 1,
    );
    final wahl = await showDialog<SpurenData>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(t.gpxAusBibliothek),
        children: [
          for (final s in spuren)
            ListTile(
              leading: Icon(
                s.quelle == 'handy'
                    ? Icons.smartphone_outlined
                    : Icons.route_outlined,
              ),
              title: Text(s.name),
              subtitle: Text(
                '${datum.format(s.von!.toLocal())} · '
                '${km.format(s.laengeKm)} km',
              ),
              onTap: () => Navigator.pop(context, s),
            ),
        ],
      ),
    );
    if (wahl == null || !mounted) return;
    setState(() {
      _arbeitet = true;
      _fehler = null;
    });
    final spur = Zeitspur.aus(spurAusPunkten(await db.punkteDerSpur(wahl.id)));
    if (!mounted) return;
    if (spur.isEmpty) {
      setState(() {
        _arbeitet = false;
        _spur = null;
        _fehler = t.gpxFehlerOhneZeit;
      });
      return;
    }
    final alle = await db.aufnahmenOhneKoordinate();
    // Die Suche nach dem Versatz auch hier abseits der Oberfläche (#617).
    final vorschlag = await berechne(_vorschlagAusSpur, (
      spur: spur,
      fotozeiten: _zeitenVon(alle),
    ));
    if (!mounted) return;
    _uebernimm(vorschlag, alle);
  }

  /// Übernimmt, was [schlageVerortungVor] im Isolat gefunden hat. Die
  /// Kandidaten kommen als Stellen in [alle] zurück – hinüber gingen nur
  /// die Zeiten, keine Datenbankzeilen.
  void _uebernimm(
    Verortungsvorschlag vorschlag,
    List<({String id, DateTime zeit})> alle,
  ) {
    setState(() {
      _spur = vorschlag.spur;
      _kandidaten = [for (final i in vorschlag.kandidaten) alle[i]];
      _versatz = vorschlag.versatz;
      _arbeitet = false;
    });
  }

  Future<void> _verorten() async {
    final spur = _spur;
    if (spur == null) return;
    final t = AppTexte.of(context);
    final geo = widget.library.geocoder;
    final verortungen = verorteAusSpur(spur, _kandidaten, versatz: _versatz);
    setState(() => _arbeitet = true);

    await widget.library.db.fuehreAus(
      OrteAusSpurSetzen([
        for (final v in verortungen)
          // Einmal nachschlagen und nicht dreimal: Die Suche geht über
          // hunderttausend Städte, und drei gleiche Anfragen je Foto wären
          // bei tausend Fotos dreitausend Durchgänge zu viel.
          if (geo?.lookup(v.breite, v.laenge) case final ort?)
            (
              assetId: v.assetId,
              breite: v.breite,
              laenge: v.laenge,
              // Die Namen gleich mit – sonst stünden hinterher Punkte auf
              // der Karte, aber keine Länder im Reisezähler.
              land: ort.country,
              region: ort.state,
              ort: ort.city,
            )
          else
            (
              assetId: v.assetId,
              breite: v.breite,
              laenge: v.laenge,
              land: null,
              region: null,
              ort: null,
            ),
      ]),
    );
    if (!mounted) return;
    setState(() {
      _arbeitet = false;
      // Die verorteten Aufnahmen sind keine Kandidaten mehr – sonst
      // stünde nach dem Verorten dieselbe Zahl noch einmal da.
      final erledigt = {for (final v in verortungen) v.assetId};
      _kandidaten = [
        for (final a in _kandidaten)
          if (!erledigt.contains(a.id)) a,
      ];
    });
    melde.erfolg(t.gpxFertig(verortungen.length));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final datum = DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).add_Hm();
    final spur = _spur;

    return Scaffold(
      appBar: AppBar(title: Text(t.gpxTitel)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(t.gpxErklaerung),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.tonalIcon(
                onPressed: _arbeitet ? null : _waehlen,
                icon: const Icon(Icons.route_outlined),
                label: Text(t.gpxDateiWaehlen),
              ),
              // Die Strecken vom Handy (#611) und früher eingelesene
              // GPX-Spuren – ohne die Datei noch einmal zu suchen.
              OutlinedButton.icon(
                onPressed: _arbeitet ? null : _ausBibliothek,
                icon: const Icon(Icons.smartphone_outlined),
                label: Text(t.gpxAusBibliothek),
              ),
            ],
          ),
          if (_fehler != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(_fehler!, style: TextStyle(color: farben.error)),
          ],
          if (spur != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              t.gpxSpur(
                spur.length,
                datum.format(spur.first.zeit.toLocal()),
                datum.format(spur.last.zeit.toLocal()),
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(t.gpxVersatz, style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                IconButton(
                  tooltip: '−30',
                  icon: const Icon(Icons.remove),
                  onPressed: () =>
                      setState(() => _versatz -= const Duration(minutes: 30)),
                ),
                SizedBox(
                  width: 90,
                  child: Text(
                    _versatzText(_versatz),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '+30',
                  icon: const Icon(Icons.add),
                  onPressed: () =>
                      setState(() => _versatz += const Duration(minutes: 30)),
                ),
              ],
            ),
            Text(
              t.gpxVersatzHinweis,
              style: TextStyle(fontSize: 12, color: farben.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_kandidaten.isEmpty)
              Text(
                t.gpxKeineKandidaten,
                style: TextStyle(color: farben.onSurfaceVariant),
              )
            else ...[
              Text(
                t.gpxTreffer(_treffer),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _arbeitet || _treffer == 0 ? null : _verorten,
                child: Text(t.gpxVerorten),
              ),
            ],
          ],
          if (_arbeitet) ...[
            const SizedBox(height: AppSpacing.xl),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}

/// Die Aufnahmezeiten als Zahlen (Mikrosekunden seit 1970) – so, wie sie
/// ins Isolat gehen.
Int64List _zeitenVon(List<({String id, DateTime zeit})> aufnahmen) =>
    Int64List.fromList([
      for (final a in aufnahmen) a.zeit.microsecondsSinceEpoch,
    ]);

/// Für [berechne]: die Datei lesen und gleich den Versatz suchen – in
/// einem Isolat, damit die Spur nicht noch einmal hinüber muss.
Future<Verortungsvorschlag> _vorschlagAusDatei(
  ({String pfad, Int64List fotozeiten}) auftrag,
) async =>
    schlageVerortungVor(await liesSpurdatei(auftrag.pfad), auftrag.fotozeiten);

/// Für [berechne]: der Versatz zu einer Spur aus der Bibliothek.
Verortungsvorschlag _vorschlagAusSpur(
  ({Zeitspur spur, Int64List fotozeiten}) auftrag,
) => schlageVerortungVor(auftrag.spur, auftrag.fotozeiten);

/// „+2:00" statt „7200000000" – und mit Vorzeichen, weil es hier auf die
/// Richtung ankommt.
String _versatzText(Duration d) {
  final zeichen = d.isNegative ? '−' : '+';
  final gesamt = d.abs();
  final stunden = gesamt.inHours;
  final minuten = gesamt.inMinutes % 60;
  return '$zeichen$stunden:${minuten.toString().padLeft(2, '0')}';
}
