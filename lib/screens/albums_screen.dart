import 'package:flutter/material.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:uuid/uuid.dart';

import 'package:kern/db/database.dart';
import '../l10n/app_localizations.dart';
import '../widgets/namens_dialog.dart' show MitTextsteuerung;
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'package:kern/db/rasterzeile.dart';
import '../widgets/albenordnung.dart';
import '../widgets/asset_thumbnail_tile.dart';
import 'package:kern/services/search_filters.dart';
import '../widgets/selection_action_bar.dart' show confirmDialog;
import 'album_detail_screen.dart';
import 'geteilt_rechner.dart';
import 'search_screen.dart';
import '../widgets/einfuegbares_menue.dart';
import '../widgets/stromhalter.dart';

class AlbumsScreen extends StatefulWidget {
  final LibraryState library;
  const AlbumsScreen({super.key, required this.library});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  LibraryState get library => widget.library;

  /// Zählt jede Rückkehr aus einem Album mit. Die Kacheln holen ihr
  /// Titelbild nur einmal, und der Strom der Alben liest nur die Tabelle
  /// der Alben – was im Album geschah (Fotos hinzugefügt, das Titelbild
  /// gelöscht), meldet er nicht. Vorher blieb so das Platzhaltersymbol
  /// stehen oder ein Foto aus dem Papierkorb (#433).
  int _stand = 0;

  /// Die Albenordner (#542) – einmal geholt, nicht bei jedem Neubau.
  late final Stream<List<AlbumOrdnerData>> _ordner = library.db
      .watchAlbumOrdner();

  /// Siehe [Stromhalter]: Im `build` erzeugt, kündigte jeder Neuaufbau –
  /// auch jeder [_stand] – beide Abos; die neuen bildeten alle Zeilen noch
  /// einmal ab und bauten die Kacheln ein zweites Mal. Der innere Strom
  /// entstand sogar bei jeder Meldung des äusseren neu (#536).
  final _alben = Stromhalter<List<AlbumData>>();
  final _gespeicherte = Stromhalter<List<SavedSearchData>>();

