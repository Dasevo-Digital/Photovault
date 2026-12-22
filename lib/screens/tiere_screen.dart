import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/search_filters.dart';
import 'package:kern/services/tiervorschlag.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../state/hintergrundlauf.dart' show abweisungstext;
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/einfuegbares_menue.dart';
import '../widgets/namens_dialog.dart' show frageNamen;
import '../widgets/profilbild.dart';
import 'asset_viewer_screen.dart';
import 'search_screen.dart';

/// Was der Reiter „Tiere“ zeigt: benannte Tiere, Vorschläge, Gruppen und
/// einzelne Funde ohne Namen, Beiseitegelegtes.
typedef Tierstand = ({
  List<TierData> tiere,
  Map<String, int> anzahlen,
  Map<String, TierfundData> funde,
  List<TierfundData> beiseite,
  Tiervorschlaege vorschlaege,
  int offen,
});

/// Lädt den [Tierstand] aus der Bibliothek. Die Vorschläge rechnet er aus
/// den Einbettungen (siehe tiervorschlag.dart) – bei vielen Funden in
/// einem eigenen Isolate.
Future<Tierstand> ladeTierstand(LibraryState library) async {
  final db = library.db;
  final funde = await db.sichtbareTierfunde();
  final vektoren = tierfundvektoren([
    for (final f in funde)
      (id: f.id, tierId: f.tierId, einbettung: f.einbettung),
  ]);
  return (
    tiere: await db.alleTiere(),
    anzahlen: await db.tierAnzahlen(),
    funde: {for (final f in funde) f.id: f},
    beiseite: await db.beiseitegelegteTierfunde(),
    vorschlaege: vektoren.length > 400
        ? await compute(_rechne, vektoren)
        : tiervorschlaege(vektoren),
    offen: library.verbunden ? 0 : await db.offeneTiersuche(),
  );
}

Tiervorschlaege _rechne(List<Tierfundvektor> v) => tiervorschlaege(v);

/// Der Reiter „Tiere“ unter Personen (#542): Tiere benennen wie Personen.
///
/// Gefunden wird in der Hintergrundanalyse (Stufe „Tiere“), benannt hier
/// von Hand. Was das Rechnen vorschlägt, steht als Frage da („Ist das
/// Bello?“) – zugeordnet wird erst nach Bestätigung, wie bei den
/// Gesichtern.
class TierUebersicht extends StatefulWidget {
  const TierUebersicht({super.key, required this.library});

  final LibraryState library;

  @override
  State<TierUebersicht> createState() => _TierUebersichtState();
}

class _TierUebersichtState extends State<TierUebersicht> {
  Tierstand? _stand;
  StreamSubscription<void>? _aenderungen;
  bool _laedt = false;
  bool _nochmal = false;

  /// So viele Funde ohne Namen und ohne Gruppe stehen höchstens da; der
  /// Rest kommt nach dem Benennen der ersten.
  static const _hoechstensEinzelne = 120;

  /// Wie lange Änderungen von aussen gesammelt werden, ehe der Reiter neu
  /// lädt (#651) – siehe [_vonAussen].
  static const _fensterdauer = Duration(seconds: 2);

  /// Läuft, solange Änderungen von aussen gesammelt werden; danach wird
  /// einmal geladen.
  Timer? _fenster;

  /// Ob seit dem Beginn des laufenden Ladens von aussen geändert wurde.
  bool _aufgeschoben = false;

  /// Wie viele Befehle dieses Reiters gerade laufen. Ihre Änderungen lädt
  /// [_fuehreAus] danach sofort selbst.
  int _eigene = 0;

  LibraryState get _library => widget.library;

  @override
  void initState() {
    super.initState();
    _lade();
    // Neu laden, wenn sich Tiere oder Funde ändern – durch einen Befehl
    // hier, eine Auswertung oder den Abgleich mit dem Server.
    final db = _library.db;
    _aenderungen = db
        .tableUpdates(TableUpdateQuery.onAllTables([db.tiere, db.tierfunde]))
        .listen((_) => _vonAussen());
  }

  @override
  void dispose() {
    _fenster?.cancel();
    _aenderungen?.cancel();
    super.dispose();
  }

