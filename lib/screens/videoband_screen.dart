import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/textstellen.dart';
import 'package:kern/services/videoformate.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../services/datierungstext.dart';
import '../services/importfehler.dart';
import '../services/meldungsdienst.dart';
import '../services/native_image_converter.dart';
import '../services/videoband.dart';
import '../services/videoband_ablage.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/datierungs_dialog.dart';
import '../widgets/einfuegbares_menue.dart';

/// **Arbeitsbereich für digitalisierte Videobänder (#762)** – nach dem
/// Muster des Scan-Arbeitsbereichs: Band wählen, Szenen vorschlagen
/// lassen, prüfen, teilen, zusammenlegen, datieren, und erst dann anlegen.
/// Die Datei des Bandes bleibt unangetastet (siehe `videoband.dart` und
/// `videoband_ablage.dart`).
class VideobandScreen extends StatefulWidget {
  const VideobandScreen({super.key, required this.library, this.plan});

  final LibraryState library;

  /// Ein schon analysiertes Band – für Prüfstände, die die Ansicht ohne
  /// Dateiauswahl zeigen.
  @visibleForTesting
  final Szenenplan? plan;

  @override
  State<VideobandScreen> createState() => _VideobandScreenState();
}

class _VideobandScreenState extends State<VideobandScreen> {
  final _beschreibung = TextEditingController();
  Szenenplan? _plan;
  bool _beschaeftigt = false;
  bool _ablegend = false;
  double? _fortschritt;
  String? _schritt;
  bool _abbruch = false;
  bool _einblendung = true;
  Empfindlichkeit _empfindlichkeit = Empfindlichkeit.mittel;
  AufnahmeDatierung? _vorgabe;
  Bandablage _ablage = Bandablage.archiv;

  /// Zählt jede neue Analyse: Miniaturen und Einblendungen einer älteren
  /// laufen ins Leere, statt in den neuen Plan zu schreiben.
  int _lauf = 0;

  bool get _ocr => widget.library.ocrAvailable;

  @override
  void initState() {
    super.initState();
    _plan = widget.plan;
  }

  @override
  void dispose() {
    _abbruch = true;
    _beschreibung.dispose();
    super.dispose();
  }

  Future<void> _waehlen() async {
    final t = AppTexte.of(context);
    final wahl = await FilePicker.pickFile(
      dialogTitle: t.videobandWaehlen,
      type: FileType.custom,
      allowedExtensions: [for (final e in videoEndungen) e.substring(1)],
    );
    final pfad = wahl?.path;
    if (pfad == null || !mounted) return;
    await _analysieren(pfad);
  }

  Future<void> _analysieren(String pfad, {bool bildinhalt = false}) async {
    final t = AppTexte.of(context);
    final lauf = ++_lauf;
    final dv = _plan?.analyse.pfad == pfad ? _plan?.analyse.dv : null;
    setState(() {
      _beschaeftigt = true;
      _abbruch = false;
      _fortschritt = null;
      _schritt = t.videobandLesen;
    });
    try {
      final analyse = await analysiereBand(
        pfad,
        bildinhalt: bildinhalt,
        empfindlichkeit: _empfindlichkeit,
        dv: dv,
        fortschritt: (a) {
          if (mounted && lauf == _lauf) setState(() => _fortschritt = a);
        },
        abgebrochen: () => _abbruch || !mounted || lauf != _lauf,
      );
      if (!mounted || lauf != _lauf) return;
      setState(() => _plan = Szenenplan(analyse));
      await _vorschauenLaden(lauf);
      if (_einblendung && _ocr) await _einblendungenLesen(lauf);
    } on BandAbgebrochen {
      // Abgebrochen oder überholt – nichts zu melden.
    } catch (e) {
      if (mounted) melde.fehler(t.videobandFehler(_fehlertext(t, e)));
    } finally {
      if (mounted && lauf == _lauf) {
        setState(() {
          _beschaeftigt = false;
          // Ein Abbruch galt diesem Lauf, nicht den Miniaturen danach.
          _abbruch = false;
          _schritt = null;
          _fortschritt = null;
        });
      }
    }
  }

  String _fehlertext(AppTexte t, Object e) => switch (e) {
    BandNichtAbgelegt(:final grund) => importFehlertext(t, grund),
    _ => importFehlertext(t, e),
  };

