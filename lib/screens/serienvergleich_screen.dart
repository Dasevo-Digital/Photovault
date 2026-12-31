import 'package:flutter/material.dart';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/blur_detection.dart';
import '../services/serienvergleich.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import 'asset_viewer_screen.dart';
import '../widgets/profilbild.dart';
import '../widgets/star_rating.dart';

/// Die Gesichter einer Serie nebeneinander.
///
/// **Wofür es das gibt.** Aus fünf fast gleichen Aufnahmen die eine
/// herauszusuchen, auf der niemand blinzelt, ist die Arbeit, für die es
/// Narrative Select gibt. Auf einem Foto in Bildschirmgrösse sieht man das
/// nicht – die Köpfe sind dafür zu klein. Nebeneinandergelegte Ausschnitte
/// zeigen es sofort.
///
/// **Es kommt kein neues Modell dazu.** Die Ausschnitte liegen seit der
/// Gesichtserkennung auf der Platte, die Schärfe je Gesicht seit Fassung 61
/// in der Datenbank. Was fehlte, war die Ansicht, die beides
/// nebeneinanderstellt.
///
/// **Zum Augenzustand.** Er steht hier, wenn er vorliegt – und nur hier:
/// direkt neben dem Gesicht, über das er etwas sagt. Als Warnung ohne Bild
/// stand er bis Fassung 63 in der Sichtungsleiste und hatte dort unrecht
/// (siehe `Faces.eyeOpenScore`). Wo das Gesicht danebensteht, kann man
/// eine falsche Zahl sehen und übergehen; wo es fehlt, nicht.
class SerienvergleichScreen extends StatefulWidget {
  final LibraryState library;

  /// Die Aufnahmen der Serie, in Aufnahmereihenfolge.
  final List<AssetData> serie;
  final bool varianten;

  const SerienvergleichScreen({
    super.key,
    required this.library,
    required this.serie,
    this.varianten = false,
  });

  @override
  State<SerienvergleichScreen> createState() => _SerienvergleichScreenState();
}

class _SerienvergleichScreenState extends State<SerienvergleichScreen> {
  List<Serienspalte>? _spalten;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    var aufnahmen = widget.serie;
    final gruppenId = widget.serie.isEmpty ? null : widget.serie.first.stackId;
    if (widget.varianten && gruppenId != null) {
      aufnahmen = await widget.library.db.assetsInStack(gruppenId);
      aufnahmen.sort((a, b) => a.fileCreatedAt.compareTo(b.fileCreatedAt));
    }
    final spalten = await serienspalten(widget.library.db, aufnahmen);
    if (mounted) setState(() => _spalten = spalten);
  }

  Future<void> _bewerte(AssetData asset, int sterne) async {
    await widget.library.db.fuehreAus(BewertungSetzen([asset.id], sterne));
    await _laden();
  }

  Future<void> _hauptversion(AssetData asset) async {
    final stackId = asset.stackId;
    if (stackId == null) return;
    await widget.library.db.fuehreAus(
      VariantenHauptbildSetzen(stackId, asset.id),
    );
    await _laden();
  }

  /// Öffnet die Aufnahme der Spalte [index] im Betrachter – dort lässt sich
  /// eine Fassung abspielen, etwa die Zeitlupe neben dem Original-Clip
  /// (#775). Bis dahin tat ein Klick auf die Kachel nichts. Danach lädt er
  /// die Spalten neu: Sterne und Favorit können sich dort geändert haben.
  Future<void> _oeffne(int index) async {
    final spalten = _spalten;
    if (spalten == null) return;
    final library = widget.library;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => AssetViewerScreen(
          assets: [for (final s in spalten) s.asset],
          initialIndex: index,
          paths: library.paths,
          db: library.db,
          library: library,
          onToggleFavorite: (a) =>
              library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
        ),
      ),
    );
    if (mounted) await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final spalten = _spalten;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.varianten ? t.variantenvergleichTitel : t.serienvergleichTitel,
        ),
      ),
      body: spalten == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Text(
                    widget.varianten
                        ? t.variantenvergleichErklaerung
                        : spalten.any((s) => s.gesichter.isNotEmpty)
                        ? t.serienvergleichErklaerung
                        : t.serienvergleichOhneGesichter,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const Divider(height: AppSpacing.lg),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, spalte) in spalten.indexed)
                          _Spalte(
                            spalte: spalte,
                            beiOeffnen: () => _oeffne(i),
                            library: widget.library,
                            bestesGesicht:
                                !widget.varianten &&
                                spalte.schaerfsteId ==
                                    _besteSpalte(spalten)?.schaerfsteId,
                            varianten: widget.varianten,
                            istHauptversion: spalte.asset.isStackCover,
                            beiHauptversion: () => _hauptversion(spalte.asset),
                            beiBewertung: (n) => _bewerte(spalte.asset, n),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// Die Aufnahme mit dem schärfsten Gesicht – der Vorschlag, keine
  /// Entscheidung.
  Serienspalte? _besteSpalte(List<Serienspalte> spalten) {
    Serienspalte? beste;
    for (final s in spalten) {
      if (s.besteSchaerfe == null) continue;
      if (beste?.besteSchaerfe == null ||
          s.besteSchaerfe! > beste!.besteSchaerfe!) {
        beste = s;
      }
    }
    return beste;
  }
}

