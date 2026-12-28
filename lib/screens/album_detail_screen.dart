import 'package:teilen_ui/beschriftungen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:teilen_ui/geteilte_alben.dart';

import '../l10n/app_localizations.dart';
import 'albumvorschlaege_screen.dart';

import 'package:kern/db/database.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:intl/intl.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:kern/services/sortierung.dart';
import '../state/library_state.dart';
import '../widgets/exportlauf_dialog.dart';
import '../widgets/fotobuch_export.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/pin_dialogs.dart';
import '../widgets/rasterbedienung.dart';
import '../widgets/namens_dialog.dart';
import '../widgets/selection_action_bar.dart';
import '../widgets/sortierungswahl.dart';
import '../widgets/zusammenfuegen_dialog.dart';
import 'asset_viewer_screen.dart';
import 'aufnahmen_waehlen_screen.dart';
import '../services/meldungsdienst.dart';
import '../widgets/stromhalter.dart';
import 'karte/kartenfilter.dart';

class AlbumDetailScreen extends StatefulWidget {
  final LibraryState library;
  final String albumId;
  final String albumName;

  const AlbumDetailScreen({
    super.key,
    required this.library,
    required this.albumId,
    required this.albumName,
  });

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen>
    with Rasterbedienung<AlbumDetailScreen, AssetData> {
  final Set<String> _selected = {};

  /// Siehe [Stromhalter]: sonst eine frische Abfrage bei jedem Neubau, und
  /// die löst hier jeder Pfeiltastendruck und jeder Klick in der
  /// Mehrfachauswahl aus.
  final _albumstrom = Stromhalter<List<AssetData>>();

  /// Das Album selbst – Name, Beschreibung und Sortierung, auch wenn ein
  /// anderes Gerät sie ändert (#542).
  final _albumdaten = Stromhalter<AlbumData?>();

  /// Siehe [Rasterbedienung]: Beim Tastendruck gibt es weder den Datenstrom
  /// noch die Constraints, beides wird deshalb beim Bauen festgehalten.
  List<AssetData> _geladen = const [];
  int _spalten = 1;

  @override
  Set<String> get auswahl => _selected;

  @override
  AppDatabase get rasterDb => widget.library.db;

  @override
  StoragePaths get rasterPfade => widget.library.paths;

  @override
  List<AssetData> get rasterAssets => _geladen;

  @override
  String rasterKennung(AssetData zeile) => zeile.id;

  @override
  ({bool favorit, String? farbe}) rasterMerkmale(AssetData zeile) =>
      (favorit: zeile.isFavorite, farbe: zeile.colorLabel);

  @override
  int get rasterSpalten => _spalten;

  @override
  void rasterOeffne(AssetData asset) {
    final index = _geladen.indexWhere((a) => a.id == asset.id);
    if (index >= 0) _openViewer(_geladen, index);
  }

  /// Siehe [Rasterbedienung.rasterUmschalten]: Der Anker gehoert dazu.
  void _toggle(String id) => rasterUmschalten(id);

  void _openViewer(List<AssetData> assets, int index) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AssetViewerScreen(
          assets: assets,
          initialIndex: index,
          paths: widget.library.paths,
          db: widget.library.db,
          library: widget.library,
          onToggleFavorite: (a) =>
              widget.library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
          onDelete: (a) async {
            await widget.library.db.fuehreAus(
              AusAlbumNehmen(widget.albumId, [a.id]),
            );
            await widget.library.db.fuehreAus(InDenPapierkorb([a.id]));
          },
          // „Rückgängig“ nach der Taste ⌫ legt es auch wieder ins Album.
          onRestore: (a) async {
            await widget.library.db.fuehreAus(AusDemPapierkorb([a.id]));
            await widget.library.db.fuehreAus(
              AlbumFuellen(widget.albumId, [a.id]),
            );
          },
          onLock: (a) async {
            if (await ensureVaultUnlocked(context, widget.library)) {
              await widget.library.lockAsset(a);
            }
          },
        ),
      ),
    );
  }

  /// Entfernt die Auswahl aus dem Album UND verschiebt sie in den
  /// Papierkorb – dieselbe Doppelbedeutung von "Löschen" wie beim
  /// Einzelfoto in der Vollbildansicht (siehe [_openViewer]'s `onDelete`).
  Future<void> _deleteSelected() async {
    final ids = _selected.toList();
    final confirmed = await confirmDialog(
      context,
      AppTexte.of(context).albumFotosLoeschenTitel(ids.length),
      AppTexte.of(context).albumFotosLoeschenText,
    );
    if (!confirmed) return;
    // Ein Befehl für alle, nicht einer je Foto (#536): Jeder einzelne war
    // eine eigene Schreibrunde samt Neuaufbau des Albums – und verbunden ein
    // eigener Befehl an den Server.
    await widget.library.db.fuehreAus(AusAlbumNehmen(widget.albumId, ids));
    await widget.library.db.fuehreAus(InDenPapierkorb(ids));
    if (mounted) setState(_selected.clear);
  }

  /// Das Album selbst; die Fotos darin bleiben in der Bibliothek.
  ///
  /// Bis #491 ging das am Rechner nur bei intelligenten Alben. Derselbe
  /// Befehl wie beim Verwerfen eines eben angelegten Albums: Server und
  /// Geräte kennen ihn seit jeher. Teilungen und Regeln eines gelöschten
  /// Albums überspringt der Server.
  Future<void> _albumLoeschen() async {
    final t = AppTexte.of(context);
    final verbunden = widget.library.abgleich?.verbindung != null;
    if (!await confirmDialog(
      context,
      t.albumLoeschen,
      verbunden
          ? t.albumLoeschenFrageGeteilt(widget.albumName)
          : t.albumLoeschenFrage(widget.albumName),
      bestaetigen: t.albumLoeschen,
    )) {
      return;
    }
    await widget.library.db.fuehreAus(
      AusAlbumNehmen(widget.albumId, const [], albumLoeschen: true),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _exportAlbum(
    BuildContext context,
    List<AssetData> assets,
  ) async {
    final destination = await FilePicker.getDirectoryPath(
      dialogTitle: AppTexte.of(context).albumZielordner(widget.albumName),
    );
    if (destination == null || !context.mounted) return;

    await exportiereMitFortschritt(
      context,
      widget.library,
      assets,
      destination,
    );
  }

  /// Waehlt Aufnahmen aus der Bibliothek und legt sie ins Album.
  ///
  /// Der Waehler kennt keinen Zeitraum – ein Album ist eine Sammlung und
  /// keine Zeitspanne, deshalb steht er von Anfang an auf der ganzen
  /// Bibliothek.
  Future<void> _fotosHinzufuegen(List<AssetData> vorhanden) async {
    final vorher = {for (final a in vorhanden) a.id};
    final gewaehlt = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => AufnahmenWaehlenScreen(
          library: widget.library,
          titel: AppTexte.of(context).albumFotosWaehlenTitel(widget.albumName),
          vorhanden: vorher,
        ),
      ),
    );
    if (gewaehlt == null || !mounted) return;
    final dazu = gewaehlt.difference(vorher).toList();
    final weg = vorher.difference(gewaehlt);
    if (dazu.isNotEmpty) {
      await widget.library.db.fuehreAus(AlbumFuellen(widget.albumId, dazu));
    }
    // Abwaehlen zaehlt auch: Der Waehler zeigt das Vorhandene angehakt,
    // und ein entferntes Haekchen ist eine Ansage. Wie beim Hinzufuegen
    // ein Befehl fuer alle.
    if (weg.isNotEmpty) {
      await widget.library.db.fuehreAus(
        AusAlbumNehmen(widget.albumId, weg.toList()),
      );
    }
  }

  /// Die Beschreibung des Albums (#542); leer nimmt sie weg.
  Future<void> _beschreibungBearbeiten(AlbumData? album) async {
    final t = AppTexte.of(context);
    final alt = album?.beschreibung;
    final neu = await frageNamen(
      context,
      titel: t.albumBeschreibungBearbeiten,
      feldbeschriftung: t.albumBeschreibung,
      vorgabe: alt ?? '',
      mehrzeilig: true,
      leerErlaubt: true,
    );
    if (neu == null || neu == (alt ?? '')) return;
    final db = widget.library.db;
    await db.fuehreAus(AlbumBeschreibungSetzen(widget.albumId, neu));
    melde.erfolg(
      t.albumBeschreibungGeaendert,
      aktion: (
        beschriftung: t.allgRueckgaengig,
        beiDruck: () =>
            db.fuehreAus(AlbumBeschreibungSetzen(widget.albumId, alt)),
      ),
    );
  }

  /// Wie die Fotos stehen (#542) – für alle Geräte und den Browser, nicht
  /// nur hier: Die Wahl gehört zum Album.
  Future<void> _sortierungSetzen(Rastersortierung? r) async {
    final t = AppTexte.of(context);
    await widget.library.db.fuehreAus(
      AlbumSortierungSetzen(widget.albumId, Albumsortierung.alsWert(r)),
    );
    if (r == null) melde.hinweis(t.albumReihenfolgeZiehen);
  }

  /// Zieht [bewegt] (in der gezeigten Reihenfolge) auf das Foto [ziel] –
  /// nach vorn gezogen davor, nach hinten gezogen dahinter. Nur die
  /// gezogenen bekommen eine neue Stelle ([neueStellen]); „Rückgängig“
  /// setzt genau diese zurück.
  Future<void> _verschiebe(List<String> bewegt, String ziel) async {
    final t = AppTexte.of(context);
    final db = widget.library.db;
    final reihe = [for (final a in _geladen) a.id];
    final von = reihe.indexOf(bewegt.first);
    final nach = reihe.indexOf(ziel);
    if (von < 0 || nach < 0) return;
    String? vor = ziel;
    if (von < nach) {
      vor = null;
      for (final id in reihe.skip(nach + 1)) {
        if (!bewegt.contains(id)) {
          vor = id;
          break;
        }
      }
    }
    final stellen = await db.albumStellen(widget.albumId);
    final neu = neueStellen(
      reihe: reihe,
      stellen: stellen,
      bewegt: bewegt,
      vor: vor,
    );
    if (neu.isEmpty) return;
    final alt = {for (final id in neu.keys) id: stellen[id]};
    await db.fuehreAus(AlbumReihenfolgeSetzen(widget.albumId, neu));
    melde.erfolg(
      t.albumReihenfolgeGeaendert,
      aktion: (
        beschriftung: t.allgRueckgaengig,
        beiDruck: () =>
            db.fuehreAus(AlbumReihenfolgeSetzen(widget.albumId, alt)),
      ),
    );
  }

  /// Eine Kachel, die sich in der eigenen Reihenfolge ziehen lässt. Ist
  /// sie ausgewählt, geht die ganze Auswahl mit.
  Widget _ziehbar(AssetData asset, Widget kachel) {
    final daten = _selected.contains(asset.id) && _selected.length > 1
        ? [
            for (final a in _geladen)
              if (_selected.contains(a.id)) a.id,
          ]
        : [asset.id];
    return DragTarget<List<String>>(
      onWillAcceptWithDetails: (d) => !d.data.contains(asset.id),
      onAcceptWithDetails: (d) => _verschiebe(d.data, asset.id),
      builder: (context, kandidaten, _) => Draggable<List<String>>(
        data: daten,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(4),
          clipBehavior: Clip.antiAlias,
          child: SizedBox.square(
            dimension: 96,
            child: AssetThumbnailTile(
              asset: Rasterzeile.aus(asset),
              paths: widget.library.paths,
              onTap: () {},
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: kachel),
        child: kandidaten.isEmpty
            ? kachel
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 3,
                  ),
                ),
                child: kachel,
              ),
      ),
    );
  }

  Future<void> _titelbildSetzen(String assetId) async {
    await widget.library.db.fuehreAus(
      AlbumTitelbildSetzen(widget.albumId, assetId),
    );
    if (!mounted) return;
    melde.hinweis(AppTexte.of(context).albumTitelbildGesetzt);
    setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AlbumData?>(
      stream: _albumdaten.hole(
        widget.albumId,
        () => widget.library.db.watchAlbum(widget.albumId),
      ),
      builder: (context, albumSchnappschuss) =>
          _baue(context, albumSchnappschuss.data),
    );
  }

  Widget _baue(BuildContext context, AlbumData? album) {
    // Das Album eines Fotorituals (#725) zeigt seine Fotos als Reihe: vom
    // ersten Termin an, mit dem Datum unter jedem Bild. Angelegt wird das
    // Ritual in der Handy-App.
    final ritual = Fotoritual.aus(album?.ritual);
    final eigene =
        ritual == null && Albumsortierung.istEigene(album?.sortierung);
    final beschreibung = album?.beschreibung;
    return StreamBuilder<List<AssetData>>(
      stream: _albumstrom.hole(
        widget.albumId,
        () => widget.library.db.watchAlbumAssets(widget.albumId),
      ),
      builder: (context, snapshot) {
        var assets = snapshot.data ?? [];
        if (ritual != null) {
          assets = [...assets]
            ..sort((a, b) => a.fileCreatedAt.compareTo(b.fileCreatedAt));
        }
        _geladen = assets;
        return Scaffold(
          appBar: AppBar(
            title: Text(album?.name ?? widget.albumName),
            actions: [
              // Wie die Fotos stehen – auch von Hand (#542).
              Sortierungswahl(
                gewaehlt: Albumsortierung.raster(album?.sortierung),
                beiWahl: _sortierungSetzen,
                ohneSortierung: (
                  name: AppTexte.of(context).albumEigeneReihenfolge,
                  symbol: Icons.drag_indicator,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.notes),
                tooltip: AppTexte.of(context).albumBeschreibungBearbeiten,
                onPressed: () => _beschreibungBearbeiten(album),
              ),
              // Aus dem Album heraus, nicht nur von aussen ueber "Zu
              // Album hinzufuegen": Wer ein Album offen hat und es
              // fuellen will, sucht den Knopf hier.
              IconButton(
                icon: const Icon(Icons.add_photo_alternate_outlined),
                tooltip: AppTexte.of(context).albumFotosHinzufuegen,
                onPressed: () => _fotosHinzufuegen(assets),
              ),
              // Was sonst noch dazu passt (#602) – nach Bild, Zeit und
              // Personen. Braucht Bildvektoren, aber nicht das Modell: Im
              // verbundenen Betrieb rechnet sie der Server.
              if (assets.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.auto_awesome_outlined),
                  tooltip: AppTexte.of(context).albumVorschlaegeOeffnen,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AlbumvorschlaegeScreen(
                        library: widget.library,
                        albumId: widget.albumId,
                        albumName: album?.name ?? widget.albumName,
                      ),
                    ),
                  ),
                ),
              if (_selected.length == 1)
                IconButton(
                  icon: const Icon(Icons.image_outlined),
                  tooltip: AppTexte.of(context).albumTitelbildSetzen,
                  onPressed: () => _titelbildSetzen(_selected.first),
                ),
              if (assets.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.map_outlined),
                  tooltip: AppTexte.of(context).karteAufKarteZeigen,
                  onPressed: () => zeigeAufKarte(
                    context,
                    widget.library,
                    auswahl: Kartenauswahl.album,
                    name: widget.albumName,
                    ids: [for (final a in assets) a.id],
                  ),
                ),
              if (assets.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.menu_book_outlined),
                  tooltip: AppTexte.of(context).fotobuchAlsPdf,
                  onPressed: () => fotobuchExportieren(
                    context,
                    widget.library,
                    assets,
                    titel: widget.albumName,
                    dateiname: mitPdfEndung(dateinameAus(widget.albumName)),
                  ),
                ),
              if (assets.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: AppTexte.of(context).albumExportieren,
                  onPressed: () => _exportAlbum(context, assets),
                ),
              // Mit anderen Konten des Servers teilen (#105, #289) – nur in
              // einer verbundenen Bibliothek; das Album liegt dort.
              if (widget.library.abgleich?.verbindung case final v?) ...[
                // Was die anderen dazu sagen (#297) – sobald es geteilt ist.
                Beschriftungsknopf(
                  ort: Aktivitaetsort.besitzer(v, widget.albumId),
                ),
                Kommentarknopf(
                  ort: Aktivitaetsort.besitzer(v, widget.albumId),
                  nurWennGeteilt: true,
                ),
                // Füllt sich selbst mit Fotos bestimmter Personen (#298).
                Albumregelknopf(
                  verbindung: v,
                  albumId: widget.albumId,
                  titel: widget.albumName,
                ),
                IconButton(
                  icon: const Icon(Icons.group_add_outlined),
                  tooltip: teilenTexte(context).kontenTeilen,
                  onPressed: () => mitKontenTeilen(
                    context,
                    v,
                    albumId: widget.albumId,
                    titel: widget.albumName,
                  ),
                ),
              ],
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: AppTexte.of(context).albumLoeschen,
                onPressed: _albumLoeschen,
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ritual != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event_repeat_outlined, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          ritualText(context, ritual),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              if (beschreibung != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: SelectableText(
                    beschreibung,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              Expanded(
                child: _raster(context, assets, eigene, reihe: ritual != null),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _raster(
    BuildContext context,
    List<AssetData> assets,
    bool eigene, {
    bool reihe = false,
  }) {
    return assets.isEmpty
        ? Center(child: Text(AppTexte.of(context).albumLeer))
        : mitTastatur(
            kind: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    _spalten = flachesRasterSpalten(
                      constraints.maxWidth,
                      seitenpolster: AppSpacing.md * 2,
                    );
                    return GridView.builder(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      // Dieselben Spalten wie sonst, damit die Pfeiltasten
                      // stimmen; in der Reihe nur höher, fürs Datum.
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 160,
                        mainAxisSpacing: reihe ? 8 : 4,
                        crossAxisSpacing: 4,
                        childAspectRatio: reihe ? 0.8 : 1,
                      ),
                      itemCount: assets.length,
                      itemBuilder: (context, index) {
                        final asset = assets[index];
                        final kachel = AssetThumbnailTile(
                          asset: Rasterzeile.aus(asset),
                          paths: widget.library.paths,
                          selected: _selected.contains(asset.id),
                          onLongPress: () => _toggle(asset.id),
                          onTap: () => rasterKlick(asset),
                        );
                        final gerahmt = asset.id == aktiveKachel
                            ? AktiveKachelRahmen(child: kachel)
                            : kachel;
                        if (reihe) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: gerahmt),
                              const SizedBox(height: 4),
                              Text(
                                // Mit Jahr: Eine Reihe läuft oft über Jahre.
                                DateFormat.yMMMd(
                                  Localizations.localeOf(
                                    context,
                                  ).toLanguageTag(),
                                ).format(asset.fileCreatedAt.toLocal()),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          );
                        }
                        return eigene ? _ziehbar(asset, gerahmt) : gerahmt;
                      },
                    );
                  },
                ),
                if (_selected.isNotEmpty)
                  SelectionActionBar(
                    count: _selected.length,
                    onClear: () => setState(_selected.clear),
                    // Angaben übertragen (#511): kopieren nur bei genau einem
                    // Foto, übertragen nur, wenn etwas kopiert wurde.
                    onAngabenKopieren: _selected.length == 1
                        ? () => angabenKopieren(
                            context,
                            widget.library,
                            _selected.single,
                          )
                        : null,
                    onAngabenUebertragen: widget.library.kopierteAngaben != null
                        ? () async {
                            final ok = await runAngabenUebertragen(
                              context,
                              widget.library,
                              _selected.toList(),
                            );
                            if (mounted && ok) setState(_selected.clear);
                          }
                        : null,
                    onCompare: vergleichsAktion(
                      context,
                      widget.library,
                      _selected.toList(),
                    ),
                    onCollage: collageAktion(
                      context,
                      widget.library,
                      _selected.toList(),
                      danach: () {
                        if (mounted) setState(_selected.clear);
                      },
                    ),
                    onZusammenfuegen: zusammenfuegenAktion(
                      context,
                      widget.library,
                      _selected.toList(),
                      danach: () {
                        if (mounted) setState(_selected.clear);
                      },
                    ),
                    onCreateVariants: _selected.length >= 2
                        ? () async {
                            final erstellt = await runBatchCreateVariantsDialog(
                              context,
                              widget.library,
                              _selected.toList(),
                            );
                            if (mounted && erstellt) {
                              setState(_selected.clear);
                            }
                          }
                        : null,

                    onPasteDevelop: widget.library.hatKopierteEntwicklung
                        ? () async {
                            await runBatchPasteDevelop(
                              context,
                              widget.library,
                              _selected.toList(),
                            );

                            if (mounted) setState(_selected.clear);
                          }
                        : null,
                    onApplyPreset: () => runBatchApplyPreset(
                      context,
                      widget.library,
                      _selected.toList(),
                    ),
                    onArchive: () async {
                      await runBatchArchiv(
                        widget.library,
                        _selected.toList(),
                        texte: AppTexte.of(context),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onFavorite: () async {
                      await runBatchFavorite(
                        widget.library,
                        _selected.toList(),
                        texte: AppTexte.of(context),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onAddToAlbum: () async {
                      await runBatchAddToAlbumDialog(
                        context,
                        widget.library,
                        _selected.toList(),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onTag: () async {
                      await runBatchTagDialog(
                        context,
                        widget.library,
                        _selected.toList(),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onSetRating: () async {
                      await runBatchSetRating(
                        context,
                        widget.library,
                        _selected.toList(),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onSetColorLabel: () async {
                      await runBatchSetColorLabel(
                        context,
                        widget.library,
                        _selected.toList(),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onEditMetadata: () async {
                      await runBatchEditMetadataDialog(
                        context,
                        widget.library,
                        _selected.toList(),
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onExport: () async {
                      final selectedAssets = assets
                          .where((a) => _selected.contains(a.id))
                          .toList();
                      await runBatchExport(
                        context,
                        widget.library,
                        selectedAssets,
                      );
                      if (mounted) setState(_selected.clear);
                    },
                    onDelete: _deleteSelected,
                  ),
              ],
            ),
          );
  }
}

/// Ein Fotoritual in Worten, für den Kopf seines Albums (#725).
String ritualText(BuildContext context, Fotoritual r) {
  final t = AppTexte.of(context);
  final sprache = Localizations.localeOf(context).toLanguageTag();
  final uhrzeit = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: r.stunde, minute: r.minute),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  switch (r.rhythmus) {
    case Ritualrhythmus.woche:
      if (r.wochentage.length == 7) return t.albumRitualTaeglich(uhrzeit);
      final format = r.wochentage.length == 1
          ? DateFormat.EEEE(sprache)
          : DateFormat.E(sprache);
      // Der 1. Januar 2024 war ein Montag.
      final tage = [
        for (final w in r.wochentage) format.format(DateTime(2024, 1, w)),
      ];
      return t.albumRitualWoche(tage.join(', '), uhrzeit);
    case Ritualrhythmus.monat:
      return t.albumRitualMonat(r.tag, uhrzeit);
    case Ritualrhythmus.jahr:
      return t.albumRitualJahr(
        DateFormat.MMMMd(sprache).format(DateTime(2024, r.monat, r.tag)),
        uhrzeit,
      );
  }
}
