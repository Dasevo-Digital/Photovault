import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/zuletzt.dart';

import '../l10n/app_localizations.dart';
import '../services/zuletzt_verlauf.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/pin_dialogs.dart';
import 'asset_viewer_screen.dart';
import 'einstellungen/zuletzt.dart';

/// Die Überschrift einer der drei Listen in Entdecken.
String zuletztStreifentitel(AppTexte t, Zuletztart art) => switch (art) {
  Zuletztart.angesehen => t.erkundenZuletztAngesehen,
  Zuletztart.bearbeitet => t.erkundenZuletztBearbeitet,
  Zuletztart.geteilt => t.erkundenZuletztGeteilt,
};

/// Öffnet [alle] ab [index] im Vollbild – mit Favorit, Papierkorb und
/// Sperren wie aus der Zeitleiste.
void zuletztOeffnen(
  BuildContext context,
  LibraryState library,
  List<AssetData> alle,
  int index,
) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(
      builder: (_) => AssetViewerScreen(
        assets: alle,
        initialIndex: index,
        paths: library.paths,
        db: library.db,
        library: library,
        onToggleFavorite: (a) =>
            library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
        onDelete: (a) => library.db.fuehreAus(InDenPapierkorb([a.id])),
        onLock: (a) async {
          if (await ensureVaultUnlocked(context, library)) {
            await library.lockAsset(a);
          }
        },
      ),
    ),
  );
}

/// „Zuletzt angesehen“, „Zuletzt bearbeitet“ und „Zuletzt geteilt“ (#764)
/// als ganze Seite, je bis zu [zuletztGrenze] Fotos.
class ZuletztScreen extends StatefulWidget {
  const ZuletztScreen({
    super.key,
    required this.library,
    this.art = Zuletztart.angesehen,
  });

  final LibraryState library;
  final Zuletztart art;

  @override
  State<ZuletztScreen> createState() => _ZuletztScreenState();
}

class _ZuletztScreenState extends State<ZuletztScreen> {
  late var _art = widget.art;
  late var _strom = _neuerStrom();

  /// Die Ablage des Rechners, um bei ausgeschaltetem Verlauf das zu sagen
  /// statt „noch nichts angesehen“.
  Zuletztablage? _ablage;

  @override
  void initState() {
    super.initState();
    Zuletztverlauf.ablage().then<void>((a) {
      if (mounted) setState(() => _ablage = a);
    }, onError: (Object _) {});
  }

  Stream<List<AssetData>> _neuerStrom() => Zuletztverlauf.strom(
    widget.library.db,
    _art,
    abgleich: widget.library.abgleich,
  );

  String _leer(AppTexte t) {
    if (_art != Zuletztart.bearbeitet && _ablage?.an == false) {
      return t.zuletztAus;
    }
    return switch (_art) {
      Zuletztart.angesehen => t.zuletztLeerAngesehen,
      Zuletztart.bearbeitet => t.zuletztLeerBearbeitet,
      Zuletztart.geteilt => t.zuletztLeerGeteilt,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.zuletztTitel)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<Zuletztart>(
                segments: [
                  ButtonSegment(
                    value: Zuletztart.angesehen,
                    label: Text(t.zuletztAngesehen),
                    icon: const Icon(Icons.visibility_outlined),
                  ),
                  ButtonSegment(
                    value: Zuletztart.bearbeitet,
                    label: Text(t.zuletztBearbeitet),
                    icon: const Icon(Icons.tune_outlined),
                  ),
                  ButtonSegment(
                    value: Zuletztart.geteilt,
                    label: Text(t.zuletztGeteilt),
                    icon: const Icon(Icons.ios_share_outlined),
                  ),
                ],
                selected: {_art},
                onSelectionChanged: (s) => setState(() {
                  _art = s.first;
                  _strom = _neuerStrom();
                }),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<AssetData>>(
              key: ValueKey(_art),
              stream: _strom,
              builder: (context, schnappschuss) {
                final alle = schnappschuss.data;
                if (alle == null) {
                  return schnappschuss.hasError
                      ? Center(child: Text(_leer(t)))
                      : const Center(child: CircularProgressIndicator());
                }
                if (alle.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(_leer(t), textAlign: TextAlign.center),
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: alle.length,
                  itemBuilder: (context, i) => AssetThumbnailTile(
                    key: ValueKey(alle[i].id),
                    asset: Rasterzeile.aus(alle[i]),
                    paths: widget.library.paths,
                    onTap: () =>
                        zuletztOeffnen(context, widget.library, alle, i),
                  ),
                );
              },
            ),
          ),
          if (_art != Zuletztart.bearbeitet)
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: ZuletztVerlaufSchalter(),
            ),
        ],
      ),
    );
  }
}
