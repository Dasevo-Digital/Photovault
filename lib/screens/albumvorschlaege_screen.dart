import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/albumvorschlaege.dart';

import '../l10n/app_localizations.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';

/// „Passt zu diesem Album“ (#602): Vorschläge zum Anhaken, nichts kommt
/// ohne Haken ins Album. Gerechnet im Kern (albumvorschlaege.dart).
class AlbumvorschlaegeScreen extends StatefulWidget {
  const AlbumvorschlaegeScreen({
    super.key,
    required this.library,
    required this.albumId,
    required this.albumName,
  });

  final LibraryState library;
  final String albumId;
  final String albumName;

  @override
  State<AlbumvorschlaegeScreen> createState() => _AlbumvorschlaegeScreenState();
}

class _AlbumvorschlaegeScreenState extends State<AlbumvorschlaegeScreen> {
  late final Future<List<({AssetData asset, Albumvorschlag vorschlag})>>
  _vorschlaege = albumvorschlaegeFuer(widget.library.db, widget.albumId);
  final _gewaehlt = <String>{};
  var _arbeitet = false;

  Future<void> _hinzufuegen() async {
    setState(() => _arbeitet = true);
    await widget.library.db.fuehreAus(
      AlbumFuellen(widget.albumId, _gewaehlt.toList()),
    );
    if (mounted) Navigator.of(context).pop(_gewaehlt.length);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.albumVorschlaegeTitel(widget.albumName))),
      body: FutureBuilder(
        future: _vorschlaege,
        builder: (context, s) {
          final liste = s.data;
          if (liste == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (liste.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Text(
                  t.albumVorschlaegeKeine,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(t.albumVorschlaegeHinweis),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: liste.length,
                  itemBuilder: (context, i) {
                    final v = liste[i];
                    final an = _gewaehlt.contains(v.asset.id);
                    void umschalten() => setState(
                      () => an
                          ? _gewaehlt.remove(v.asset.id)
                          : _gewaehlt.add(v.asset.id),
                    );
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        AssetThumbnailTile(
                          asset: Rasterzeile.aus(v.asset),
                          paths: widget.library.paths,
                          onTap: umschalten,
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Checkbox(
                            value: an,
                            onChanged: (_) => umschalten(),
                          ),
                        ),
                        Positioned(
                          bottom: 4,
                          left: 4,
                          child: Row(
                            children: [
                              if (v.vorschlag.imZeitraum)
                                Tooltip(
                                  message: t.albumVorschlagZeitraum,
                                  child: const Icon(
                                    Icons.event_outlined,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              if (v.vorschlag.gleichePersonen)
                                Tooltip(
                                  message: t.albumVorschlagPersonen,
                                  child: const Icon(
                                    Icons.people_outline,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => setState(
                          () => _gewaehlt.length == liste.length
                              ? _gewaehlt.clear()
                              : _gewaehlt.addAll([
                                  for (final v in liste) v.asset.id,
                                ]),
                        ),
                        child: Text(
                          _gewaehlt.length == liste.length
                              ? t.albumVorschlaegeKeinesWaehlen
                              : t.albumVorschlaegeAlleWaehlen,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _arbeitet || _gewaehlt.isEmpty
                            ? null
                            : _hinzufuegen,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(
                          t.albumVorschlaegeHinzufuegen(_gewaehlt.length),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
