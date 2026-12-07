import 'dart:async';
import 'dart:typed_data';

import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery;
import 'package:flutter/material.dart';
import 'alben.dart';
import 'package:uuid/uuid.dart';
import 'package:kern/services/intelligente_alben.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/verbindung.dart' show KeineVerbindung;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/suchlauf.dart';
import 'package:kern/services/suchsatz.dart';

import '../bilder.dart';
import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'raster.dart';

enum _Art { inhalt, text }

/// Suchen – nach Bildinhalt („Strand bei Sonnenuntergang“) oder nach Text
/// (Schlagwort, Ort, Person, Beschreibung, Dateiname, erkannter Text,
/// Bildbeschreibung, Transkript; siehe `textfundstellen` im Kern).
///
/// Nach Inhalt bettet der Server den Suchtext ein (das Modell dafür gehört
/// nicht aufs Telefon); die Rangfolge rechnet das Telefon mit den
/// abgeglichenen Einbettungen – wie die Desktop-App.
///
/// Wie am Rechner liest der Satzleser (kern `suchsatz.dart`, #540) einen
/// Satz wie „Anna im Sommer 2019 mit 4 Sternen“: Was er versteht – Person,
/// Zeitraum, Bewertung, Farbmarke, „ohne …“ –, wird zum Filter und steht
/// sichtbar unter dem Feld; der Rest geht an die Bildsuche.
class Suche extends StatefulWidget {
  const Suche({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<Suche> createState() => _SucheState();
}

class _SucheState extends State<Suche> {
  final _feld = TextEditingController();
  var _art = _Art.inhalt;
  var _filter = const Suchfilter();
  Suchauswahl? _auswahl;
  var _laeuft = false;
  List<Rasterzeile>? _treffer;
  String? _hinweis;

  /// Was der Satzleser aus [satz] las – zur letzten Suche.
  ({String satz, Satzdeutung deutung})? _deutung;

  /// Ein Satz, der wörtlich gesucht werden soll („Wörtlich suchen“) – bis
  /// sich der Text ändert.
  String? _woertlich;
  Suchvokabular? _vokabular;

  AppDatabase get _db => widget.sitzung.db;

  /// Hört, ob sich Aufnahmen ändern, solange Treffer da sind – wie am
  /// Rechner: Die Treffer sind eine gehaltene Liste, und ein gelöschtes
  /// Foto stand darin weiter, bis man neu suchte (#235).
  StreamSubscription<Set<TableUpdate>>? _aenderungen;
  Timer? _nachzuegler;

  /// Zählt jede Suche (#454): Nur die jüngste schreibt Treffer, Hinweis
  /// und Ladeanzeige. Eine Suche nach Bildinhalt wartet auf den Server; wer
  /// inzwischen auf „Text“ umschaltete oder Filter setzte, bekam sonst die
  /// späten Treffer der alten Suche unter Feld und Filtern der neuen, und
  /// der Ladebalken verschwand mit der ersten fertigen.
  var _lauf = 0;

  @override
  void initState() {
    super.initState();
    // Die gelesenen Filter gehören zum Satz, aus dem sie stammen: Wer den
    // Text ändert, sieht sie nicht mehr, bis er neu sucht.
    _feld.addListener(() {
      if (_deutung case (
        :final satz,
        deutung: _,
      ) when satz != _feld.text.trim()) {
        setState(() => _deutung = null);
      }
    });
    _aenderungen = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([_db.assets, _db.people, _db.tags]),
        )
        .listen((aenderungen) {
          // Personen, Orte und Kameras der Filter frisch holen, wenn sie
          // das nächste Mal gebraucht werden: Die Seite lebt so lange wie
          // die App, und neue Personen fehlten sonst bis zum Neustart.
          // Dasselbe gilt für die Wörter des Satzlesers.
          _auswahl = null;
          _vokabular = null;
          if (!aenderungen.any((a) => a.table == _db.assets.actualTableName)) {
            return;
          }
          _nachzuegler?.cancel();
          _nachzuegler = Timer(
            const Duration(milliseconds: 400),
            () => unawaited(_ohneGeloeschte()),
          );
        });
  }

  Future<void> _ohneGeloeschte() async {
    final treffer = _treffer;
    if (treffer == null || treffer.isEmpty) return;
    final bleiben = (await _db.nochSuchbar([
      for (final z in treffer) z.id,
    ])).toSet();
    // Inzwischen neu gesucht: Die alte Liste darf die neue nicht ersetzen.
    if (!mounted || !identical(_treffer, treffer)) return;
    if (bleiben.length == treffer.length) return;
    setState(() {
      _treffer = [
        for (final z in treffer)
          if (bleiben.contains(z.id)) z,
      ];
    });
  }

  @override
  void dispose() {
    _nachzuegler?.cancel();
    unawaited(_aenderungen?.cancel());
    _feld.dispose();
    super.dispose();
  }

  Future<void> _suche() async {
    final t = AppTexte.of(context);
    final text = _feld.text.trim();
    if (text.isEmpty && _filter.leer) {
      // Auch eine noch laufende Suche schreibt danach nichts mehr.
      _lauf++;
      setState(() {
        _treffer = null;
        _hinweis = t.sucheTextOderFilter;
        _laeuft = false;
      });
      return;
    }
    final nummer = ++_lauf;
    setState(() {
      _laeuft = true;
      _hinweis = null;
    });
    final filter = _filter;
    final art = _art;
    String? hinweis;
    List<Rasterzeile>? treffer;
    ({String satz, Satzdeutung deutung})? gelesen;
    try {
      // Den Satz lesen – wie am Rechner nur bei der Suche nach Inhalt:
      // Nach Text ist die Eingabe wörtlich gemeint; wer dort „2019“ sucht,
      // meint die Zeichenfolge und keinen Zeitraum.
      if (art == _Art.inhalt && text.isNotEmpty && text != _woertlich) {
        final vokabular = _vokabular ??= await suchvokabular(_db);
        if (nummer != _lauf) return;
        final d = deuteSuchsatz(
          text,
          vokabular: vokabular,
          heute: DateTime.now(),
          grundlage: filter.alsFilter,
        );
        if (d.hatVerstanden) gelesen = (satz: text, deutung: d);
      }
      final suchtext = gelesen?.deutung.rest.trim() ?? text;
      final inhalt = suchtext.isNotEmpty && art == _Art.inhalt;
      final kriterien = gelesen?.deutung.filter;
      List<String>? rangfolge;
      Float32List? vektor;
      if (inhalt) {
        try {
          // Die Rangfolge rechnet der Server (#539) – ausser, der Satz
          // verlangt etwas, das sich ihm nicht sagen lässt (Sterne,
          // Schlagwörter …): Dann rechnet das Telefon wie bisher selbst,
          // denn erst danach einzuschränken verlöre Treffer.
          final fuerServer = kriterien == null
              ? filter
              : Suchfilter.ausKriterien(kriterien);
          if (fuerServer != null) {
            rangfolge = await widget.sitzung.inhaltssuche(suchtext, fuerServer);
            if (rangfolge == null) hinweis = t.sucheKeinModell;
          } else {
            vektor = await widget.sitzung.textvektor(suchtext);
            if (vektor == null) hinweis = t.sucheKeinModell;
          }
        } on KeineVerbindung {
          // Den Suchtext bettet nur der Server ein. Ohne ihn hiess es
          // „Die Suche hat nicht geklappt.“, obwohl die Textsuche in der
          // Kopie sofort Treffer hat.
          hinweis = t.sucheInhaltOhneServer;
        }
        if (nummer != _lauf) return;
      }
      // Ohne Modell oder ohne Server nach Inhalt: im Text suchen.
      // Kennungen und schlanke Zeilen statt voller (#186): Das Raster
      // braucht nur, was eine Kachel zeigt – an 36.000 Treffern 196 statt
      // 470 ms.
      treffer = await _db.rasterzeilenFuer(
        rangfolge ??
            await suchlaufKennungen(
              _db,
              text: suchtext,
              art: vektor != null ? Suchart.inhalt : Suchart.text,
              filter: filter,
              kriterien: kriterien,
              vektor: vektor,
            ),
      );
    } catch (_) {
      hinweis = t.sucheFehler;
    } finally {
      if (mounted && nummer == _lauf) {
        setState(() {
          if (treffer != null) _treffer = treffer;
          _hinweis = hinweis;
          _laeuft = false;
          _deutung = gelesen;
        });
      }
    }
  }

  /// Nimmt die Deutung zurück und sucht den Satz wörtlich.
  void _woertlichSuchen() {
    _woertlich = _feld.text.trim();
    _suche();
  }

  /// Die Deutung der letzten Suche, solange der Text noch derselbe ist.
  Satzdeutung? get _gueltigeDeutung => switch (_deutung) {
    (:final satz, :final deutung) when satz == _feld.text.trim() => deutung,
    _ => null,
  };

  /// Der Knopf neben der Filterzeile: wie „Zurücksetzen“ im Filterblatt
  /// neu suchen. Vorher suchte er nur mit Suchtext neu, und ohne ihn
  /// blieben die Treffer der Filter stehen.
  void _filterZuruecksetzen() {
    setState(() => _filter = const Suchfilter());
    _suche();
  }

  /// Die Suche als intelligentes Album merken – über den Befehl, damit es
  /// auch am Rechner und im Browser steht.
  Future<void> _merken() async {
    final t = AppTexte.of(context);
    final text = _feld.text.trim();
    // Gemerkt wird, was gelesen wurde, nicht der Satz: Das Album soll
    // morgen finden, was heute gefunden wurde – „letztes Jahr“ hiesse
    // sonst nächstes Jahr etwas anderes.
    final deutung = _gueltigeDeutung;
    final name = await frageAlbumname(context, vorgabe: text);
    if (name == null || !mounted) return;
    await _db.fuehreAus(
      SucheMerken(
        const Uuid().v4(),
        name,
        alsGespeicherteSuche(
          _filter,
          text: deutung?.rest ?? text,
          art: _art == _Art.inhalt ? Suchart.inhalt : Suchart.text,
          kriterien: deutung?.filter,
        ),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.sucheAlsAlbumGemerkt(name))));
  }

