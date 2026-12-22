import 'package:flutter/material.dart';

import 'package:kern/db/database.dart';
import 'package:kern/services/embedding_codec.dart';
import 'package:kern/services/personenpassung.dart';
import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/automatisch_zugeordnet_marke.dart';
import 'asset_viewer_screen.dart';

/// Die Gesichter einer Person, das am wenigsten passende zuerst (#627).
///
/// Für den falsch bestätigten Fremden unter hunderten richtigen
/// Gesichtern: Er zieht den Kern der Person zu sich hin und holt so
/// immer neue Vorschläge desselben Fremden nach (siehe
/// [passungZurPerson]). Im Foto-Raster der Person ist er nicht zu finden,
/// hier steht er vorn.
///
/// Wie bei den Vorschlägen wird gewählt und dann gesammelt gehandelt –
/// nur andersherum: Nichts ist vorausgewählt, denn die meisten Gesichter
/// hier SIND die Person. Lösen geht über [ZuordnungenLoesen], das sich
/// die Ablehnung merkt, wo sie die Schwelle betrifft.
class UnpassendeGesichterScreen extends StatefulWidget {
  final LibraryState library;
  final PersonData person;

  const UnpassendeGesichterScreen({
    super.key,
    required this.library,
    required this.person,
  });

  @override
  State<UnpassendeGesichterScreen> createState() =>
      _UnpassendeGesichterScreenState();
}

typedef _Eintrag = ({FaceData gesicht, double? wert});

class _UnpassendeGesichterScreenState extends State<UnpassendeGesichterScreen> {
  List<_Eintrag>? _eintraege;
  final _gewaehlt = <String>{};
  bool _laeuft = false;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  /// Liest die Gesichter neu und misst sie. Auch nach dem Lösen: Mit jedem
  /// gelösten Fremden rückt der Kern zurück, und die Werte der übrigen
  /// ändern sich.
  Future<void> _lade() async {
    final gesichter = {
      for (final f in await widget.library.db.facesForPerson(widget.person.id))
        if (f.embedding != null && f.cropRelativePath != null) f.id: f,
    };
    final passung = passungZurPerson([
      for (final f in gesichter.values)
        (
          id: f.id,
          vektor: floatsFromEmbeddingBlob(f.embedding!),
          bestaetigt: !f.automatischZugeordnet,
        ),
    ]);
    if (!mounted) return;
    setState(() {
      _eintraege = [
        for (final p in passung) (gesicht: gesichter[p.id]!, wert: p.wert),
      ];
      _gewaehlt.retainAll(gesichter.keys);
    });
  }

  Future<void> _loesen() async {
    final ids = [
      for (final e in _eintraege ?? const <_Eintrag>[])
        if (_gewaehlt.contains(e.gesicht.id)) e.gesicht.id,
    ];
    if (ids.isEmpty) return;
    setState(() => _laeuft = true);
    try {
      // In einem Zug (#652): ein Kern, eine Transaktion, ein Befehl an den
      // Server – soweit der ihn kennt.
      await widget.library.zuordnungenLoesen(ids);
      _gewaehlt.clear();
      await _lade();
      if (mounted) {
        melde.erfolg(AppTexte.of(context).unpassendGeloest(ids.length));
      }
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  /// Das Foto zum Gesicht – im Ausschnitt allein ist ein Kind oft nicht
  /// zu erkennen, im ganzen Bild schon.
  Future<void> _zeigeFoto(FaceData gesicht) async {
    final asset = await widget.library.db.assetById(gesicht.assetId);
    if (asset == null || !mounted) return;
    final library = widget.library;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AssetViewerScreen(
          assets: [asset],
          initialIndex: 0,
          paths: library.paths,
          db: library.db,
          library: library,
          onToggleFavorite: (a) =>
              library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
        ),
      ),
    );
    // Im Vollbild lässt sich das Gesicht auch dort lösen oder umbenennen.
    if (mounted) await _lade();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final name = widget.person.name;
    final eintraege = _eintraege;
    return Scaffold(
      appBar: AppBar(title: Text(t.unpassendTitel(name))),
      body: eintraege == null
          ? const Center(child: CircularProgressIndicator())
          : eintraege.isEmpty
          ? Center(child: Text(t.unpassendKeine(name)))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    t.unpassendHinweis(name),
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(child: _raster(eintraege)),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _laeuft || _gewaehlt.isEmpty ? null : _loesen,
                      icon: const Icon(Icons.person_remove_outlined),
                      label: Text(t.unpassendLoesen(_gewaehlt.length, name)),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _raster(List<_Eintrag> eintraege) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 110,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: eintraege.length,
      itemBuilder: (context, index) {
        final e = eintraege[index];
        final id = e.gesicht.id;
        return Stack(
          key: ValueKey(id),
          fit: StackFit.expand,
          children: [
            LocalImageTile(
              file: widget.library.paths.absolute(e.gesicht.cropRelativePath!),
              selected: _gewaehlt.contains(id),
              onTap: _laeuft
                  ? null
                  : () => setState(
                      () => _gewaehlt.contains(id)
                          ? _gewaehlt.remove(id)
                          : _gewaehlt.add(id),
                    ),
              onDoubleTap: () => _zeigeFoto(e.gesicht),
            ),
            // Wie bei den Vorschlägen: Zahl und Stern reichen den Klick
            // an die Kachel durch.
            Positioned(
              left: 2,
              bottom: 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    child: Text(
                      e.wert?.toStringAsFixed(2) ?? '–',
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            if (e.gesicht.automatischZugeordnet)
              const Positioned(
                left: 2,
                top: 2,
                child: IgnorePointer(
                  child: AutomatischZugeordnetMarke(groesse: 16),
                ),
              ),
          ],
        );
      },
    );
  }
}
