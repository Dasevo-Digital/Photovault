import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/exif_camera.dart' show fruehesteAufnahme;
import 'package:kern/services/regel_anwenden.dart';
import 'package:kern/services/search_filters.dart' show Aufnahmeherkunft;
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/einfuegbares_menue.dart';
import '../services/meldungsdienst.dart';

/// Der Name eines Auslösers in der Oberflächensprache.
String _ausloeserName(AppTexte t, String art) => switch (art) {
  'location' => t.regelAusloeserOrt,
  'aiTag' => t.regelAusloeserTag,
  'dateRange' => t.regelAusloeserDatum,
  'dateiname' => t.regelAusloeserDateiname,
  'dateiendung' => t.regelAusloeserDateiendung,
  'herkunft' => t.regelAusloeserHerkunft,
  _ => art,
};

String _formatDate(BuildContext context, DateTime d) =>
    DateFormat.yMd(Localizations.localeOf(context).toString()).format(d);

/// Verwaltung des Automatisierungs-Regelwerks: pro Regel eine Bedingung
/// (Ort/KI-Tag/Datumsbereich) und Aktionen (Zielalbum, Tags, automatisches
/// Favorisieren), die automatisch angewendet werden, sobald ein Foto die
/// Bedingung erfüllt – Verallgemeinerung der Kamera-Presets (siehe
/// CameraPresetsScreen) auf andere Auslöser. Angewendet wird das in
/// LibraryState.applyAutomationRules, an zwei Stellen je nachdem, wann die
/// Bedingung geprüft werden kann (Import-Zeit für Ort/Datum, nach der
/// KI-Tagging-Stufe der Hintergrundanalyse für KI-Tag).
class AutomationRulesScreen extends StatefulWidget {
  final LibraryState library;
  const AutomationRulesScreen({super.key, required this.library});

  @override
  State<AutomationRulesScreen> createState() => _AutomationRulesScreenState();
}

class _AutomationRulesScreenState extends State<AutomationRulesScreen> {
  late final Future<List<String>> _vocabularyFuture = widget.library.db
      .aiTagVocabularyTerms();