  Future<void> _filtern() async {
    final auswahl = _auswahl ??= await suchauswahl(_db);
    if (!mounted) return;
    final neu = await showModalBottomSheet<Suchfilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _Filterblatt(
        sitzung: widget.sitzung,
        auswahl: auswahl,
        filter: _filter,
      ),
    );
    if (neu == null || !mounted) return;
    setState(() => _filter = neu);
    await _suche();
  }

  /// Was gerade gefiltert wird, als eine Zeile.
  String _filterzeile(AppTexte t, String sprache) {
    final f = _filter;
    final namen = {
      for (final p in _auswahl?.personen ?? const []) p.id: p.name,
    };
    final datum = DateFormat.yMd(sprache);
    return [
      for (final id in f.personen) namen[id] ?? '?',
      if (f.land != null) [?f.stadt, landAnzeige(f.land, sprache)].join(', '),
      if (f.von != null || f.bis != null)
        '${f.von == null ? '…' : datum.format(f.von!)} – '
            '${f.bis == null ? '…' : datum.format(f.bis!)}',
      if (f.art == MediaTypeFilter.image) t.sucheFilterFotos,
      if (f.art == MediaTypeFilter.video) t.sucheFilterVideos,
      ?f.kamera,
      if (f.herkunft == Aufnahmeherkunft.kamera) t.sucheFilterHerkunftKamera,
      if (f.herkunft == Aufnahmeherkunft.empfangen)
        t.sucheFilterHerkunftEmpfangen,
      if (f.favoriten) t.bibFavoriten,
      if (f.ohneAlbum) t.sucheFilterOhneAlbum,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final kopf = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            contextMenuBuilder: einfuegbaresMenue,
            controller: _feld,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _suche(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: _art == _Art.inhalt
                  ? t.sucheHinweisInhalt
                  : t.sucheHinweisText,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<_Art>(
                  segments: [
                    ButtonSegment(
                      value: _Art.inhalt,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: Text(t.sucheInhalt),
                    ),
                    ButtonSegment(
                      value: _Art.text,
                      icon: const Icon(Icons.text_fields),
                      label: Text(t.sucheText),
                    ),
                  ],
                  selected: {_art},
                  onSelectionChanged: (s) {
                    setState(() => _art = s.first);
                    if (_feld.text.trim().isNotEmpty) _suche();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: t.sucheFilter,
                isSelected: !_filter.leer,
                icon: const Icon(Icons.tune_rounded),
                onPressed: _filtern,
              ),
            ],
          ),
          if (!_filter.leer)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t.sucheFilterZeile(_filterzeile(t, sprache)),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    tooltip: t.sucheFilterZuruecksetzen,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: _filterZuruecksetzen,
                  ),
                ],
              ),
            ),
          if (_gueltigeDeutung case final d?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          t.sucheSatzGelesen,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        for (final f in d.funde)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(f.wortlaut),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: t.sucheSatzWoertlich,
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    onPressed: _laeuft ? null : _woertlichSuchen,
                  ),
                ],
              ),
            ),
          if (_laeuft) const LinearProgressIndicator(),
          if (_hinweis != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_hinweis!),
            ),
          if (_treffer != null && _treffer!.isEmpty && !_laeuft)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(t.sucheNichts, textAlign: TextAlign.center),
            ),
          // Wie im Browser (#187): die Suche als intelligentes Album.
          if (_treffer != null && !_laeuft)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _merken,
                icon: const Icon(Icons.saved_search_rounded),
                label: Text(t.sucheAlsAlbum),
              ),
            ),
        ],
      ),
    );
    return AufnahmenRaster(
      sitzung: widget.sitzung,
      zeilen: _treffer ?? const [],
      kopf: kopf,
    );
  }
}