  /// Tiere oder Funde haben sich geändert, ohne dass es ein Befehl dieses
  /// Reiters war – meist die Tiersuche, die je Foto schreibt.
  ///
  /// **Gesammelt, nicht je Änderung** (#651). Jedes Laden liest alle
  /// sichtbaren Funde samt Einbettung und rechnet die Vorschläge neu, ein
  /// Vergleich jedes Fundes mit jedem. Lud der offene Reiter nach jedem
  /// Fund, rechnete er während der ganzen Suche ununterbrochen und nahm
  /// ihr die Rechenzeit. Jetzt wartet er [_fensterdauer] und lädt dann
  /// einmal den neuesten Stand; was während des Ladens kommt, wartet auf
  /// das nächste Fenster.
  void _vonAussen() {
    if (_eigene > 0 || _fenster != null) return;
    if (_laedt) {
      _aufgeschoben = true;
      return;
    }
    _fenster = Timer(_fensterdauer, () {
      _fenster = null;
      if (mounted) unawaited(_lade());
    });
  }

  /// Lädt sofort, falls Änderungen auf ihr Fenster warten – wenn der
  /// Reiter nach einer anderen Ansicht wieder vorn ist, in der vielleicht
  /// ein Tier umbenannt wurde.
  void _faelligesJetzt() {
    final f = _fenster;
    if (f == null || !mounted) return;
    f.cancel();
    _fenster = null;
    unawaited(_lade());
  }

  Future<void> _lade() async {
    if (_laedt) {
      _nochmal = true;
      return;
    }
    _laedt = true;
    _aufgeschoben = false;
    try {
      final stand = await ladeTierstand(_library);
      if (mounted) setState(() => _stand = stand);
    } finally {
      _laedt = false;
    }
    if (!mounted) return;
    if (_nochmal) {
      _nochmal = false;
      await _lade();
    } else if (_aufgeschoben) {
      _aufgeschoben = false;
      _vonAussen();
    }
  }

  /// Führt einen Befehl dieses Reiters aus und zeigt seine Wirkung
  /// gleich – wer benennt, soll nicht auf das Fenster aus [_vonAussen]
  /// warten.
  Future<void> _fuehreAus(Befehl<Object?> befehl) async {
    _eigene++;
    try {
      await _library.db.fuehreAus(befehl);
    } catch (e) {
      melde.fehler('$e');
    } finally {
      _eigene--;
    }
    if (!mounted) return;
    _fenster?.cancel();
    _fenster = null;
    await _lade();
  }

  void _starteSuche() {
    final t = AppTexte.of(context);
    final abweisung = _library.reiheAufgabeEin(
      schluessel: 'tiere',
      titel: t.tiereSucheTitel,
      leermeldung: t.tiereNichtsZuSuchen,
      rechenintensiv: true,
      strom: () => _library.auswertungen.backfillTiere(),
    );
    if (abweisung != null) melde.hinweis(abweisungstext(t, abweisung));
  }

  /// Fragt, wer das ist: ein vorhandenes Tier oder ein neuer Name. Gibt
  /// die Kennung zurück – ein neues Tier ist dann schon angelegt.
  Future<String?> _waehleTier() async {
    final stand = _stand;
    if (stand == null) return null;
    final wahl = await showDialog<({String? id, String? name})>(
      context: context,
      builder: (context) =>
          _TierWahl(tiere: stand.tiere, avatar: (tier) => _avatar(tier, 12)),
    );
    if (wahl == null) return null;
    if (wahl.id != null) return wahl.id;
    final name = wahl.name ?? '';
    if (name.isEmpty) return null;
    // Ein Name, den es schon gibt, meint dieses Tier.
    for (final tier in stand.tiere) {
      if (tier.name.toLowerCase() == name.toLowerCase()) return tier.id;
    }
    final id = const Uuid().v4();
    await _fuehreAus(TierAnlegen(id, name));
    return id;
  }

  Future<void> _benenne(List<String> fundIds) async {
    final tierId = await _waehleTier();
    if (tierId == null) return;
    await _fuehreAus(TierfundeZuordnen(fundIds, tierId));
  }

