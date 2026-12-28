import 'dart:async';

import 'package:teilen_ui/beschriftungen.dart';
import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/intelligente_alben.dart';
import 'package:kern/services/reihenfolge.dart';
import 'package:kern/services/suchlauf.dart';
import 'package:kern/services/search_filters.dart' show SearchTextMode;

import '../einmal_geladen.dart';
import '../bilder.dart';
import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'angaben.dart' show groesseText;
import 'raster.dart';
import 'diashow.dart';
import 'gastansicht.dart';
import 'freigaben.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'albenordnung.dart';
import 'albumreihenfolge.dart';
import 'ansichtsleiste.dart';
import 'geteilt_handy.dart';

/// Die Alben der Bibliothek, jedes mit seinem Titelbild – darunter die
/// intelligenten Alben, die gemerkten Suchen (#187), und was andere Konten
/// mit diesem teilen (#105).
///
/// Oben stehen die Alben ohne Ordner, darunter jeder Albenordner als
/// eigener Abschnitt (#542, siehe albenordnung.dart); ein langer Druck auf
/// ein Album verschiebt es.
class Alben extends StatelessWidget {
  const Alben({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<AlbumData>>(
    stream: sitzung.db.watchAlbums(),
    builder: (context, snap) => StreamBuilder<List<AlbumOrdnerData>>(
      stream: sitzung.db.watchAlbumOrdner(),
      builder: (context, ordnerSnap) => StreamBuilder<List<SavedSearchData>>(
        stream: sitzung.db.watchSavedSearches(),
        builder: (context, klug) {
          final t = AppTexte.of(context);
          final alben = snap.data;
          final ordner = ordnerSnap.data ?? const <AlbumOrdnerData>[];
          final suchen = klug.data ?? const <SavedSearchData>[];
          if (alben == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final abschnitte = albenAbschnitte(alben, ordner);
          const raster = SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
          );
          return CustomScrollView(
            slivers: [
              // Neues von der Familie (#721): was andere in geteilten Alben,
              // Bibliotheken und den eigenen Alben getan haben – mit den
              // Beiträgen (#295).
              NeuesVonDerFamilie(
                zugang: teilungszugang(sitzung),
                oeffne: (id, name) async {
                  final a = alben.where((x) => x.id == id).firstOrNull;
                  if (a == null) return;
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AlbumSeite(sitzung: sitzung, album: a),
                    ),
                  );
                },
              ),
              if (alben.isEmpty && suchen.isEmpty && ordner.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.all(32),
                  sliver: SliverToBoxAdapter(
                    child: Center(child: Text(t.albenLeer)),
                  ),
                ),
              // Oben steht der Kopf mit „Neuer Ordner“, sobald es Alben
              // gibt – auch wenn alle in Ordnern liegen.
              for (final abschnitt in abschnitte)
                if (alben.isNotEmpty || ordner.isNotEmpty) ...[
                  Ordnerkopf(
                    db: sitzung.db,
                    abschnitte: abschnitte,
                    ordner: abschnitt.ordner,
                  ),
                  if (abschnitt.alben.isEmpty && abschnitt.ordner == null)
                    const SliverToBoxAdapter(child: SizedBox.shrink())
                  else if (abschnitt.alben.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          t.albenOrdnerLeer,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      sliver: SliverGrid.builder(
                        gridDelegate: raster,
                        itemCount: abschnitt.alben.length,
                        itemBuilder: (context, i) => _AlbumKachel(
                          // Nach dem Album, nicht nach der Stelle: Sonst
                          // wanderten die Titelbilder beim Verschieben.
                          key: ValueKey(abschnitt.alben[i].id),
                          sitzung: sitzung,
                          album: abschnitt.alben[i],
                          ordnen: () => zeigeAlbumOrdnung(
                            context,
                            sitzung.db,
                            abschnitte,
                            abschnitt.alben[i],
                          ),
                        ),
                      ),
                    ),
                ],
              if (suchen.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      t.albenIntelligent,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverGrid.builder(
                    gridDelegate: raster,
                    itemCount: suchen.length,
                    itemBuilder: (context, i) =>
                        _KlugeKachel(sitzung: sitzung, suche: suchen[i]),
                  ),
                ),
              ],
              GeteilteAlben(zugang: teilungszugang(sitzung), raster: raster),
            ],
          );
        },
      ),
    ),
  );
}

/// Fragt nach dem Namen eines intelligenten Albums; `null` heisst
/// abgebrochen.
Future<String?> frageAlbumname(BuildContext context, {String vorgabe = ''}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _Namensfrage(vorgabe: vorgabe),
    );

