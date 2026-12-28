import '../services/umzugsquelle.dart';
import 'package:kern/services/beilagenangaben.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/services/import_plan.dart';
import 'package:kern/services/ordnernamen.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../services/datierungstext.dart';
import '../services/groessentext.dart';
import '../state/library_state.dart';
import 'automation_rules_screen.dart';

class ImportPlanScreen extends StatefulWidget {
  const ImportPlanScreen({
    super.key,
    required this.library,
    required this.dateien,
    this.umzug,
    @visibleForTesting this.dienst,
  });
  final LibraryState library;
  final List<String> dateien;
  final Umzugsquelle? umzug;

  /// Nur für Prüfstände: ein eigener Weg zum Plan, ohne jede Datei zu
  /// lesen.
  final ImportPlanDienst? dienst;

  @override
  State<ImportPlanScreen> createState() => _ImportPlanScreenState();
}

class _ImportPlanScreenState extends State<ImportPlanScreen> {
  late final _dienst =
      widget.dienst ??
      ImportPlanDienst(widget.library.db, widget.library.importService);
  ImportPlan? _plan;

  /// Die gewählten Pfade – nur über [_waehle] ändern, damit
  /// [_gewaehltJeOrdner] und [_gewaehltBytes] stimmen.
  final _auswahl = <String>{};
  var _gewaehltBytes = 0;
  Map<String, ImportPlanEintrag> _nachPfad = const {};

  /// Was die Bilanz zählt – hängt nur am Plan, nicht an der Auswahl.
  var _dubletten = 0, _unlesbar = 0;

  /// Wie viele gewählte Dateien je Ordner liegen (#674): einmal gebildet,
  /// danach bei jedem Haken angepasst. Bis hierher zählte jede Zeile der
  /// Ordnervorschläge bei jedem Aufbau alle Dateien samt `p.dirname` durch –
  /// bei 50.000 Dateien in 300 Ordnern stand die Oberfläche nach jedem
  /// Haken 11 Sekunden.
  final _gewaehltJeOrdner = <String, int>{};
  final _mitAngaben = <String>{};

  /// Was aus den Ordnernamen übernommen wird (#599), je Ordner. Nichts ist
  /// vorab gewählt: Ein Album, das niemand wollte, wäre lästiger als eines,
  /// das man von Hand anhakt.
  final _ordnerAlbum = <String>{}, _ordnerTag = <String>{};
  final _ordnerDatum = <String>{};
  var _erledigt = 0;
  var _lauf = 0;
  var _bestaetigt = false;

  /// Ob die in Lightroom markierten Fotos Favoriten werden (#661). Wie bei
  /// den Ordnervorschlägen ist nichts vorab gewählt.
  var _markiertAlsFavorit = false;
  var _serverAlt = false;
  var _fehlgeschlagen = false;

  /// Ob der Server eine Fotokammer hat (#336) – und ob sie gewählt ist.
  /// Die Wahl gilt bis zum Beenden der App weiter.
  var _kammerMoeglich = false;
  static var _kammerZuletzt = false;
  var _kammer = _kammerZuletzt;

  @override
  void initState() {
    super.initState();
    _pruefe();
  }

  @override
  void dispose() {
    _lauf++;
    super.dispose();
  }