  Future<void> _editRule({AutomationRuleData? existing}) async {
    final albums = await widget.library.db.watchAlbums().first;
    final allTags = await widget.library.db.alleTags();
    final vocabulary = await _vocabularyFuture;
    final existingTagIds = existing == null
        ? <String>{}
        : (await widget.library.db.tagIdsForAutomationRule(
            existing.id,
          )).toSet();
    if (!mounted) return;

    final result = await showDialog<_RuleEditResult>(
      context: context,
      builder: (context) => _AutomationRuleEditorDialog(
        existing: existing,
        vocabulary: vocabulary,
        albums: albums,
        allTags: allTags,
        initialTagIds: existingTagIds,
      ),
    );
    if (result == null) return;
    if (const {'dateiname', 'dateiendung'}.contains(result.triggerType) &&
        widget.library.abgleich != null) {
      try {
        final z = await widget.library.abgleich!.verbindung.hole(
          'api/v1/zustand',
        );
        if (((z['funktionen'] as Map?)?['importplan'] as int? ?? 0) < 2) {
          if (mounted) melde.warnung(AppTexte.of(context).importPlanServerAlt);
          return;
        }
      } on Object {
        if (mounted) melde.warnung(AppTexte.of(context).importPlanServerAlt);
        return;
      }
    }

    final ruleId = existing?.id ?? const Uuid().v4();
    final db = widget.library.db;

    // Nur umbenannt: Dann trifft sie, was sie schon traf, und es gibt
    // nichts Neues zu zeigen.
    final unveraendert =
        existing != null &&
        existing.triggerType == result.triggerType &&
        existing.regionCenterLat == result.regionCenterLat &&
        existing.regionCenterLon == result.regionCenterLon &&
        existing.regionRadiusKm == result.regionRadiusKm &&
        existing.aiTagTerm == result.aiTagTerm &&
        existing.dateFrom == result.dateFrom &&
        existing.dateTo == result.dateTo &&
        existing.targetAlbumId == result.existingAlbumId &&
        result.newAlbumName == null &&
        existing.autoFavorite == result.autoFavorite &&
        (existing.autoArchive ?? false) == result.autoArchive &&
        existingTagIds.length == result.tagIds.length &&
        existingTagIds.containsAll(result.tagIds);
    // Vor dem Einschalten: welche vorhandenen Fotos die Regel träfe (#722).
    // Gesucht wird mit derselben Auswertung wie beim Import; das Ergebnis
    // zeigt die Fotos, und angewendet wird nur auf Wunsch.
    final treffer = unveraendert
        ? const <String>[]
        : await regelTreffer(
            db,
            AutomationRuleData(
              id: ruleId,
              name: result.name,
              triggerType: result.triggerType,
              regionCenterLat: result.regionCenterLat,
              regionCenterLon: result.regionCenterLon,
              regionRadiusKm: result.regionRadiusKm,
              aiTagTerm: result.aiTagTerm,
              dateFrom: result.dateFrom,
              dateTo: result.dateTo,
              autoFavorite: result.autoFavorite,
              autoArchive: result.autoArchive,
            ),
          );
    var aufVorhandene = false;
    if (treffer.isNotEmpty) {
      if (!mounted) return;
      final wahl = await showDialog<bool>(
        context: context,
        builder: (_) => _RegelVorschauDialog(
          library: widget.library,
          name: result.name,
          treffer: treffer,
        ),
      );
      if (wahl == null) return;
      aufVorhandene = wahl;
    }

    var albumId = result.existingAlbumId;
    if (result.newAlbumName != null) {
      albumId = const Uuid().v4();
      await db.fuehreAus(
        AlbumAnlegen(albumId, result.newAlbumName!, DateTime.now()),
      );
    }

    await db.fuehreAus(
      RegelSpeichern(
        AutomationRulesCompanion.insert(
          id: ruleId,
          name: result.name,
          triggerType: result.triggerType,
          regionCenterLat: Value(result.regionCenterLat),
          regionCenterLon: Value(result.regionCenterLon),
          regionRadiusKm: Value(result.regionRadiusKm),
          aiTagTerm: Value(result.aiTagTerm),
          dateFrom: Value(result.dateFrom),
          dateTo: Value(result.dateTo),
          targetAlbumId: Value(albumId),
          autoFavorite: Value(result.autoFavorite),
          autoArchive: Value(result.autoArchive),
        ),
      ),
    );
    await db.fuehreAus(
      RegelSchlagwoerterSetzen(ruleId, result.tagIds.toList()),
    );
    if (!aufVorhandene) return;
    final regel = (await db.allAutomationRules()).where((r) => r.id == ruleId);
    if (regel.isEmpty) return;
    // Erst erfragen, was zurückzunehmen wäre, solange alles noch so ist.
    final rueckweg = await regelRueckweg(db, regel.single, treffer);
    final n = await regelAnwenden(db, regel.single, treffer: treffer);
    if (!mounted) return;
    melde.hinweis(
      AppTexte.of(context).regelAngewendet(n),
      aktion: rueckweg.isEmpty
          ? null
          : (
              beschriftung: AppTexte.of(context).allgRueckgaengig,
              beiDruck: () async {
                for (final b in rueckweg) {
                  await db.fuehreAus(b);
                }
              },
            ),
    );
  }