  Standbild _standbild({int kante = 320, bool hoheQualitaet = false}) {
    final a = _plan!.analyse;
    return standbilderVon(
      a.pfad,
      a.dauer,
      kante: kante,
      hoheQualitaet: hoheQualitaet,
    );
  }

  Future<void> _vorschauenLaden(int lauf) async {
    final plan = _plan;
    if (plan == null) return;
    final bild = _standbild();
    for (final s in List.of(plan.szenen)) {
      if (!mounted || lauf != _lauf || _abbruch) return;
      if (s.vorschau != null || !plan.szenen.contains(s)) continue;
      final jpeg = await bild(s.vorschaustelle);
      if (jpeg != null && mounted && lauf == _lauf) {
        setState(() => s.vorschau = jpeg);
      }
    }
  }

  Future<void> _einblendungenLesen(int lauf) async {
    final plan = _plan;
    if (plan == null) return;
    final t = AppTexte.of(context);
    final offen = [
      for (final s in plan.szenen)
        if (s.bandzeit == null && s.datierung == null) s,
    ];
    if (offen.isEmpty) return;
    setState(() {
      _schritt = t.videobandEinblendungLaeuft;
      _fortschritt = 0;
    });
    final bild = _standbild(kante: 1280, hoheQualitaet: true);
    for (var i = 0; i < offen.length; i++) {
      if (!mounted || lauf != _lauf || _abbruch) return;
      final s = offen[i];
      final datum = await leseEinblendung(bild, _text, s.start, s.ende);
      if (!mounted || lauf != _lauf) return;
      setState(() {
        if (datum != null && s.datierung == null) {
          s.datierung = AufnahmeDatierung.tag(
            datum,
            quelle: Datierungsquelle.beschriftung,
          );
          s.ausEinblendung = true;
        }
        _fortschritt = (i + 1) / offen.length;
      });
    }
  }

  /// Der Text in einem Standbild – über Apples Vision unter macOS, sonst
  /// über das Modell der Texterkennung. Scheitert sie, bleibt die Szene
  /// eben ohne gelesenes Datum.
  Future<String?> _text(Uint8List jpeg) async {
    try {
      if (Platform.isMacOS) {
        final temp = await Directory.systemTemp.createTemp('pv_einblendung_');
        try {
          final datei = File(p.join(temp.path, 'bild.jpg'));
          await datei.writeAsBytes(jpeg, flush: true);
          final stellen = await NativeImageConverter.recognizeText(datei);
          return stellen == null ? null : textAusStellen(stellen);
        } finally {
          try {
            await temp.delete(recursive: true);
          } catch (_) {}
        }
      }
      final bild = img.decodeImage(jpeg);
      if (bild == null) return null;
      return await widget.library.ocrHalter.mit((m) => m.erkenneText(bild));
    } catch (_) {
      return null;
    }
  }

  Future<void> _neuSuchen({bool bildinhalt = false}) async {
    final plan = _plan;
    if (plan == null) return;
    await _analysieren(
      plan.analyse.pfad,
      bildinhalt: bildinhalt || plan.analyse.quelle == Szenenquelle.bildinhalt,
    );
  }

  Future<void> _datieren(Bandszene s) async {
    final d = await frageDatierungFuer(
      context,
      bisher: s.datierung,
      vorgabe: s.bandzeit ?? DateTime.now(),
    );
    if (d == null || !mounted) return;
    setState(() {
      s.datierung = d;
      s.ausEinblendung = false;
    });
  }

  Future<void> _vorgabeWaehlen() async {
    final d = await frageDatierungFuer(
      context,
      bisher: _vorgabe,
      vorgabe: DateTime.now(),
    );
    if (d != null && mounted) setState(() => _vorgabe = d);
  }

  Future<void> _teilen(int i) async {
    final plan = _plan!;
    final s = plan.szenen[i];
    final zeit = await showDialog<double>(
      context: context,
      builder: (_) => _TeilenDialog(
        szene: s,
        aufBild: plan.aufBild,
        standbild: _standbild(),
      ),
    );
    if (zeit == null || !mounted || !plan.kannTeilen(i, zeit)) return;
    setState(() => plan.teile(i, zeit));
    await _vorschauenLaden(_lauf);
  }

  Future<void> _zusammenlegen(int i) async {
    setState(() => _plan!.legeZusammen(i));
    await _vorschauenLaden(_lauf);
  }