  Future<void> _pruefe() async {
    final lauf = ++_lauf;
    setState(() {
      _plan = null;
      _erledigt = 0;
      _fehlgeschlagen = false;
    });
    try {
      if (widget.library.abgleich case final a?) {
        final z = await a.verbindung.hole('api/v1/zustand');
        _serverAlt =
            ((z['funktionen'] as Map?)?['importplan'] as int? ?? 0) < 2 ||
            (widget.umzug != null &&
                ((z['funktionen'] as Map?)?['umzug'] as int? ?? 0) < 1);
        _kammerMoeglich =
            ((z['funktionen'] as Map?)?['fotokammer'] as int? ?? 0) >= 1;
      }
      final plan = await _dienst.erstelle(
        widget.dateien,
        abgebrochen: () => !mounted || lauf != _lauf,
        fortschritt: (n, _) {
          if (mounted && lauf == _lauf) setState(() => _erledigt = n);
        },
      );
      widget.umzug?.verbindeDubletten(plan);
      if (!mounted || lauf != _lauf) return;
      setState(() {
        _plan = plan;
        _mitAngaben
          ..clear()
          ..addAll(widget.umzug?.beilagen.keys ?? const <String>[]);
        _auswahl.clear();
        _gewaehltJeOrdner.clear();
        _gewaehltBytes = 0;
        _nachPfad = plan.nachPfad;
        _dubletten = _unlesbar = 0;
        for (final e in plan.eintraege) {
          switch (e.art) {
            case ImportPlanArt.neu:
              // In Lightroom Abgelehntes kommt nur, wer es anhakt (#661).
              _waehle(
                e.pfad,
                !(widget.umzug?.abgewaehlt.contains(e.pfad) ?? false),
              );
            case ImportPlanArt.vorhanden || ImportPlanArt.doppelt:
              _dubletten++;
            case ImportPlanArt.format || ImportPlanArt.fehler:
              _unlesbar++;
            case ImportPlanArt.beilage:
              break;
          }
        }
      });
    } on Object {
      if (mounted && lauf == _lauf) setState(() => _fehlgeschlagen = true);
    }
  }

  Future<void> _importiere() async {
    var plan = _plan;
    if (plan == null || plan.eintraege.isEmpty || _serverAlt) return;
    setState(() => _bestaetigt = true);
    try {
      if (plan.regelstand != await _dienst.aktuellerRegelstand()) {
        if (mounted) setState(() => _fehlgeschlagen = true);
        return;
      }
      if (widget.umzug case final quelle?) {
        Beilagenangaben beilage(String pfad) {
          final b =
              (_mitAngaben.contains(pfad) ? quelle.beilagen[pfad] : null) ??
              const Beilagenangaben();
          if (!_markiertAlsFavorit ||
              !quelle.markiert.contains(pfad) ||
              (quelle.beilagen.containsKey(pfad) &&
                  !_mitAngaben.contains(pfad))) {
            return b;
          }
          return Beilagenangaben.aus({...b.alsMap(), 'favorit': true}) ?? b;
        }

        plan = ImportPlan(
          eintraege: [
            for (final e in plan.eintraege) e.mitBeilage(beilage(e.pfad)),
          ],
          regelstand: plan.regelstand,
          am: plan.am,
          spaetereRegeln: plan.spaetereRegeln,
          dateiregeln: plan.dateiregeln,
          umzug: true,
          ordnervorschlaege: plan.ordnervorschlaege,
        );
      }
      final kammer = _kammerMoeglich && _kammer;
      if (!kammer) plan = _mitOrdnern(plan);
      _kammerZuletzt = _kammer;
      if (mounted) {
        Navigator.pop(
          context,
          plan.auswahl(_auswahl, mitAusgelassenen: true).mitKammer(kammer),
        );
      }
    } on Object {
      if (mounted) setState(() => _fehlgeschlagen = true);
    } finally {
      if (mounted) setState(() => _bestaetigt = false);
    }
  }

  void _waehle(String pfad, bool an) {
    if (!(an ? _auswahl.add(pfad) : _auswahl.remove(pfad))) return;
    final ordner = p.dirname(pfad);
    _gewaehltJeOrdner[ordner] =
        (_gewaehltJeOrdner[ordner] ?? 0) + (an ? 1 : -1);
    final bytes = _nachPfad[pfad]?.angaben?.bytes ?? 0;
    _gewaehltBytes += an ? bytes : -bytes;
  }