/// Eigenes Widget, damit das Feld erst mit dem Dialog verschwindet: Gäbe
/// der Aufrufer es frei, sobald die Antwort da ist, liefe die
/// Schliessbewegung noch auf einem freigegebenen Feld.
class _Namensfrage extends StatefulWidget {
  const _Namensfrage({required this.vorgabe});

  final String vorgabe;

  @override
  State<_Namensfrage> createState() => _NamensfrageState();
}

class _NamensfrageState extends State<_Namensfrage> {
  late final _feld = TextEditingController(text: widget.vorgabe);

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  void _fertig() {
    final name = _feld.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.sucheAlsAlbum),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.albenIntelligentHinweis),
          const SizedBox(height: 12),
          TextField(
            controller: _feld,
            autofocus: true,
            contextMenuBuilder: einfuegbaresMenue,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: t.albenName,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _fertig(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _fertig, child: Text(t.albenMerken)),
      ],
    );
  }
}

class _KlugeKachel extends StatelessWidget {
  const _KlugeKachel({required this.sitzung, required this.suche});

  final Sitzung sitzung;
  final SavedSearchData suche;

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              IntelligentesAlbumSeite(sitzung: sitzung, suche: suche),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [farben.primary, const Color(0xFF6E56CF)],
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.saved_search_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(suche.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Ein intelligentes Album: die gemerkte Suche, frisch gegen die
/// Bibliothek – wie am Rechner und im Browser.
class IntelligentesAlbumSeite extends StatefulWidget {
  const IntelligentesAlbumSeite({
    super.key,
    required this.sitzung,
    required this.suche,
  });

  final Sitzung sitzung;
  final SavedSearchData suche;

  @override
  State<IntelligentesAlbumSeite> createState() =>
      _IntelligentesAlbumSeiteState();
}

class _IntelligentesAlbumSeiteState extends State<IntelligentesAlbumSeite> {
  late final Future<List<AssetData>?> _funde = _lade();

  /// Sucht das Album nach Bildinhalt und hat der Server dafür kein Modell,
  /// zeigt es die Suche im Text – wie die Suche selbst – mit dem Hinweis
  /// darüber. Vorher blieb dann nur der Hinweis, ohne Treffer.
  var _ohneModell = false;

  /// `null`, wenn die Suche scheiterte (etwa ohne Server).
  Future<List<AssetData>?> _lade() async {
    final db = widget.sitzung.db;
    final f = db.decodeSavedSearchFilters(widget.suche.filtersJson);
    if (!brauchtSuchvektor(f)) return intelligentesAlbum(db, f);
    final text = f.query.trim();
    // Wie die Suche: Die Rangfolge rechnet der Server, wenn er alle
    // Kriterien kennt (#539), sonst das Telefon mit dem Suchvektor.
    final fuerServer = Suchfilter.ausKriterien(f);
    if (fuerServer != null) {
      final rangfolge = await widget.sitzung.inhaltssuche(text, fuerServer);
      if (rangfolge != null) return db.assetsByIds(rangfolge);
    } else {
      final vektor = await widget.sitzung.textvektor(text);
      if (vektor != null) return intelligentesAlbum(db, f, vektor: vektor);
    }
    if (mounted) setState(() => _ohneModell = true);
    return intelligentesAlbum(
      db,
      f.copyWith(textMode: SearchTextMode.ueberall),
    );
  }

  Future<void> _loeschen() async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(t.albenIntelligentLoeschen(widget.suche.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.albenLoeschen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    await widget.sitzung.db.fuehreAus(SucheVergessen(widget.suche.id));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.suche.name),
        actions: [
          IconButton(
            tooltip: t.diashow,
            icon: const Icon(Icons.slideshow_outlined),
            onPressed: () async {
              final a = await _funde;
              if (a == null || !context.mounted) return;
              await zeigeDiashow(context, widget.sitzung, [
                for (final x in a) Rasterzeile.aus(x),
              ]);
            },
          ),
          IconButton(
            tooltip: t.albenLoeschen,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _loeschen,
          ),
        ],
      ),
      body: FutureBuilder<List<AssetData>?>(
        future: _funde,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final a = s.data;
          if (a == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(t.sucheFehler, textAlign: TextAlign.center),
              ),
            );
          }
          final raster = AufnahmenRaster(
            sitzung: widget.sitzung,
            zeilen: [for (final x in a) Rasterzeile.aus(x)],
          );
          if (!_ohneModell) return raster;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(t.sucheKeinModell),
              ),
              Expanded(child: raster),
            ],
          );
        },
      ),
    );
  }
}

