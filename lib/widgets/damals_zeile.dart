import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/damals_und_heute.dart';
import 'package:kern/services/storage_paths.dart';

import '../l10n/app_localizations.dart';
import '../screens/photo_compare_screen.dart';
import '../theme/app_spacing.dart';
import 'asset_thumbnail_tile.dart';

/// „Damals und heute“ im Infoblatt (#613): Wie viele Fotos vom selben Ort
/// aus anderen Jahren es gibt. Ein Tipp zeigt sie, ein zweiter stellt das
/// gewählte neben dieses – das ältere links.
class DamalsZeile extends StatefulWidget {
  const DamalsZeile({
    super.key,
    required this.db,
    required this.paths,
    required this.asset,
  });

  final AppDatabase db;
  final StoragePaths paths;
  final AssetData asset;

  @override
  State<DamalsZeile> createState() => _DamalsZeileState();
}

class _DamalsZeileState extends State<DamalsZeile> {
  int _anzahl = 0;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void didUpdateWidget(DamalsZeile alt) {
    super.didUpdateWidget(alt);
    if (alt.asset.id != widget.asset.id ||
        alt.asset.latitude != widget.asset.latitude ||
        alt.asset.longitude != widget.asset.longitude) {
      _lade();
    }
  }

  Future<void> _lade() async {
    final funde = await damalsUndHeute(
      widget.db,
      widget.asset,
      mitAehnlichkeit: false,
    );
    if (mounted) setState(() => _anzahl = funde.length);
  }

  Future<void> _zeigen() async {
    final gewaehlt = await showDialog<AssetData>(
      context: context,
      builder: (_) => _DamalsAuswahl(
        db: widget.db,
        paths: widget.paths,
        asset: widget.asset,
      ),
    );
    if (gewaehlt == null || !mounted) return;
    final dieses = widget.asset;
    final frueher = gewaehlt.anzeigeDatum.isBefore(dieses.anzeigeDatum);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoCompareScreen(
          links: frueher ? gewaehlt : dieses,
          rechts: frueher ? dieses : gewaehlt,
          paths: widget.paths,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_anzahl == 0) return const SizedBox.shrink();
    final t = AppTexte.of(context);
    final grau = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: _zeigen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Icon(Icons.history_outlined, size: 20, color: grau),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.damalsTitel),
                  const SizedBox(height: 2),
                  Text(
                    t.damalsAnzahl(_anzahl),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: grau),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: grau),
          ],
        ),
      ),
    );
  }
}

class _DamalsAuswahl extends StatelessWidget {
  const _DamalsAuswahl({
    required this.db,
    required this.paths,
    required this.asset,
  });

  final AppDatabase db;
  final StoragePaths paths;
  final AssetData asset;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final jahr = asset.anzeigeDatum.year;
    return AlertDialog(
      title: Text(t.damalsTitel),
      content: SizedBox(
        width: 560,
        height: 420,
        child: FutureBuilder(
          future: damalsUndHeute(db, asset),
          builder: (context, s) {
            final funde = s.data;
            if (funde == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.damalsHinweis),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 160,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.82,
                        ),
                    itemCount: funde.length,
                    itemBuilder: (context, i) {
                      final f = funde[i];
                      final ihrJahr = f.asset.anzeigeDatum.year;
                      return Column(
                        children: [
                          Expanded(
                            child: AssetThumbnailTile(
                              asset: Rasterzeile.aus(f.asset),
                              paths: paths,
                              onTap: () => Navigator.pop(context, f.asset),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ihrJahr < jahr
                                ? t.damalsFrueher(ihrJahr, f.jahre)
                                : t.damalsSpaeter(ihrJahr, f.jahre),
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgSchliessen),
        ),
      ],
    );
  }
}