  /// Trägt die angehakten Ordnervorschläge in die Einträge ein.
  ImportPlan _mitOrdnern(ImportPlan plan) {
    final je = {for (final v in plan.ordnervorschlaege) v.ordner: v};
    if (je.isEmpty) return plan;
    return ImportPlan(
      eintraege: [
        for (final e in plan.eintraege)
          if (je[p.dirname(e.pfad)] case final v?)
            e.mitOrdner(
              album: _ordnerAlbum.contains(v.ordner) ? v.titel : null,
              schlagwort: _ordnerTag.contains(v.ordner) ? v.titel : null,
              datierung: _ordnerDatum.contains(v.ordner) ? v.datierung : null,
            )
          else
            e,
      ],
      regelstand: plan.regelstand,
      am: plan.am,
      spaetereRegeln: plan.spaetereRegeln,
      dateiregeln: plan.dateiregeln,
      umzug: plan.umzug,
      kammer: plan.kammer,
      ausgelassen: plan.ausgelassen,
      ordnervorschlaege: plan.ordnervorschlaege,
    );
  }

  /// Was der Lightroom-Katalog brachte (#661): die Bilanz, darunter
  /// aufklappbar die Zahlen je Sammlung und was nicht mitkommt. Zugeklappt,
  /// damit für die Dateien Platz bleibt – ein Katalog kann Hunderte
  /// Sammlungen haben; gebaut wird nur, was zu sehen ist.
  List<Widget> _lightroom(
    AppTexte t,
    Umzugsquelle quelle,
    LightroomUebersicht lr,
  ) {
    final zeilen = [
      if (lr.uebersprungeneOrdner.isNotEmpty)
        t.umzugLightroomUebersprungen(lr.uebersprungeneOrdner.join(', ')),
      if (lr.nichtUnterstuetzt > 0)
        t.umzugLightroomNichtUnterstuetzt(lr.nichtUnterstuetzt),
      if (lr.ohneDatei > 0) t.umzugLightroomOhneDatei(lr.ohneDatei),
      if (lr.stapel > 0) t.umzugLightroomStapel(lr.stapel),
      if (lr.begleiter > 0) t.umzugLightroomBegleiter(lr.begleiter),
      if (lr.kopien > 0) t.umzugLightroomKopien(lr.kopien),
      if (lr.intelligente + lr.sonstige > 0)
        t.umzugLightroomNichtUebernommen(lr.intelligente, lr.sonstige),
      if (lr.unbekannteFarben.isNotEmpty)
        t.umzugLightroomFarben(
          [for (final e in lr.unbekannteFarben.entries) '${e.key} (${e.value})']
              .join(', '),
        ),
      for (final s in lr.sammlungen)
        t.umzugLightroomSammlung(
          s.ordner == null ? s.album : '${s.ordner} › ${s.album}',
          s.gefunden,
          s.imKatalog,
        ),
    ];
    return [
      const SizedBox(height: 8),
      Text(t.umzugLightroomBilanz(lr.fotos, lr.gefunden, lr.fehlen)),
      if (zeilen.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(t.umzugLightroomSammlungen(lr.sammlungen.length)),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: zeilen.length,
                itemBuilder: (context, i) => Text(zeilen[i]),
              ),
            ),
          ],
        ),
      if (quelle.markiert.isNotEmpty)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _markiertAlsFavorit,
          onChanged: _bestaetigt
              ? null
              : (v) => setState(() => _markiertAlsFavorit = v),
          title: Text(t.umzugLightroomMarkiertSchalter),
          subtitle: Text(
            t.umzugLightroomMarkiertHinweis(quelle.markiert.length),
          ),
        ),
    ];
  }

  Widget _ordnervorschlag(AppTexte t, Ordnervorschlag v) {
    final anzahl = _gewaehltJeOrdner[v.ordner] ?? 0;
    Widget wahl(Set<String> menge, String text) => FilterChip(
      label: Text(text),
      selected: menge.contains(v.ordner),
      onSelected: _bestaetigt
          ? null
          : (an) => setState(
              () => an ? menge.add(v.ordner) : menge.remove(v.ordner),
            ),
    );
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(t.importOrdnerZeile(p.basename(v.ordner), anzahl)),
      subtitle: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (v.titel case final titel?) ...[
            wahl(_ordnerAlbum, t.importOrdnerAlbum(titel)),
            wahl(_ordnerTag, t.importOrdnerSchlagwort(titel)),
          ],
          if (v.datierung case final d?)
            wahl(
              _ordnerDatum,
              t.importOrdnerDatum(
                datierungstext(d, Localizations.localeOf(context).toString()),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.importPlanTitel),
        actions: [
          TextButton.icon(
            onPressed: plan == null || _bestaetigt
                ? null
                : () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AutomationRulesScreen(library: widget.library),
                      ),
                    );
                    if (mounted) await _pruefe();
                  },
            icon: const Icon(Icons.rule_outlined),
            label: Text(t.importPlanRegeln),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.umzug == null
                      ? t.importPlanHinweis
                      : widget.umzug?.lightroom != null
                      ? t.umzugLightroomPlanHinweis
                      : t.umzugPlanHinweis,
                ),
                if (widget.umzug case final quelle?
                    when quelle.lightroom != null && plan != null)
                  ..._lightroom(t, quelle, quelle.lightroom!),
                if (plan != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.importPlanBilanz(
                      _auswahl.length,
                      groessentext(_gewaehltBytes),
                      _dubletten,
                      _unlesbar,
                    ),
                  ),
                  if (plan.spaetereRegeln > 0)
                    Text(t.importPlanSpaeter(plan.spaetereRegeln)),
                  // In die Fotokammer gehen Fotos ohne Alben und Schlagwörter
                  // des Plans (#336) – die Vorschläge griffen dort nicht.
                  if (plan.ordnervorschlaege.isNotEmpty &&
                      !(_kammerMoeglich && _kammer)) ...[
                    const SizedBox(height: 8),
                    Text(
                      t.importOrdnerTitel,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    // Höchstens ein paar Zeilen hoch: Bei Hunderten Ordnern
                    // bliebe sonst für die Dateien kein Platz. Gebaut wird
                    // nur, was zu sehen ist (#674).
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: plan.ordnervorschlaege.length,
                        itemBuilder: (context, i) =>
                            _ordnervorschlag(t, plan.ordnervorschlaege[i]),
                      ),
                    ),
                  ],
                ],
                if (_serverAlt) Text(t.importPlanServerAlt),
                if (_kammerMoeglich && plan != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _kammer,
                    onChanged: _bestaetigt
                        ? null
                        : (v) => setState(() => _kammer = v),
                    title: Text(t.importKammerSchalter),
                    subtitle: Text(t.importKammerHinweis),
                  ),
                if (_fehlgeschlagen) ...[
                  Text(t.importPlanGeaendert),
                  OutlinedButton(
                    onPressed: _pruefe,
                    child: Text(t.importPlanErneut),
                  ),
                ],
              ],
            ),
          ),
          if (plan == null && !_fehlgeschlagen) ...[
            LinearProgressIndicator(
              value: widget.dateien.isEmpty
                  ? null
                  : _erledigt / widget.dateien.length,
            ),
            Text(t.importPlanFortschritt(_erledigt, widget.dateien.length)),
          ],
          Expanded(
            child: plan == null
                ? const SizedBox.shrink()
                : ListView.builder(
                    itemCount: plan.eintraege.length,
                    itemBuilder: (context, i) {
                      final e = plan.eintraege[i];
                      final status = switch (e.art) {
                        ImportPlanArt.neu => t.importPlanNeu,
                        ImportPlanArt.vorhanden => t.importPlanVorhanden,
                        ImportPlanArt.doppelt => t.importPlanDoppelt,
                        ImportPlanArt.format => t.importPlanFormat,
                        ImportPlanArt.fehler => t.importPlanFehler,
                        ImportPlanArt.beilage => t.importPlanBeilage(
                          p.basename(e.beilageZu ?? ''),
                        ),
                      };
                      final metadata = widget.umzug?.beilagen[e.pfad];
                      return Column(
                        children: [
                          CheckboxListTile(
                            value: _auswahl.contains(e.pfad),
                            onChanged: e.art != ImportPlanArt.neu || _bestaetigt
                                ? null
                                : (v) => setState(
                                    () => _waehle(e.pfad, v ?? false),
                                  ),
                            title: Text(p.basename(e.pfad)),
                            subtitle: Text(
                              [
                                status,
                                if (e.angaben case final a?)
                                  '${DateFormat.yMd(Localizations.localeOf(context).toString()).format(a.datum)}${a.datumGeschaetzt ? ' · ${t.importPlanDatumGeschaetzt}' : ''}',
                                if (e.alben.isNotEmpty)
                                  t.importPlanAlben(e.alben.join(', ')),
                                if (e.tags.isNotEmpty)
                                  t.importPlanTags(e.tags.join(', ')),
                                if (e.favorit) t.importPlanFavorit,
                                if (e.archivieren) t.importPlanArchiv,
                                if (e.regeln.isNotEmpty)
                                  t.importPlanTreffer(e.regeln.join(', ')),
                                if (metadata != null) ...[
                                  if (metadata.aufgenommenAm case final d?)
                                    t.umzugDatum(d.toLocal().toIso8601String()),
                                  if (metadata.sterne case final n?)
                                    t.umzugSterne(n),
                                  ?metadata.beschreibung,
                                  if (metadata.alben.isNotEmpty)
                                    t.importPlanAlben(
                                      metadata.alben.join(', '),
                                    ),
                                  if (metadata.schlagwoerter.isNotEmpty)
                                    t.importPlanTags(
                                      metadata.schlagwoerter.join(', '),
                                    ),
                                  if (metadata.breite != null)
                                    t.umzugOrt(
                                      '${metadata.breite}, ${metadata.laenge}',
                                    ),
                                ],
                                if (widget.umzug?.abgewaehlt.contains(e.pfad) ??
                                    false)
                                  t.umzugLightroomAbgelehnt,
                                if (widget.umzug?.markiert.contains(e.pfad) ??
                                    false)
                                  t.umzugLightroomMarkiert,
                                if (widget.umzug?.fehler.contains(e.pfad) ??
                                    false)
                                  t.umzugBeilageFehler,
                                if (widget.umzug?.konflikte[e.pfad]
                                    case final werte?) ...[
                                  t.umzugKonflikt,
                                  ...werte,
                                ],
                                if (e.regelnOhneZiel.isNotEmpty)
                                  t.importPlanZielGeloescht(
                                    e.regelnOhneZiel.join(', '),
                                  ),
                              ].join('\n'),
                            ),
                          ),
                          if (metadata != null && e.art == ImportPlanArt.neu)
                            CheckboxListTile(
                              dense: true,
                              title: Text(t.umzugAngabenUebernehmen),
                              value: _mitAngaben.contains(e.pfad),
                              onChanged: _bestaetigt
                                  ? null
                                  : (an) => setState(() {
                                      an == true
                                          ? _mitAngaben.add(e.pfad)
                                          : _mitAngaben.remove(e.pfad);
                                    }),
                            ),
                        ],
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(t.allgAbbrechen),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed:
                        plan == null ||
                            plan.eintraege.isEmpty ||
                            _fehlgeschlagen ||
                            _bestaetigt ||
                            _serverAlt
                        ? null
                        : _importiere,
                    child: Text(
                      _auswahl.isEmpty
                          ? t.quittungSpeichern
                          : _kammerMoeglich && _kammer
                          ? t.importPlanStartenKammer(_auswahl.length)
                          : t.importPlanStarten(_auswahl.length),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