class _AlbumKachel extends StatelessWidget {
  const _AlbumKachel({
    super.key,
    required this.sitzung,
    required this.album,
    required this.ordnen,
  });

  final Sitzung sitzung;
  final AlbumData album;

  /// Der lange Druck: verschieben, in einen Ordner legen (#542).
  final VoidCallback ordnen;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onLongPress: ordnen,
    onTap: () {
      // Neue Beiträge darin sind damit gesehen (#295).
      beitraegeGesehen(sitzung.abgleich?.verbindung, album.id);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AlbumSeite(sitzung: sitzung, album: album),
        ),
      );
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: EinmalGeladen<AssetData?>(
              schluessel: album,
              lade: () => sitzung.db.albumTitelbild(album),
              builder: (context, snap) => Miniatur(
                paths: sitzung.paths,
                relativ: snap.data?.thumbnailRelativePath,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(album.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    ),
  );
}

/// Ein Album als Raster.
///
/// **Die Titelleiste trägt nur das Nötigste (#538).** Mit Server standen
/// dort sechs bis sieben Knöpfe; auf einem Telefon mit 375 pt Breite
/// blieben für den Namen des Albums 0–17 pt. Jetzt stehen dort die
/// Diashow und – sobald geteilt – die Kommentare; alles andere liegt im
/// Menü „⋯“, dazu „Album löschen“.
class AlbumSeite extends StatefulWidget {
  const AlbumSeite({super.key, required this.sitzung, required this.album});

  final Sitzung sitzung;
  final AlbumData album;

  @override
  State<AlbumSeite> createState() => _AlbumSeiteState();
}

enum _Albumaktion {
  beschreibung,
  sortierung,
  anordnen,
  gast,
  link,
  konten,
  beschriftungen,
  fuellen,
  offline,
  loeschen,
}

class _AlbumSeiteState extends State<AlbumSeite> {
  Sitzung get sitzung => widget.sitzung;

  /// Das Album, wie es gerade in der Kopie steht – Name, Beschreibung und
  /// Sortierung ändern sich auch auf anderen Geräten (#542).
  AlbumData get album => _album ?? widget.album;
  AlbumData? _album;
  StreamSubscription<AlbumData?>? _albumAbo;

  /// Die Fotos in der Reihenfolge, die das Album trägt – einmal je Seite,
  /// nicht bei jedem Neubau.
  late final Stream<List<AssetData>> _aufnahmen = sitzung.db.watchAlbumAssets(
    widget.album.id,
  );

  /// Wie die Sortierung im Menü heisst.
  String _sortierungsname(AppTexte t) =>
      switch (Albumsortierung.raster(album.sortierung)) {
        null => t.albumEigeneReihenfolge,
        final r => Ansichtsleiste.sortierungText(t, r),
      };

  /// Ob der Server „Automatisch füllen“ kann, und die Regel, falls eine
  /// gilt – wie beim Knopf, der vorher in der Leiste stand.
  var _fuellenGeht = false;
  Regel? _regel;
  var _offlineLaedt = false;

  @override
  void initState() {
    super.initState();
    _ladeRegel();
    _albumAbo = sitzung.db.watchAlbum(widget.album.id).listen((a) {
      if (a != null && mounted) setState(() => _album = a);
    });
  }

  @override
  void dispose() {
    _albumAbo?.cancel();
    super.dispose();
  }

  Future<void> _ladeRegel() async {
    final v = sitzung.abgleich?.verbindung;
    if (v == null) return;
    try {
      final r = await albumregel(v, album.id);
      if (mounted) {
        setState(() {
          _fuellenGeht = true;
          _regel = r;
        });
      }
    } on Object {
      // Älterer Server oder kein Netz: dann ohne den Eintrag.
    }
  }