  Future<void> _ablegen() async {
    final plan = _plan;
    if (plan == null) return;
    final t = AppTexte.of(context);
    final auswahl = [
      for (final s in plan.szenen)
        if (s.uebernehmen) s,
    ];
    if (auswahl.isEmpty) {
      melde.hinweis(t.videobandKeineSzene);
      return;
    }
    setState(() {
      _beschaeftigt = true;
      _ablegend = true;
      _fortschritt = 0;
      _schritt = t.videobandOffenLassen;
    });
    try {
      final a = plan.analyse;
      final ergebnis = await legeBandAb(
        widget.library,
        bandPfad: a.pfad,
        szenen: [
          for (final s in auswahl)
            Szenenauftrag(
              start: s.start,
              ende: s.ende,
              zeitpunkt: s.bandzeit,
              datierung: s.datierung,
            ),
        ],
        schneide: (start, ende, ziel) => schneideSzene(a, start, ende, ziel),
        ablage: _ablage,
        vorgabe: _vorgabe,
        beschreibung: _beschreibung.text,
        fortschritt: (fertig, gesamt) {
          if (mounted) setState(() => _fortschritt = fertig / gesamt);
        },
      );
      if (!mounted) return;
      melde.erfolg(
        t.videobandFertig(ergebnis.neu, ergebnis.duplikate, ergebnis.fehler),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) melde.fehler(t.videobandFehler(_fehlertext(t, e)));
    } finally {
      if (mounted) {
        setState(() {
          _beschaeftigt = false;
          _ablegend = false;
          _fortschritt = null;
          _schritt = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final plan = _plan;
    final gewaehlt = plan?.szenen.where((s) => s.uebernehmen).length ?? 0;
    return PopScope(
      canPop: !_ablegend,
      child: Scaffold(
        appBar: AppBar(title: Text(t.videobandTitel)),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(t.videobandText),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _beschaeftigt ? null : _waehlen,
                  icon: const Icon(Icons.video_library_outlined),
                  label: Text(t.videobandWaehlen),
                ),
                if (_beschaeftigt && !_ablegend)
                  TextButton(
                    onPressed: () => setState(() => _abbruch = true),
                    child: Text(t.allgAbbrechen),
                  ),
              ],
            ),
            if (_ocr)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.videobandEinblendung),
                subtitle: Text(t.videobandEinblendungText),
                value: _einblendung,
                onChanged: _beschaeftigt
                    ? null
                    : (v) => setState(() => _einblendung = v),
              ),
            if (_beschaeftigt) ...[
              const SizedBox(height: AppSpacing.sm),
              if (_schritt != null) Text(_schritt!),
              const SizedBox(height: AppSpacing.xs),
              LinearProgressIndicator(value: _fortschritt),
            ],
            if (plan == null && !_beschaeftigt) ...[
              const SizedBox(height: AppSpacing.xl),
              Center(child: Text(t.videobandNochKeins)),
            ],
            if (plan != null) ..._planansicht(context, t, plan, gewaehlt),
          ],
        ),
      ),
    );
  }

  List<Widget> _planansicht(
    BuildContext context,
    AppTexte t,
    Szenenplan plan,
    int gewaehlt,
  ) {
    final a = plan.analyse;
    final klein = Theme.of(context).textTheme.bodySmall;
    return [
      const SizedBox(height: AppSpacing.lg),
      Text(p.basename(a.pfad), style: Theme.of(context).textTheme.titleMedium),
      Text(t.videobandSzenen(plan.szenen.length, laufzeit(a.dauer))),
      Text(
        a.quelle == Szenenquelle.bandzeit
            ? t.videobandQuelleBandzeit
            : t.videobandQuelleBild,
        style: klein,
      ),
      Text(
        a.verlustfrei ? t.videobandVerlustfrei : t.videobandNeuKodiert,
        style: klein,
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (a.quelle == Szenenquelle.bandzeit)
            OutlinedButton(
              onPressed: _beschaeftigt
                  ? null
                  : () => _neuSuchen(bildinhalt: true),
              child: Text(t.videobandBildSuchen),
            )
          else ...[
            Text(t.videobandEmpfindlichkeit),
            SegmentedButton<Empfindlichkeit>(
              segments: [
                ButtonSegment(
                  value: Empfindlichkeit.gering,
                  label: Text(t.videobandEmpfindlichkeitGering),
                ),
                ButtonSegment(
                  value: Empfindlichkeit.mittel,
                  label: Text(t.videobandEmpfindlichkeitMittel),
                ),
                ButtonSegment(
                  value: Empfindlichkeit.hoch,
                  label: Text(t.videobandEmpfindlichkeitHoch),
                ),
              ],
              selected: {_empfindlichkeit},
              onSelectionChanged: _beschaeftigt
                  ? null
                  : (w) => setState(() => _empfindlichkeit = w.first),
            ),
            Tooltip(
              message: t.videobandNeuSuchenText,
              child: OutlinedButton(
                onPressed: _beschaeftigt ? null : _neuSuchen,
                child: Text(t.videobandNeuSuchen),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      for (var i = 0; i < plan.szenen.length; i++)
        _SzenenKarte(
          szene: plan.szenen[i],
          nummer: i + 1,
          vorgabe: _vorgabe,
          gesperrt: _beschaeftigt,
          beiAuswahl: (v) => setState(() => plan.szenen[i].uebernehmen = v),
          beiDatum: () => _datieren(plan.szenen[i]),
          beiDatumWeg: () => setState(() {
            plan.szenen[i]
              ..datierung = null
              ..ausEinblendung = false;
          }),
          beiTeilen: () => _teilen(i),
          beiZusammenlegen: i + 1 < plan.szenen.length
              ? () => _zusammenlegen(i)
              : null,
        ),
      const SizedBox(height: AppSpacing.xl),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.date_range_outlined),
        title: Text(t.videobandVorgabe),
        subtitle: Text(
          _vorgabe == null
              ? t.videobandVorgabeKeine
              : datierungstext(
                  _vorgabe!,
                  Localizations.localeOf(context).toString(),
                ),
        ),
        trailing: _vorgabe == null
            ? null
            : IconButton(
                tooltip: t.videobandDatumEntfernen,
                onPressed: () => setState(() => _vorgabe = null),
                icon: const Icon(Icons.close),
              ),
        onTap: _beschaeftigt ? null : _vorgabeWaehlen,
      ),
      TextField(
        controller: _beschreibung,
        contextMenuBuilder: einfuegbaresMenue,
        decoration: InputDecoration(
          labelText: t.scanBeschreibung,
          border: const OutlineInputBorder(),
        ),
        maxLines: 2,
      ),
      const SizedBox(height: AppSpacing.md),
      Text(t.videobandAblage, style: Theme.of(context).textTheme.titleSmall),
      RadioGroup<Bandablage>(
        groupValue: _ablage,
        onChanged: (w) {
          if (w != null && !_beschaeftigt) setState(() => _ablage = w);
        },
        child: Column(
          children: [
            RadioListTile<Bandablage>(
              contentPadding: EdgeInsets.zero,
              value: Bandablage.archiv,
              title: Text(t.videobandAblageArchiv),
              subtitle: Text(t.videobandAblageArchivText),
            ),
            RadioListTile<Bandablage>(
              contentPadding: EdgeInsets.zero,
              value: Bandablage.stapel,
              title: Text(t.videobandAblageStapel),
              subtitle: Text(t.videobandAblageStapelText),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      FilledButton.icon(
        onPressed: _beschaeftigt || gewaehlt == 0 ? null : _ablegen,
        icon: const Icon(Icons.library_add_outlined),
        label: Text(t.videobandAnlegen(gewaehlt)),
      ),
    ];
  }
}

/// „1:02:03“ bzw. „2:03“.
String laufzeit(double sekunden) {
  final s = sekunden.isFinite ? sekunden.round() : 0;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, r = s % 60;
  String zwei(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${zwei(m)}:${zwei(r)}' : '$m:${zwei(r)}';
}

class _SzenenKarte extends StatelessWidget {
  const _SzenenKarte({
    required this.szene,
    required this.nummer,
    required this.vorgabe,
    required this.gesperrt,
    required this.beiAuswahl,
    required this.beiDatum,
    required this.beiDatumWeg,
    required this.beiTeilen,
    required this.beiZusammenlegen,
  });

  final Bandszene szene;
  final int nummer;
  final AufnahmeDatierung? vorgabe;
  final bool gesperrt;
  final ValueChanged<bool> beiAuswahl;
  final VoidCallback beiDatum;
  final VoidCallback beiDatumWeg;
  final VoidCallback beiTeilen;
  final VoidCallback? beiZusammenlegen;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    final klein = Theme.of(context).textTheme.bodySmall;
    final s = szene;
    final (datum, herkunft) = switch (s) {
      Bandszene(datierung: final d?) => (
        datierungstext(d, sprache),
        s.ausEinblendung ? t.videobandAusEinblendung : null,
      ),
      Bandszene(bandzeit: final z?) => (
        DateFormat.yMMMd(sprache).add_Hm().format(z),
        t.videobandAusBand,
      ),
      _ when vorgabe != null => (
        datierungstext(vorgabe!, sprache),
        t.videobandVorgabe,
      ),
      _ => (t.videobandOhneDatum, t.videobandVorgabeGilt),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 160,
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: s.vorschau == null
                    ? const ColoredBox(
                        color: Colors.black12,
                        child: Center(child: Icon(Icons.movie_outlined)),
                      )
                    : Image.memory(s.vorschau!, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.videobandSzene(nummer),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Tooltip(
                        message: t.videobandUebernehmen,
                        child: Checkbox(
                          value: s.uebernehmen,
                          onChanged: gesperrt
                              ? null
                              : (v) => beiAuswahl(v ?? false),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${laufzeit(s.start)} – ${laufzeit(s.ende)} '
                    '(${laufzeit(s.dauer)})',
                    style: klein,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(datum),
                  if (herkunft != null) Text(herkunft, style: klein),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      TextButton.icon(
                        onPressed: gesperrt ? null : beiDatum,
                        icon: const Icon(Icons.event_outlined),
                        label: Text(t.videobandDatumSetzen),
                      ),
                      if (s.datierung != null)
                        IconButton(
                          tooltip: t.videobandDatumEntfernen,
                          onPressed: gesperrt ? null : beiDatumWeg,
                          icon: const Icon(Icons.event_busy_outlined),
                        ),
                      TextButton.icon(
                        onPressed: gesperrt ? null : beiTeilen,
                        icon: const Icon(Icons.content_cut),
                        label: Text(t.videobandTeilen),
                      ),
                      if (beiZusammenlegen != null)
                        IconButton(
                          tooltip: t.videobandZusammenlegen,
                          onPressed: gesperrt ? null : beiZusammenlegen,
                          icon: const Icon(Icons.merge_outlined),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wählt die Stelle, an der eine Szene geteilt wird – mit dem Bild, das
/// dort beginnt.
class _TeilenDialog extends StatefulWidget {
  const _TeilenDialog({
    required this.szene,
    required this.aufBild,
    required this.standbild,
  });

  final Bandszene szene;
  final double Function(double) aufBild;
  final Standbild standbild;

  @override
  State<_TeilenDialog> createState() => _TeilenDialogState();
}

class _TeilenDialogState extends State<_TeilenDialog> {
  late double _zeit;
  Uint8List? _bild;
  int _anfrage = 0;

  double get _von => widget.szene.start + Szenenplan.kuerzeste;
  double get _bis => widget.szene.ende - Szenenplan.kuerzeste;

  @override
  void initState() {
    super.initState();
    _zeit = widget.aufBild((widget.szene.start + widget.szene.ende) / 2);
    unawaited(_laden());
  }

  Future<void> _laden() async {
    final anfrage = ++_anfrage;
    final bild = await widget.standbild(_zeit);
    if (mounted && anfrage == _anfrage && bild != null) {
      setState(() => _bild = bild);
    }
  }

  void _setze(double zeit) {
    setState(() => _zeit = widget.aufBild(zeit.clamp(_von, _bis)));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final moeglich = _bis > _von;
    return AlertDialog(
      title: Text(t.videobandTeilenTitel),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.videobandTeilenText),
            const SizedBox(height: AppSpacing.sm),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: _bild == null
                  ? const Center(child: CircularProgressIndicator())
                  : Image.memory(_bild!, fit: BoxFit.contain),
            ),
            if (moeglich)
              Slider(
                min: _von,
                max: _bis,
                value: _zeit.clamp(_von, _bis),
                onChanged: _setze,
                onChangeEnd: (_) => _laden(),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: moeglich
                      ? () {
                          _setze(_zeit - 1);
                          _laden();
                        }
                      : null,
                  icon: const Icon(Icons.fast_rewind_outlined),
                ),
                Text(laufzeit(_zeit)),
                IconButton(
                  onPressed: moeglich
                      ? () {
                          _setze(_zeit + 1);
                          _laden();
                        }
                      : null,
                  icon: const Icon(Icons.fast_forward_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: moeglich ? () => Navigator.pop(context, _zeit) : null,
          child: Text(t.videobandTeilenKnopf),
        ),
      ],
    );
  }
}