  Future<void> _deleteRule(AutomationRuleData rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppTexte.of(context).regelLoeschenTitel),
        content: Text(AppTexte.of(context).regelLoeschenText(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppTexte.of(context).allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppTexte.of(context).allgLoeschen),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.library.db.fuehreAus(RegelLoeschen(rule.id));
    }
  }

  String _conditionSummary(AutomationRuleData rule) {
    switch (rule.triggerType) {
      case 'location':
        if (rule.regionCenterLat == null ||
            rule.regionCenterLon == null ||
            rule.regionRadiusKm == null) {
          return AppTexte.of(context).regelOrtUnvollstaendig;
        }
        return AppTexte.of(context).regelUmkreisUm(
          rule.regionRadiusKm!.toStringAsFixed(0),
          rule.regionCenterLat!.toStringAsFixed(2),
          rule.regionCenterLon!.toStringAsFixed(2),
        );
      case 'dateiname':
      case 'dateiendung':
        return rule.aiTagTerm ?? '–';
      case 'herkunft':
        return AppTexte.of(context).regelHerkunftWert;
      case 'aiTag':
        return AppTexte.of(context).regelTagWert(rule.aiTagTerm ?? '–');
      case 'dateRange':
        if (rule.dateFrom == null || rule.dateTo == null) {
          return AppTexte.of(context).regelDatumUnvollstaendig;
        }
        return AppTexte.of(context).regelDatumBereich(
          _formatDate(context, rule.dateFrom!),
          _formatDate(context, rule.dateTo!),
        );
      default:
        return rule.triggerType;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppTexte.of(context).regelTitel)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editRule(),
        tooltip: AppTexte.of(context).regelNeu,
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<AutomationRuleData>>(
        stream: widget.library.db.watchAutomationRules(),
        builder: (context, ruleSnap) {
          if (!ruleSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rules = ruleSnap.data!;
          if (rules.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxxl),
                child: Text(
                  AppTexte.of(context).regelLeer,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return StreamBuilder<List<AlbumData>>(
            stream: widget.library.db.watchAlbums(),
            builder: (context, albumSnap) {
              final albumNames = {
                for (final a in albumSnap.data ?? const <AlbumData>[])
                  a.id: a.name,
              };
              return StreamBuilder<List<TagData>>(
                stream: widget.library.db.watchAllTags(),
                builder: (context, tagSnap) {
                  final tagNames = {
                    for (final t in tagSnap.data ?? const <TagData>[])
                      t.id: t.name,
                  };
                  return StreamBuilder<Map<String, List<String>>>(
                    stream: widget.library.db.watchAllAutomationRuleTagIds(),
                    builder: (context, ruleTagSnap) {
                      final ruleTagIds =
                          ruleTagSnap.data ?? const <String, List<String>>{};
                      return ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: rules.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final rule = rules[index];
                          // Erst sicher, wenn die Alben geladen sind –
                          // sonst stünde es kurz an jeder Regel (IMP-024).
                          final albumGeloescht =
                              albumSnap.hasData &&
                              rule.targetAlbumId != null &&
                              albumNames[rule.targetAlbumId] == null;
                          final actionParts = <String>[
                            if (rule.targetAlbumId != null &&
                                albumNames[rule.targetAlbumId] != null)
                              AppTexte.of(
                                context,
                              ).regelAlbumTeil(albumNames[rule.targetAlbumId]!),
                            if (rule.autoFavorite)
                              AppTexte.of(context).presetFavorisieren,
                            if (rule.autoArchive ?? false)
                              AppTexte.of(context).regelArchivTeil,
                            if ((ruleTagIds[rule.id] ?? const []).isNotEmpty)
                              AppTexte.of(context).regelTagsTeil(
                                [
                                  for (final id in ruleTagIds[rule.id]!)
                                    if (tagNames[id] != null) tagNames[id]!,
                                ].join(', '),
                              ),
                          ];
                          final fehler = Theme.of(context).colorScheme.error;
                          return Card(
                            child: ListTile(
                              leading: albumGeloescht
                                  ? Icon(
                                      Icons.warning_amber_outlined,
                                      color: fehler,
                                    )
                                  : Icon(switch (rule.triggerType) {
                                      'location' => Icons.location_on_outlined,
                                      'aiTag' => Icons.sell_outlined,
                                      'dateRange' => Icons.date_range_outlined,
                                      'herkunft' => Icons.screenshot_outlined,
                                      _ => Icons.rule_outlined,
                                    }),
                              title: Text(rule.name),
                              subtitle: Text.rich(
                                TextSpan(
                                  text:
                                      '${_ausloeserName(AppTexte.of(context), rule.triggerType)}'
                                      ' · ${_conditionSummary(rule)}'
                                      '${actionParts.isEmpty ? '' : '\n${actionParts.join(' · ')}'}',
                                  children: [
                                    if (albumGeloescht)
                                      TextSpan(
                                        text:
                                            '\n${AppTexte.of(context).regelZielalbumGeloescht}',
                                        style: TextStyle(color: fehler),
                                      ),
                                  ],
                                ),
                              ),
                              isThreeLine:
                                  actionParts.isNotEmpty || albumGeloescht,
                              onTap: albumGeloescht
                                  ? () => _editRule(existing: rule)
                                  : null,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: AppTexte.of(
                                      context,
                                    ).allgBearbeiten,
                                    onPressed: () => _editRule(existing: rule),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    tooltip: AppTexte.of(context).allgLoeschen,
                                    onPressed: () => _deleteRule(rule),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _RuleEditResult {
  final String name;
  final String triggerType;
  final double? regionCenterLat;
  final double? regionCenterLon;
  final double? regionRadiusKm;
  final String? aiTagTerm;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String? existingAlbumId;
  final String? newAlbumName;
  final bool autoFavorite;
  final bool autoArchive;
  final Set<String> tagIds;

  const _RuleEditResult({
    required this.name,
    required this.triggerType,
    this.regionCenterLat,
    this.regionCenterLon,
    this.regionRadiusKm,
    this.aiTagTerm,
    this.dateFrom,
    this.dateTo,
    this.existingAlbumId,
    this.newAlbumName,
    required this.autoFavorite,
    this.autoArchive = false,
    required this.tagIds,
  });
}

class _AutomationRuleEditorDialog extends StatefulWidget {
  final AutomationRuleData? existing;
  final List<String> vocabulary;
  final List<AlbumData> albums;
  final List<TagData> allTags;
  final Set<String> initialTagIds;

  const _AutomationRuleEditorDialog({
    required this.existing,
    required this.vocabulary,
    required this.albums,
    required this.allTags,
    required this.initialTagIds,
  });

  @override
  State<_AutomationRuleEditorDialog> createState() =>
      _AutomationRuleEditorDialogState();
}

/// Der Begriff, mit dem die Auswahl „KI-Tag-Begriff“ beim Öffnen steht –
/// immer einer aus [vokabular] oder keiner.
///
/// Früher stand dort ungeprüft das gespeicherte `aiTagTerm`. Das ist bei
/// einer Regel „Dateiname enthält“ das Dateinamensmuster und bei einer
/// KI-Tag-Regel womöglich ein Begriff, der nicht mehr im Vokabular steht.
/// Die Auswahl verlangt einen Wert aus ihren Einträgen und brach sonst mit
/// einer Zusicherung ab – beim Bearbeiten der Regel oder beim Umstellen
/// der Bedingung auf „KI-Tag“.
///
/// Ein entfernter Begriff einer KI-Tag-Regel wird nicht durch einen
/// anderen ersetzt: Die Auswahl bleibt leer, und Speichern verlangt eine
/// Wahl. Sonst änderte das blosse Öffnen und Speichern still die Regel.
@visibleForTesting
String? vorbelegterKiTagBegriff(
  AutomationRuleData? regel,
  List<String> vokabular,
) {
  final gespeichert = regel?.aiTagTerm;
  if (regel?.triggerType == 'aiTag') {
    return vokabular.contains(gespeichert) ? gespeichert : null;
  }
  return vokabular.isEmpty ? null : vokabular.first;
}

class _AutomationRuleEditorDialogState
    extends State<_AutomationRuleEditorDialog> {
  late final _nameCtrl = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final _latCtrl = TextEditingController(
    text: widget.existing?.regionCenterLat?.toString() ?? '',
  );
  late final _lonCtrl = TextEditingController(
    text: widget.existing?.regionCenterLon?.toString() ?? '',
  );
  late double _radiusKm = widget.existing?.regionRadiusKm ?? 25;
  late final _newAlbumCtrl = TextEditingController();
  late String _triggerType = widget.existing?.triggerType ?? 'location';
  String? _aiTagTerm;
  late final _dateiCtrl = TextEditingController(
    text: widget.existing?.aiTagTerm ?? '',
  );
  DateTime? _dateFrom;
  DateTime? _dateTo;
  AlbumData? _selectedAlbum;
  late bool _autoFavorite = widget.existing?.autoFavorite ?? false;
  late bool _autoArchive = widget.existing?.autoArchive ?? false;
  late Set<String> _tagIds = Set.of(widget.initialTagIds);
  String? _error;

  @override
  void initState() {
    super.initState();
    _aiTagTerm = vorbelegterKiTagBegriff(widget.existing, widget.vocabulary);
    _dateFrom = widget.existing?.dateFrom;
    _dateTo = widget.existing?.dateTo;
    final targetId = widget.existing?.targetAlbumId;
    if (targetId != null) {
      final matches = widget.albums.where((a) => a.id == targetId);
      _selectedAlbum = matches.isEmpty ? null : matches.first;
    }
  }

  @override
  void dispose() {
    _dateiCtrl.dispose();
    _nameCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    _newAlbumCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _dateFrom : _dateTo) ?? DateTime.now(),
      firstDate: fruehesteAufnahme, // auch alte Scans (#407)
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() => isFrom ? _dateFrom = picked : _dateTo = picked);
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = AppTexte.of(context).regelNameNoetig);
      return;
    }

    double? lat, lon, radius;
    String? aiTagTerm;
    DateTime? dateFrom, dateTo;

    switch (_triggerType) {
      case 'location':
        lat = double.tryParse(_latCtrl.text.trim().replaceAll(',', '.'));
        lon = double.tryParse(_lonCtrl.text.trim().replaceAll(',', '.'));
        if (lat == null || lon == null) {
          setState(
            () => _error = AppTexte.of(context).regelKoordinatenUngueltig,
          );
          return;
        }
        // Ohne diese Prüfung speicherte die Regel klaglos einen unmöglichen
        // Wert (z.B. vertauschte Ziffern) und traf danach einfach nie zu,
        // ohne dass der Nutzer je einen Hinweis bekäme (Audit-Fund).
        if (lat < -90 || lat > 90) {
          setState(() => _error = AppTexte.of(context).regelBreitengradBereich);
          return;
        }
        if (lon < -180 || lon > 180) {
          setState(() => _error = AppTexte.of(context).regelLaengengradBereich);
          return;
        }
        radius = _radiusKm;
      case 'dateiname':
      case 'dateiendung':
        aiTagTerm = _dateiCtrl.text.trim();
        if (aiTagTerm.isEmpty ||
            (_triggerType == 'dateiendung' &&
                !aiTagTerm
                    .split(',')
                    .every(
                      (s) =>
                          RegExp(r'^\.?[a-zA-Z0-9]{1,10}$').hasMatch(s.trim()),
                    ))) {
          setState(() => _error = AppTexte.of(context).regelDateiUngueltig);
          return;
        }
      case 'aiTag':
        if (_aiTagTerm == null) {
          setState(() => _error = AppTexte.of(context).regelTagWaehlen);
          return;
        }
        aiTagTerm = _aiTagTerm;
      case 'dateRange':
        if (_dateFrom == null || _dateTo == null) {
          setState(() => _error = AppTexte.of(context).regelDatumWaehlen);
          return;
        }
        if (_dateFrom!.isAfter(_dateTo!)) {
          setState(() => _error = AppTexte.of(context).regelDatumReihenfolge);
          return;
        }
        dateFrom = _dateFrom;
        dateTo = _dateTo;
      case 'herkunft':
        aiTagTerm = Aufnahmeherkunft.empfangen.name;
    }

    final newAlbumName = _newAlbumCtrl.text.trim();
    Navigator.pop(
      context,
      _RuleEditResult(
        name: name,
        triggerType: _triggerType,
        regionCenterLat: lat,
        regionCenterLon: lon,
        regionRadiusKm: radius,
        aiTagTerm: aiTagTerm,
        dateFrom: dateFrom,
        dateTo: dateTo,
        existingAlbumId: newAlbumName.isEmpty ? _selectedAlbum?.id : null,
        newAlbumName: newAlbumName.isEmpty ? null : newAlbumName,
        autoFavorite: _autoFavorite,
        autoArchive: _autoArchive,
        tagIds: _tagIds,
      ),
    );
  }

  Widget _buildConditionFields() {
    switch (_triggerType) {
      case 'location':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    contextMenuBuilder: einfuegbaresMenue,
                    controller: _latCtrl,
                    decoration: InputDecoration(
                      labelText: AppTexte.of(context).regelBreitengrad,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    contextMenuBuilder: einfuegbaresMenue,
                    controller: _lonCtrl,
                    decoration: InputDecoration(
                      labelText: AppTexte.of(context).regelLaengengrad,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              AppTexte.of(context).regelUmkreis(_radiusKm.toStringAsFixed(0)),
            ),
            Slider(
              value: _radiusKm,
              min: 1,
              max: 200,
              divisions: 199,
              label: '${_radiusKm.toStringAsFixed(0)} km',
              onChanged: (v) => setState(() => _radiusKm = v),
            ),
          ],
        );
      case 'dateiname':
      case 'dateiendung':
        return TextField(
          controller: _dateiCtrl,
          contextMenuBuilder: einfuegbaresMenue,
          decoration: InputDecoration(
            labelText: _triggerType == 'dateiname'
                ? AppTexte.of(context).regelDateinameWert
                : AppTexte.of(context).regelDateiendungWert,
          ),
        );
      case 'herkunft':
        return Text(
          AppTexte.of(context).regelHerkunftHinweis,
          style: Theme.of(context).textTheme.bodySmall,
        );
      case 'aiTag':
        return widget.vocabulary.isEmpty
            ? Text(AppTexte.of(context).regelKeinVokabular)
            : DropdownButtonFormField<String>(
                initialValue: _aiTagTerm,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).regelTagBegriff,
                ),
                items: [
                  for (final term in widget.vocabulary)
                    DropdownMenuItem(value: term, child: Text(term)),
                ],
                onChanged: (v) => setState(() => _aiTagTerm = v),
              );
      case 'dateRange':
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(isFrom: true),
                child: Text(
                  _dateFrom == null
                      ? AppTexte.of(context).suchoptAnfangsdatum
                      : _formatDate(context, _dateFrom!),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(isFrom: false),
                child: Text(
                  _dateTo == null
                      ? AppTexte.of(context).suchoptEnddatum
                      : _formatDate(context, _dateTo!),
                ),
              ),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTags = widget.allTags
        .where((t) => _tagIds.contains(t.id))
        .toList();
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? AppTexte.of(context).regelNeuTitel
            : AppTexte.of(context).regelBearbeitenTitel,
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 8),
              ],
              TextField(
                contextMenuBuilder: einfuegbaresMenue,
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).regelNameFeld,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _triggerType,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).regelBedingung,
                ),
                items: [
                  for (final art in const [
                    'location',
                    'aiTag',
                    'dateRange',
                    'dateiname',
                    'dateiendung',
                    'herkunft',
                  ])
                    DropdownMenuItem(
                      value: art,
                      child: Text(_ausloeserName(AppTexte.of(context), art)),
                    ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _triggerType = v);
                },
              ),
              const SizedBox(height: 12),
              _buildConditionFields(),
              const SizedBox(height: 16),
              DropdownButtonFormField<AlbumData?>(
                initialValue: _selectedAlbum,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).presetZielalbum,
                ),
                items: [
                  DropdownMenuItem<AlbumData?>(
                    value: null,
                    child: Text(AppTexte.of(context).presetKeinAlbum),
                  ),
                  for (final a in widget.albums)
                    DropdownMenuItem<AlbumData?>(value: a, child: Text(a.name)),
                ],
                // Beide Felder meinen dasselbe Ziel (Zielalbum) – ohne das
                // gegenseitige Leeren würde die zuletzt beim Speichern
                // gelesene Eingabe die andere still überschreiben, ohne dass
                // der Nutzer merkt, welche "gewonnen" hat (Audit-Fund).
                onChanged: (a) => setState(() {
                  _selectedAlbum = a;
                  if (a != null) _newAlbumCtrl.clear();
                }),
              ),
              const SizedBox(height: 4),
              TextField(
                contextMenuBuilder: einfuegbaresMenue,
                controller: _newAlbumCtrl,
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).presetNeuesAlbum,
                ),
                onChanged: (text) {
                  if (text.trim().isNotEmpty && _selectedAlbum != null) {
                    setState(() => _selectedAlbum = null);
                  }
                },
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(AppTexte.of(context).presetFavorisieren),
                value: _autoFavorite,
                onChanged: (v) => setState(() => _autoFavorite = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(AppTexte.of(context).regelArchivieren),
                subtitle: Text(AppTexte.of(context).regelArchivierenText),
                value: _autoArchive,
                onChanged: (v) => setState(() => _autoArchive = v),
              ),
              const SizedBox(height: 8),
              Text(
                AppTexte.of(context).suchoptTagsTitel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () async {
                  var filter = '';
                  final selection = Set<String>.from(_tagIds);
                  final result = await showDialog<Set<String>>(
                    context: context,
                    builder: (context) => StatefulBuilder(
                      builder: (context, setDialogState) {
                        final visible = filter.isEmpty
                            ? widget.allTags
                            : widget.allTags
                                  .where(
                                    (t) => t.name.toLowerCase().contains(
                                      filter.toLowerCase(),
                                    ),
                                  )
                                  .toList();
                        return AlertDialog(
                          title: Text(AppTexte.of(context).suchoptTagsWaehlen),
                          content: SizedBox(
                            width: 360,
                            height: 420,
                            child: Column(
                              children: [
                                TextField(
                                  contextMenuBuilder: einfuegbaresMenue,
                                  autofocus: true,
                                  decoration: InputDecoration(
                                    hintText: AppTexte.of(
                                      context,
                                    ).suchoptTagsFiltern,
                                    prefixIcon: const Icon(Icons.search),
                                    isDense: true,
                                  ),
                                  onChanged: (v) =>
                                      setDialogState(() => filter = v),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: visible.isEmpty
                                      ? Center(
                                          child: Text(
                                            AppTexte.of(
                                              context,
                                            ).presetKeineTags,
                                          ),
                                        )
                                      : ListView(
                                          children: [
                                            for (final tag in visible)
                                              CheckboxListTile(
                                                value: selection.contains(
                                                  tag.id,
                                                ),
                                                title: Text(tag.name),
                                                onChanged: (checked) =>
                                                    setDialogState(() {
                                                      checked == true
                                                          ? selection.add(
                                                              tag.id,
                                                            )
                                                          : selection.remove(
                                                              tag.id,
                                                            );
                                                    }),
                                              ),
                                          ],
                                        ),
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(AppTexte.of(context).allgAbbrechen),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(context, selection),
                              child: Text(AppTexte.of(context).allgUebernehmen),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                  if (result != null && mounted) {
                    setState(() => _tagIds = result);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: AppTexte.of(context).presetTagsWaehlenPlatzhalter,
                    suffixIcon: const Icon(Icons.arrow_drop_down),
                    isDense: true,
                  ),
                  child: selectedTags.isEmpty
                      ? null
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final tag in selectedTags)
                              Chip(
                                label: Text(tag.name),
                                onDeleted: () =>
                                    setState(() => _tagIds.remove(tag.id)),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(AppTexte.of(context).allgSpeichern),
        ),
      ],
    );
  }
}

/// Was eine Regel unter den vorhandenen Fotos träfe – vor dem Speichern
/// (#722), wie die Prüfung vor dem Import (#528). `true` heisst: auch auf
/// diese anwenden, `false` nur für neue Fotos, `null` abbrechen.
class _RegelVorschauDialog extends StatelessWidget {
  const _RegelVorschauDialog({
    required this.library,
    required this.name,
    required this.treffer,
  });

  final LibraryState library;
  final String name;
  final List<String> treffer;

  /// So viele Fotos zeigt die Vorschau; der Rest steht als Zahl darunter.
  static const gezeigt = 60;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final zahl = treffer.length;
    return AlertDialog(
      title: Text(t.regelVorschauTitel),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.regelVorschauText(zahl, name)),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: FutureBuilder<List<Rasterzeile>>(
                future: library.db.rasterzeilenFuer(
                  treffer.take(gezeigt).toList(),
                ),
                builder: (context, schnappschuss) {
                  final zeilen = schnappschuss.data;
                  if (zeilen == null) {
                    return const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return GridView.extent(
                    shrinkWrap: true,
                    maxCrossAxisExtent: 88,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    children: [
                      for (final z in zeilen)
                        AssetThumbnailTile(
                          asset: z,
                          paths: library.paths,
                          onTap: () {},
                        ),
                    ],
                  );
                },
              ),
            ),
            if (zahl > gezeigt) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(t.regelVorschauMehr(zahl - gezeigt)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.regelNurNeue),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.regelAuchVorhandene(zahl)),
        ),
      ],
    );
  }
}