  Future<void> _offline() async {
    if (_offlineLaedt) return;
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final neu = !sitzung.istAlbumOffline(album.id);
    // Nicht im WLAN (#595): erst fragen und sagen, wie viel es wird. Bis
    // 3.84 begann das Laden sofort, auch über Mobilfunk.
    var auchMobil = false;
    if (neu && !await sitzung.imWlan()) {
      final fehlt = await sitzung.offlineAlben?.fehlt(
        sitzung.db,
        sitzung.paths,
        album.id,
      );
      if (!mounted) return;
      final jetzt = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t.albumOfflineMobilTitel),
          content: Text(t.albumOfflineMobilText(groesseText(fehlt ?? 0))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t.albumOfflineMobilSpaeter),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.albumOfflineMobilJetzt),
            ),
          ],
        ),
      );
      if (jetzt == null || !mounted) return;
      if (!jetzt) {
        // Nur vormerken – die Pflege lädt es im WLAN.
        await sitzung.merkeAlbumOffline(album.id);
        if (mounted) setState(() {});
        bote.showSnackBar(SnackBar(content: Text(t.albumOfflineImWlan)));
        return;
      }
      auchMobil = true;
    }
    setState(() => _offlineLaedt = true);
    try {
      final n = await sitzung.setzeAlbumOffline(
        album.id,
        neu,
        auchMobil: auchMobil,
      );
      bote.showSnackBar(
        SnackBar(
          content: Text(neu ? t.albumOfflineFertig(n) : t.albumOfflineEntfernt),
        ),
      );
    } catch (_) {
      bote.showSnackBar(SnackBar(content: Text(t.albumOfflineFehler)));
    } finally {
      if (mounted) setState(() => _offlineLaedt = false);
    }
  }

  /// Das Album selbst; die Fotos darin bleiben in der Bibliothek. Derselbe
  /// Befehl wie am Rechner (#491) – bis #538 ging das am Telefon nur bei
  /// intelligenten Alben.
  Future<void> _loeschen() async {
    final t = AppTexte.of(context);
    final navigator = Navigator.of(context);
    final geteilt = sitzung.abgleich?.verbindung != null;
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.albumLoeschen),
        content: Text(
          geteilt
              ? t.albumLoeschenFrageGeteilt(album.name)
              : t.albumLoeschenFrage(album.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.albumLoeschen),
          ),
        ],
      ),
    );
    if (ja != true) return;
    // Offline behalten gilt für ein gelöschtes Album nicht mehr.
    if (sitzung.istAlbumOffline(album.id)) {
      try {
        await sitzung.setzeAlbumOffline(album.id, false);
      } on Object catch (f) {
        debugPrint('Offline-Album aufheben: $f');
      }
    }
    await sitzung.db.fuehreAus(
      AusAlbumNehmen(album.id, const [], albumLoeschen: true),
    );
    if (mounted) navigator.pop();
  }

  Future<void> _waehle(_Albumaktion a) async {
    final v = sitzung.abgleich?.verbindung;
    switch (a) {
      case _Albumaktion.gast:
        // Das ganze Album zum Zeigen, Verlassen mit der Gerätesperre (#696).
        final alle = await sitzung.db.watchAlbumAssets(album.id).first;
        if (!mounted) return;
        await starteGastansicht(context, sitzung, [
          for (final x in alle)
            if (!x.isLocked && !x.isTrashed) Rasterzeile.aus(x),
        ]);
      case _Albumaktion.beschreibung:
        await bearbeiteAlbumbeschreibung(context, sitzung.db, album);
      case _Albumaktion.sortierung:
        await waehleAlbumsortierung(
          context,
          sitzung.db,
          album,
          // Erst beim Tippen gelesen: Dann steht die eigene Reihenfolge
          // schon im Album.
          anordnen: () => ordneAlbumAn(context, sitzung, album),
        );
      case _Albumaktion.anordnen:
        await ordneAlbumAn(context, sitzung, album);
      case _Albumaktion.link:
        await alsLinkTeilen(context, v, albumId: album.id, titel: album.name);
      case _Albumaktion.konten when v != null:
        await mitKontenTeilen(context, v, albumId: album.id, titel: album.name);
      case _Albumaktion.beschriftungen when v != null:
        await zeigeBeschriftungen(
          context,
          Aktivitaetsort.besitzer(v, album.id),
        );
      case _Albumaktion.fuellen when v != null:
        final anders = await albumAutomatischFuellen(
          context,
          v,
          albumId: album.id,
          titel: album.name,
          vorher: _regel,
        );
        if (anders) await _ladeRegel();
      case _Albumaktion.offline:
        await _offline();
      case _Albumaktion.loeschen:
        await _loeschen();
      case _:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final tt = teilenTexte(context);
    final v = sitzung.abgleich?.verbindung;
    final offline = sitzung.istAlbumOffline(album.id);
    PopupMenuItem<_Albumaktion> eintrag(
      _Albumaktion a,
      IconData symbol,
      String text, {
      Color? farbe,
    }) => PopupMenuItem(
      value: a,
      child: Row(
        children: [
          Icon(symbol, color: farbe),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: farbe)),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(album.name),
        actions: [
          IconButton(
            tooltip: t.diashow,
            icon: const Icon(Icons.slideshow_outlined),
            onPressed: () async {
              final a = await sitzung.db.watchAlbumAssets(album.id).first;
              if (!context.mounted) return;
              await zeigeDiashow(context, sitzung, [
                for (final x in a)
                  if (!x.isLocked && !x.isTrashed) Rasterzeile.aus(x),
              ]);
            },
          ),
          // Was die anderen dazu sagen (#297) – sobald es geteilt ist.
          if (v != null)
            Kommentarknopf(
              ort: Aktivitaetsort.besitzer(v, album.id),
              nurWennGeteilt: true,
            ),
          if (_offlineLaedt)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          PopupMenuButton<_Albumaktion>(
            onSelected: _waehle,
            itemBuilder: (context) => [
              // Was zum Album selbst gehört (#542).
              eintrag(
                _Albumaktion.beschreibung,
                Icons.notes,
                t.albumBeschreibungBearbeiten,
              ),
              eintrag(
                _Albumaktion.sortierung,
                Icons.sort,
                '${t.albumSortierung}: ${_sortierungsname(t)}',
              ),
              eintrag(
                _Albumaktion.anordnen,
                Icons.drag_indicator,
                t.albumAnordnen,
              ),
              eintrag(
                _Albumaktion.gast,
                Icons.co_present_outlined,
                t.auswahlGast,
              ),
              const PopupMenuDivider(),
              eintrag(_Albumaktion.link, Icons.link_rounded, t.albumAlsLink),
              if (v != null) ...[
                eintrag(
                  _Albumaktion.konten,
                  Icons.group_add_outlined,
                  tt.kontenTeilen,
                ),
                eintrag(
                  _Albumaktion.beschriftungen,
                  Icons.edit_note_outlined,
                  tt.beschriftungTitel,
                ),
                // Füllt sich selbst mit Fotos bestimmter Personen (#298).
                if (_fuellenGeht)
                  eintrag(
                    _Albumaktion.fuellen,
                    _regel == null
                        ? Icons.auto_awesome_outlined
                        : Icons.auto_awesome,
                    _regel == null
                        ? tt.automatischFuellen
                        : '${tt.automatischFuellen}: '
                              '${regelText(context, _regel!)}',
                  ),
              ],
              if (!_offlineLaedt)
                eintrag(
                  _Albumaktion.offline,
                  offline ? Icons.offline_pin : Icons.offline_pin_outlined,
                  offline ? t.albumOfflineAufheben : t.albumOfflineSpeichern,
                ),
              const PopupMenuDivider(),
              eintrag(
                _Albumaktion.loeschen,
                Icons.delete_outline,
                t.albumLoeschen,
                farbe: Theme.of(context).colorScheme.error,
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _OfflineStand(sitzung: sitzung, albumId: album.id),
          Expanded(
            child: StreamBuilder<List<AssetData>>(
              stream: _aufnahmen,
              builder: (context, snap) {
                final a = snap.data;
                if (a == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final beschreibung = album.beschreibung;
                return AufnahmenRaster(
                  sitzung: sitzung,
                  album: album,
                  zeilen: [for (final x in a) Rasterzeile.aus(x)],
                  // Die Beschreibung über den Fotos, sie rollt mit (#542);
                  // ein Tipp darauf bearbeitet sie.
                  kopf: beschreibung == null
                      ? null
                      : InkWell(
                          onTap: () => bearbeiteAlbumbeschreibung(
                            context,
                            sitzung.db,
                            album,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: Text(
                              beschreibung,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Über einem angehefteten Album: wie viel Platz es hier belegt, und dass
/// Neues nur im WLAN nachkommt (#220).
class _OfflineStand extends StatelessWidget {
  const _OfflineStand({required this.sitzung, required this.albumId});

  final Sitzung sitzung;
  final String albumId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sitzung,
    builder: (context, _) {
      final alben = sitzung.offlineAlben;
      if (alben == null || !alben.enthaelt(albumId)) {
        return const SizedBox.shrink();
      }
      // Neu gemessen nur, wenn sich die Offline-Alben ändern (#595) – nicht
      // bei jeder Meldung der Sitzung; das prüfte jede Datei des Albums.
      return EinmalGeladen<int>(
        schluessel: (albumId, sitzung.offlineStand),
        lade: () => alben.belegt(sitzung.db, sitzung.paths, albumId),
        builder: (context, snap) => ListTile(
          dense: true,
          leading: const Icon(Icons.offline_pin),
          title: Text(
            AppTexte.of(
              context,
            ).albumOfflineBelegt(groesseText(snap.data ?? 0)),
          ),
        ),
      );
    },
  );
}