  Future<void> _createAlbum(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      // Die Steuerung gehört dem Fenster, nicht diesem Aufruf – siehe
      // [MitTextsteuerung].
      builder: (context) => MitTextsteuerung(
        builder: (context, ctrl) => AlertDialog(
          title: Text(AppTexte.of(context).albumNeu),
          content: TextField(
            contextMenuBuilder: einfuegbaresMenue,
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: AppTexte.of(context).albumName,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppTexte.of(context).allgAbbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, ctrl.text.trim()),
              child: Text(AppTexte.of(context).allgErstellen),
            ),
          ],
        ),
      ),
    );
    if (name != null && name.isNotEmpty) {
      await library.db.fuehreAus(
        AlbumAnlegen(const Uuid().v4(), name, DateTime.now()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'albenOrdnerNeu',
            tooltip: AppTexte.of(context).albenOrdnerNeu,
            onPressed: () => ordnerAnlegen(context, library.db),
            child: const Icon(Icons.create_new_folder_outlined),
          ),
          const SizedBox(height: AppSpacing.md),
          FloatingActionButton.extended(
            heroTag: 'albumNeu',
            onPressed: () => _createAlbum(context),
            icon: const Icon(Icons.add),
            label: Text(AppTexte.of(context).albumNeu),
          ),
        ],
      ),
      body: StreamBuilder<List<AlbumData>>(
        stream: _alben.hole(library.db, library.db.watchAlbums),
        builder: (context, alben) {
          return StreamBuilder<List<AlbumOrdnerData>>(
            stream: _ordner,
            builder: (context, ordnerSchnappschuss) =>
                StreamBuilder<List<SavedSearchData>>(
                  stream: _gespeicherte.hole(
                    library.db,
                    library.db.watchSavedSearches,
                  ),
                  builder: (context, gespeicherte) {
                    final albums = alben.data ?? const <AlbumData>[];
                    final ordner =
                        ordnerSchnappschuss.data ?? const <AlbumOrdnerData>[];
                    final abschnitte = albenAbschnitte(albums, ordner);
                    final klug = gespeicherte.data ?? const <SavedSearchData>[];
                    // Was andere Konten mit diesem teilen (#289) – nur mit Server.
                    final zugang = teilungszugang(library);
                    final leer = Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(AppTexte.of(context).albenLeer),
                          const SizedBox(height: AppSpacing.md),
                          // Auch hier: sagen, wo das Fehlende herkommt.
                          Text(
                            AppTexte.of(context).albenIntelligentWoher,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                    if (albums.isEmpty &&
                        klug.isEmpty &&
                        ordner.isEmpty &&
                        zugang == null) {
                      return Center(child: leer);
                    }
                    Future<void> oeffneAlbum(String id, String name) async {
                      // Neue Beiträge darin sind damit gesehen (#295).
                      await beitraegeGesehen(zugang?.verbindung, id);
                      if (!context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AlbumDetailScreen(
                            library: library,
                            albumId: id,
                            albumName: name,
                          ),
                        ),
                      );
                      if (mounted) setState(() => _stand++);
                    }

                    return CustomScrollView(
                      slivers: [
                        // Neues von der Familie (#721), mit den Beiträgen
                        // anderer in eigenen Alben (#295).
                        NeuesVonDerFamilie(zugang: zugang, oeffne: oeffneAlbum),
                        if (albums.isEmpty && klug.isEmpty && ordner.isEmpty)
                          SliverToBoxAdapter(child: Center(child: leer)),
                        // Die intelligenten Alben zuerst: Sie sind die kleinere
                        // Gruppe und wuerden unter zwanzig gewoehnlichen Alben
                        // nicht mehr gefunden. Ueberschriften nur, wenn es
                        // wirklich zwei Gruppen gibt - eine einzelne
                        // Ueberschrift ueber allem sagt nichts.
                        if (klug.isNotEmpty) ...[
                          if (albums.isNotEmpty)
                            _Abschnitt(AppTexte.of(context).albenIntelligente),
                          _Kachelfeld(
                            anzahl: klug.length,
                            bauen: (context, i) => _IntelligentesAlbum(
                              eintrag: klug[i],
                              library: library,
                            ),
                          ),
                        ],
                        // Oben die Alben ohne Ordner, dann jeder Ordner als
                        // eigener Abschnitt (#542). Die Überschrift oben nur, wenn
                        // es etwas zu unterscheiden gibt – und als Ziel, um ein
                        // Album aus einem Ordner herauszuziehen.
                        for (final abschnitt in abschnitte)
                          if (abschnitt.ordner != null ||
                              abschnitt.alben.isNotEmpty) ...[
                            if (abschnitt.ordner != null ||
                                klug.isNotEmpty ||
                                ordner.isNotEmpty)
                              Ordnerkopf(
                                db: library.db,
                                abschnitte: abschnitte,
                                ordner: abschnitt.ordner,
                                titel:
                                    abschnitt.ordner?.name ??
                                    AppTexte.of(context).albenGewoehnliche,
                              ),
                            if (abschnitt.alben.isEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: AppSpacing.sm,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: Text(
                                    AppTexte.of(context).albenOrdnerLeer,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              )
                            else
                              _Kachelfeld(
                                anzahl: abschnitt.alben.length,
                                bauen: (context, i) {
                                  final album = abschnitt.alben[i];
                                  return ZiehbaresAlbum(
                                    // Nach dem Album und nicht nach der Stelle: Ein
                                    // neues Album oben verschob sonst alle
                                    // Titelbilder (#433).
                                    key: ValueKey(album.id),
                                    db: library.db,
                                    abschnitte: abschnitte,
                                    album: album,
                                    child: _Albumkachel(
                                      album: album,
                                      stand: _stand,
                                      library: library,
                                      onTippen: () =>
                                          oeffneAlbum(album.id, album.name),
                                      menue: AlbumOrdnerMenue(
                                        db: library.db,
                                        abschnitte: abschnitte,
                                        album: album,
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        GeteilteAlben(
                          zugang: zugang,
                          raster: _Kachelfeld.raster,
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 140)),
                      ],
                    );
                  },
                ),
          );
        },
      ),
    );
  }
}

/// Eine Abschnittsueberschrift zwischen zwei Kachelfeldern.
class _Abschnitt extends StatelessWidget {
  const _Abschnitt(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        0,
      ),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// Das Kachelraster – einmal fuer beide Albumarten, damit sie gleich
/// aussehen und gleich gross sind.
class _Kachelfeld extends StatelessWidget {
  const _Kachelfeld({required this.anzahl, required this.bauen});
  final int anzahl;
  final Widget Function(BuildContext, int) bauen;

  /// Auch für die geteilten Alben, damit alle Kacheln gleich gross sind.
  static const raster = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 220,
    mainAxisSpacing: 16,
    crossAxisSpacing: 16,
    childAspectRatio: 1.1,
  );

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    sliver: SliverGrid(
      gridDelegate: raster,
      delegate: SliverChildBuilderDelegate(bauen, childCount: anzahl),
    ),
  );
}

/// Ein intelligentes Album – eine gespeicherte Suche als Kachel.
///
/// **Warum das eine Kachel im Albenreiter ist.** Gespeicherte Suchen gab
/// es laengst, sichtbar aber nur als Chip-Reihe UNTER dem Suchfeld –
/// also erst, wenn man ohnehin schon in der Suche stand. Wer im
/// Albenreiter nach einem intelligenten Album sah, fand nichts, und
/// nichts sagte ihm, dass es so etwas gibt.
///
/// **Und warum das Antippen in die Suche fuehrt statt in eine eigene
/// Ansicht.** Ein intelligentes Album IST die Suche; seine Treffer
/// entstehen jedes Mal neu. Die Trefferansicht gibt es dort schon,
/// samt Mehrfachauswahl, Reihenfolge und allen Sammelaktionen – ein
/// vierter Nachbau (Zeitleiste, Album, Suche) waere ein vierter Ort, an
/// dem dieselben Fehler entstehen. Der Nebeneffekt ist der eigentliche
/// Gewinn: Man kann darin weitersuchen.
class _IntelligentesAlbum extends StatelessWidget {
  const _IntelligentesAlbum({required this.eintrag, required this.library});

  final SavedSearchData eintrag;
  final LibraryState library;

  Future<void> _loeschen(BuildContext context) async {
    final t = AppTexte.of(context);
    if (!await confirmDialog(
      context,
      t.albumIntelligentLoeschen,
      t.albumIntelligentLoeschenFrage(eintrag.name),
    )) {
      return;
    }
    await library.db.fuehreAus(SucheVergessen(eintrag.id));
  }

  void _oeffnen(BuildContext context) {
    final SearchFilters filter = library.db.decodeSavedSearchFilters(
      eintrag.filtersJson,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          library: library,
          startFilter: filter,
          titel: eintrag.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _oeffnen(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: farben.surfaceContainerHighest,
                child: Stack(
                  children: [
                    Center(
                      child: Icon(
                        Icons.auto_awesome_outlined,
                        size: 40,
                        color: farben.primary,
                      ),
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        tooltip: AppTexte.of(context).albumIntelligentLoeschen,
                        onPressed: () => _loeschen(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                eintrag.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine Albumkachel mit Titelbild.
///
/// Bis hierher stand in jeder Kachel dasselbe Symbol: Zwanzig Alben
/// sahen aus wie zwanzigmal dasselbe. Die Spalte für das Titelbild gab
/// es seit jeher, gelesen hat sie niemand.
class _Albumkachel extends StatefulWidget {
  final AlbumData album;
  final LibraryState library;
  final VoidCallback onTippen;

  /// Oben rechts auf dem Titelbild, etwa „In Ordner verschieben“ (#542).
  final Widget? menue;

  /// Siehe [_AlbumsScreenState._stand]: Ändert er sich, holt die Kachel
  /// ihr Titelbild neu.
  final int stand;

  const _Albumkachel({
    required this.album,
    required this.library,
    required this.onTippen,
    this.stand = 0,
    this.menue,
  });

  @override
  State<_Albumkachel> createState() => _AlbumkachelState();
}

class _AlbumkachelState extends State<_Albumkachel> {
  /// Einmal geholt und festgehalten: Der Strom der Alben baut die Liste
  /// bei jeder Änderung neu, und ein Future im `build` fragte dann jedes
  /// Mal von vorn.
  late Future<AssetData?> _titelbild = widget.library.db.albumTitelbild(
    widget.album,
  );

  @override
  void didUpdateWidget(_Albumkachel alt) {
    super.didUpdateWidget(alt);
    // Ein neu gesetztes Titelbild soll ankommen, ohne dass man den
    // Bildschirm verlässt.
    if (alt.album.coverAssetId != widget.album.coverAssetId ||
        alt.album.id != widget.album.id ||
        alt.stand != widget.stand) {
      _titelbild = widget.library.db.albumTitelbild(widget.album);
    }
  }

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    final kachel = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTippen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _titelbildFeld(farben),
                  if (widget.menue case final m?)
                    Align(
                      alignment: Alignment.topRight,
                      child: Material(
                        color: farben.surface.withValues(alpha: 0.7),
                        shape: const CircleBorder(),
                        child: m,
                      ),
                    ),
                ],
              ),
            ),
            // Rand und eine Grenze für den Namen: Ohne beides stand ein
            // langer Albumname bis an die Kachelkante und lief bei grosser
            // Systemschrift unten heraus (gemessen 7,8 Punkte bei
            // 1,6-facher Schrift).
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                widget.album.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
    // Die Beschreibung (#542) beim Darüberfahren – in der Kachel selbst
    // wäre kein Platz, ohne den Namen zu kürzen.
    final beschreibung = widget.album.beschreibung;
    return beschreibung == null
        ? kachel
        : Tooltip(message: beschreibung, child: kachel);
  }

  Widget _titelbildFeld(ColorScheme farben) {
    return FutureBuilder<AssetData?>(
      future: _titelbild,
      builder: (context, schnappschuss) {
        final bild = schnappschuss.data;
        if (bild == null) {
          return ColoredBox(
            color: farben.surfaceContainerHighest,
            child: Icon(
              Icons.photo_album_outlined,
              size: 40,
              color: farben.onSurfaceVariant,
            ),
          );
        }
        return AssetThumbnailTile(
          asset: Rasterzeile.aus(bild),
          paths: widget.library.paths,
          onTap: widget.onTippen,
        );
      },
    );
  }
}