class _Spalte extends StatelessWidget {
  final Serienspalte spalte;
  final LibraryState library;
  final bool bestesGesicht;
  final bool varianten;
  final bool istHauptversion;
  final VoidCallback beiHauptversion;
  final VoidCallback beiOeffnen;
  final void Function(int sterne) beiBewertung;

  const _Spalte({
    required this.spalte,
    required this.beiOeffnen,
    required this.library,
    required this.bestesGesicht,
    required this.varianten,
    required this.istHauptversion,
    required this.beiHauptversion,
    required this.beiBewertung,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    return Container(
      width: 200,
      margin: const EdgeInsets.only(right: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: bestesGesicht || istHauptversion
              ? farben.primary
              : farben.outlineVariant,
          width: bestesGesicht || istHauptversion ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 130,
            child: AssetThumbnailTile(
              asset: Rasterzeile.aus(spalte.asset),
              paths: library.paths,
              onTap: beiOeffnen,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (bestesGesicht)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                t.serienvergleichSchaerfstes,
                style: TextStyle(
                  color: farben.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          if (varianten) ...[
            SizedBox(
              width: double.infinity,
              child: istHauptversion
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(
                        t.variantenvergleichHaupt,
                        style: TextStyle(
                          color: farben.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : OutlinedButton(
                      onPressed: beiHauptversion,
                      child: Text(t.variantenvergleichAlsHaupt),
                    ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          // Die Gesichter – der eigentliche Grund für diesen Bildschirm.
          for (final g in spalte.gesichter) ...[
            Row(
              children: [
                Profilbild(
                  datei: g.ausschnitt == null
                      ? null
                      : library.paths.absolute(g.ausschnitt!),
                  radius: 26,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (g.name != null)
                        Text(
                          g.name!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        g.schaerfe == null
                            ? t.serienvergleichOhneWert
                            : t.serienvergleichSchaerfe(g.schaerfe!.round()),
                        style: TextStyle(
                          fontSize: 11,
                          color:
                              g.schaerfe != null &&
                                  g.schaerfe! < gesichtUnscharfSchwelle
                              ? farben.tertiary
                              : farben.onSurfaceVariant,
                        ),
                      ),
                      if (g.augenOffen != null)
                        Text(
                          t.serienvergleichAugen((g.augenOffen! * 100).round()),
                          style: TextStyle(
                            fontSize: 11,
                            color: farben.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          const Divider(),
          StarRating(value: spalte.asset.rating, onChanged: beiBewertung),
        ],
      ),
    );
  }
}