  Future<void> _oeffneFoto(TierfundData fund) async {
    final asset = await _library.db.assetById(fund.assetId);
    if (asset == null || !mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AssetViewerScreen(
          assets: [asset],
          initialIndex: 0,
          paths: _library.paths,
          db: _library.db,
          library: _library,
        ),
      ),
    );
    _faelligesJetzt();
  }

  Future<void> _oeffneTier(TierData tier) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          library: _library,
          startFilter: SearchFilters(tierIds: [tier.id]),
          titel: tier.name,
        ),
      ),
    );
    _faelligesJetzt();
  }

  Future<void> _tierMenue(TierData tier) async {
    final t = AppTexte.of(context);
    final stand = _stand;
    final aktion = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(tier.name),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'umbenennen'),
            child: Text(t.tiereUmbenennen),
          ),
          if ((stand?.tiere.length ?? 0) > 1)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'zusammen'),
              child: Text(t.tiereZusammenfuehrenMit),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'loeschen'),
            child: Text(t.tiereLoeschen),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (aktion) {
      case 'umbenennen':
        final name = await _frageName(tier.name);
        if (name != null && name != tier.name) {
          await _fuehreAus(TierUmbenennen(tier.id, name));
        }
      case 'zusammen':
        final ziel = await showDialog<TierData>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(t.tiereZusammenfuehrenMit),
            children: [
              for (final anderes in stand?.tiere ?? const <TierData>[])
                if (anderes.id != tier.id)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, anderes),
                    child: Text(anderes.name),
                  ),
            ],
          ),
        );
        if (ziel != null) {
          await _fuehreAus(
            TiereZusammenfuehren(behalten: ziel.id, entfernen: tier.id),
          );
        }
      case 'loeschen':
        final ja = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.tiereLoeschen),
            content: Text(t.tiereLoeschenText(tier.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t.allgAbbrechen),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(t.allgLoeschen),
              ),
            ],
          ),
        );
        if (ja == true) await _fuehreAus(TierLoeschen(tier.id));
    }
  }

  Future<String?> _frageName(String vorher) {
    final t = AppTexte.of(context);
    return frageNamen(
      context,
      titel: t.tiereUmbenennen,
      feldbeschriftung: t.allgName,
      vorgabe: vorher,
      uebernehmen: t.allgSpeichern,
    );
  }

  Widget _avatar(TierData tier, double radius) => Profilbild(
    datei: tier.titelbild == null
        ? null
        : _library.paths.absolute(tier.titelbild!),
    radius: radius,
    hintergrund: Colors.grey.shade800,
    symbolgroesse: radius * 0.8,
  );

  /// Ein Ausschnitt mit einem Menü beim Antippen.
  Widget _ausschnitt(
    TierfundData fund,
    List<PopupMenuEntry<VoidCallback>> Function() eintraege,
  ) {
    final t = AppTexte.of(context);
    final pfad = fund.ausschnitt;
    return SizedBox(
      width: 96,
      height: 96,
      child: PopupMenuButton<VoidCallback>(
        tooltip: '',
        onSelected: (aktion) => aktion(),
        itemBuilder: (_) => [
          ...eintraege(),
          PopupMenuItem(
            value: () => _oeffneFoto(fund),
            child: Text(t.tiereFotoOeffnen),
          ),
        ],
        child: pfad == null
            ? const ColoredBox(
                color: Colors.black26,
                child: Center(child: Icon(Icons.pets_outlined)),
              )
            : IgnorePointer(
                child: LocalImageTile(file: _library.paths.absolute(pfad)),
              ),
      ),
    );
  }

  List<PopupMenuEntry<VoidCallback>> _offeneEintraege(TierfundData fund) {
    final t = AppTexte.of(context);
    return [
      PopupMenuItem(
        value: () => _benenne([fund.id]),
        child: Text(t.tiereBenennen),
      ),
      PopupMenuItem(
        value: () => _fuehreAus(TierfundeBeiseitelegen([fund.id], true)),
        child: Text(t.tiereBeiseitelegen),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final stand = _stand;
    if (stand == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final theme = Theme.of(context);
    final nebentext = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final tiereNachId = {for (final tier in stand.tiere) tier.id: tier};
    final vorschlaegeJeTier = <String, List<TierfundData>>{};
    for (final MapEntry(key: fundId, value: v)
        in stand.vorschlaege.vorschlaege.entries) {
      final fund = stand.funde[fundId];
      if (fund == null || !tiereNachId.containsKey(v.tierId)) continue;
      vorschlaegeJeTier.putIfAbsent(v.tierId, () => []).add(fund);
    }
    final inGruppen = {for (final g in stand.vorschlaege.gruppen) ...g};
    final einzelne = [
      for (final f in stand.funde.values)
        if (f.tierId == null &&
            !stand.vorschlaege.vorschlaege.containsKey(f.id) &&
            !inGruppen.contains(f.id))
          f,
    ];
    final modell = _library.modelle.tierHalter.installiert;

    Widget titel(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
      child: Text(text, style: theme.textTheme.titleMedium),
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (_library.verbunden)
          Text(t.tiereAmServer, style: nebentext)
        else if (!modell)
          Text(t.tiereOhneModell, style: nebentext)
        else if (stand.offen > 0)
          Row(
            children: [
              Expanded(
                child: Text(t.tiereOffen(stand.offen), style: nebentext),
              ),
              const SizedBox(width: AppSpacing.md),
              FilledButton.tonal(
                onPressed: _starteSuche,
                child: Text(t.tiereJetztSuchen),
              ),
            ],
          ),
        if (stand.tiere.isEmpty && stand.funde.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Text(t.tiereLeer, textAlign: TextAlign.center),
          ),
        if (stand.tiere.isNotEmpty) ...[
          titel(t.tiereBenannt),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.lg,
            children: [
              for (final tier in stand.tiere)
                InkWell(
                  key: ValueKey(tier.id),
                  onTap: () => _oeffneTier(tier),
                  onLongPress: () => _tierMenue(tier),
                  onSecondaryTap: () => _tierMenue(tier),
                  child: SizedBox(
                    width: 104,
                    child: Column(
                      children: [
                        _avatar(tier, 40),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          tier.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          t.tiereFotos(stand.anzahlen[tier.id] ?? 0),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        for (final MapEntry(key: tierId, value: funde)
            in vorschlaegeJeTier.entries) ...[
          Row(
            children: [
              Expanded(child: titel(t.tiereIstEs(tiereNachId[tierId]!.name))),
              TextButton(
                onPressed: () => _fuehreAus(
                  TierfundeZuordnen([for (final f in funde) f.id], tierId),
                ),
                child: Text(t.tiereAlleBestaetigen),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final f in funde)
                _ausschnitt(
                  f,
                  () => [
                    PopupMenuItem(
                      value: () =>
                          _fuehreAus(TierfundeZuordnen([f.id], tierId)),
                      child: Text(t.tiereDasIst(tiereNachId[tierId]!.name)),
                    ),
                    ..._offeneEintraege(f),
                  ],
                ),
            ],
          ),
        ],
        if (stand.vorschlaege.gruppen.isNotEmpty) ...[
          titel(t.tiereGruppen),
          for (final gruppe in stand.vorschlaege.gruppen)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final id in gruppe)
                        if (stand.funde[id] case final f?)
                          _ausschnitt(f, () => _offeneEintraege(f)),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => _benenne(gruppe),
                        child: Text(t.tiereBenennen),
                      ),
                      TextButton(
                        onPressed: () =>
                            _fuehreAus(TierfundeBeiseitelegen(gruppe, true)),
                        child: Text(t.tiereBeiseitelegen),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
        if (einzelne.isNotEmpty) ...[
          titel(t.tiereEinzelne),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final f in einzelne.take(_hoechstensEinzelne))
                _ausschnitt(f, () => _offeneEintraege(f)),
            ],
          ),
          if (einzelne.length > _hoechstensEinzelne)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                t.tiereWeitere(einzelne.length - _hoechstensEinzelne),
                style: nebentext,
              ),
            ),
        ],
        if (stand.beiseite.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(t.tiereBeiseitegelegt(stand.beiseite.length)),
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final f in stand.beiseite.take(_hoechstensEinzelne))
                    _ausschnitt(
                      f,
                      () => [
                        PopupMenuItem(
                          value: () =>
                              _fuehreAus(TierfundeBeiseitelegen([f.id], false)),
                          child: Text(t.tiereZurueckholen),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

/// „Wer ist das?“ – ein vorhandenes Tier oder ein neuer Name.
///
/// Ein eigenes Widget, weil es sein Eingabefeld besitzt: Gäbe der Aufrufer
/// den Controller frei, sobald `showDialog` zurückkehrt, baute die
/// Ausblendung das Feld noch einmal mit einem freigegebenen Controller.
class _TierWahl extends StatefulWidget {
  const _TierWahl({required this.tiere, required this.avatar});

  final List<TierData> tiere;
  final Widget Function(TierData tier) avatar;

  @override
  State<_TierWahl> createState() => _TierWahlState();
}

class _TierWahlState extends State<_TierWahl> {
  final _eingabe = TextEditingController();

  @override
  void dispose() {
    _eingabe.dispose();
    super.dispose();
  }

  void _neu() => Navigator.pop(context, (id: null, name: _eingabe.text.trim()));

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.tiereWerIstDas),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.tiere.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tier in widget.tiere)
                      ActionChip(
                        avatar: widget.avatar(tier),
                        label: Text(tier.name),
                        onPressed: () =>
                            Navigator.pop(context, (id: tier.id, name: null)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              TextField(
                controller: _eingabe,
                contextMenuBuilder: einfuegbaresMenue,
                autofocus: true,
                decoration: InputDecoration(labelText: t.tiereNeuerName),
                onSubmitted: (_) => _neu(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(onPressed: _neu, child: Text(t.allgUebernehmen)),
      ],
    );
  }
}