/// Die Filter der Suche – dieselben wie im Browser: Personen (alle müssen
/// drauf sein), Land und Stadt, Zeitraum, Art, Kamera, Herkunft, nur
/// Favoriten, nicht in einem Album.
class _Filterblatt extends StatefulWidget {
  const _Filterblatt({
    required this.sitzung,
    required this.auswahl,
    required this.filter,
  });

  final Sitzung sitzung;
  final Suchauswahl auswahl;
  final Suchfilter filter;

  @override
  State<_Filterblatt> createState() => _FilterblattState();
}

class _FilterblattState extends State<_Filterblatt> {
  late final _personen = {...widget.filter.personen};
  // Land, Stadt und Kamera nur, wenn es sie in der (frisch geholten)
  // Auswahl noch gibt – sonst stünde ein Wert in der Liste, den sie nicht
  // anbietet.
  late String? _land =
      widget.auswahl.orte.any((o) => o.land == widget.filter.land)
      ? widget.filter.land
      : null;
  late String? _stadt =
      widget.auswahl.orte
              .where((o) => o.land == _land)
              .firstOrNull
              ?.staedte
              .contains(widget.filter.stadt) ??
          false
      ? widget.filter.stadt
      : null;
  late DateTime? _von = widget.filter.von;
  late DateTime? _bis = widget.filter.bis;
  late MediaTypeFilter _art = widget.filter.art;
  late String? _kamera = widget.auswahl.kameras.contains(widget.filter.kamera)
      ? widget.filter.kamera
      : null;
  late bool _favoriten = widget.filter.favoriten;
  late bool _ohneAlbum = widget.filter.ohneAlbum;
  late Aufnahmeherkunft _herkunft = widget.filter.herkunft;

  Suchfilter get _ergebnis => Suchfilter(
    personen: [
      for (final p in widget.auswahl.personen)
        if (_personen.contains(p.id)) p.id,
    ],
    land: _land,
    stadt: _stadt,
    von: _von,
    bis: _bis,
    art: _art,
    favoriten: _favoriten,
    kamera: _kamera,
    ohneAlbum: _ohneAlbum,
    herkunft: _herkunft,
  );

  Future<void> _datum(bool anfang) async {
    final jetzt = DateTime.now();
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: (anfang ? _von : _bis) ?? jetzt,
      firstDate: DateTime(1800),
      lastDate: DateTime(jetzt.year + 1),
    );
    if (gewaehlt == null) return;
    setState(() => anfang ? _von = gewaehlt : _bis = gewaehlt);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final datum = DateFormat.yMd(sprache);
    final staedte =
        widget.auswahl.orte
            .where((o) => o.land == _land)
            .firstOrNull
            ?.staedte ??
        const <String>[];
    Widget titel(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  Text(
                    t.sucheFilter,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (widget.auswahl.personen.isNotEmpty) ...[
                    titel(t.sucheFilterPersonen),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in widget.auswahl.personen)
                          FilterChip(
                            avatar: SizedBox.square(
                              dimension: 24,
                              child: Personenbild(
                                paths: widget.sitzung.paths,
                                name: p.name,
                                relativ: p.coverFaceCropPath,
                              ),
                            ),
                            label: Text(p.name),
                            selected: _personen.contains(p.id),
                            onSelected: (an) => setState(
                              () => an
                                  ? _personen.add(p.id)
                                  : _personen.remove(p.id),
                            ),
                          ),
                      ],
                    ),
                  ],
                  titel(t.sucheFilterOrt),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          value: _land,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(t.sucheFilterAlleLaender),
                            ),
                            for (final o in widget.auswahl.orte)
                              DropdownMenuItem(
                                value: o.land,
                                child: Text(landAnzeige(o.land, sprache)),
                              ),
                          ],
                          onChanged: (w) => setState(() {
                            _land = w;
                            _stadt = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          value: _stadt,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(t.sucheFilterAlleStaedte),
                            ),
                            for (final s in staedte)
                              DropdownMenuItem(value: s, child: Text(s)),
                          ],
                          onChanged: staedte.isEmpty
                              ? null
                              : (w) => setState(() => _stadt = w),
                        ),
                      ),
                    ],
                  ),
                  titel(t.sucheFilterZeitraum),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _datum(true),
                          child: Text(
                            _von == null
                                ? t.sucheFilterVon
                                : datum.format(_von!),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('–'),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _datum(false),
                          child: Text(
                            _bis == null
                                ? t.sucheFilterBis
                                : datum.format(_bis!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  titel(t.sucheFilterArt),
                  SegmentedButton<MediaTypeFilter>(
                    segments: [
                      ButtonSegment(
                        value: MediaTypeFilter.all,
                        label: Text(t.sucheFilterAlles),
                      ),
                      ButtonSegment(
                        value: MediaTypeFilter.image,
                        label: Text(t.sucheFilterFotos),
                      ),
                      ButtonSegment(
                        value: MediaTypeFilter.video,
                        label: Text(t.sucheFilterVideos),
                      ),
                    ],
                    selected: {_art},
                    onSelectionChanged: (w) => setState(() => _art = w.first),
                  ),
                  if (widget.auswahl.kameras.isNotEmpty) ...[
                    titel(t.sucheFilterKamera),
                    DropdownButton<String?>(
                      isExpanded: true,
                      value: _kamera,
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(t.sucheFilterAlleKameras),
                        ),
                        for (final k in widget.auswahl.kameras)
                          DropdownMenuItem(value: k, child: Text(k)),
                      ],
                      onChanged: (w) => setState(() => _kamera = w),
                    ),
                  ],
                  titel(t.sucheFilterHerkunft),
                  DropdownButton<Aufnahmeherkunft>(
                    isExpanded: true,
                    value: _herkunft,
                    items: [
                      DropdownMenuItem(
                        value: Aufnahmeherkunft.alle,
                        child: Text(t.sucheFilterAlles),
                      ),
                      DropdownMenuItem(
                        value: Aufnahmeherkunft.kamera,
                        child: Text(t.sucheFilterHerkunftKamera),
                      ),
                      DropdownMenuItem(
                        value: Aufnahmeherkunft.empfangen,
                        child: Text(t.sucheFilterHerkunftEmpfangen),
                      ),
                    ],
                    onChanged: (w) =>
                        setState(() => _herkunft = w ?? Aufnahmeherkunft.alle),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.sucheFilterFavoriten),
                    value: _favoriten,
                    onChanged: (w) => setState(() => _favoriten = w),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.sucheFilterOhneAlbum),
                    value: _ohneAlbum,
                    onChanged: (w) => setState(() => _ohneAlbum = w),
                  ),
                ],
              ),
            ),
            // Fest unten: Die Liste ist länger als ein Telefon hoch, und
            // „Anwenden“ darf nicht erst nach dem Rollen auftauchen.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              // Bei grosser Systemschrift stehen sie untereinander.
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, const Suchfilter()),
                    child: Text(t.sucheFilterZuruecksetzen),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _ergebnis),
                    child: Text(t.sucheFilterAnwenden),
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
