import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/ausrichtung.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/entwicklungswerte.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/bibliotheksbild.dart';

/// Gedrehte Fotos finden (#511, angeregt von digiKam 8.7): sucht Fotos,
/// deren Inhalt quer oder auf dem Kopf steht – typisch für Scans von
/// Papierbildern – und dreht die bestätigten über Entwickeln.
///
/// Erkannt wird an den Gesichtern (siehe kern/services/ausrichtung.dart):
/// Fotos ohne Gesicht bekommen keinen Vorschlag. Gedreht wird
/// nicht-destruktiv als Vierteldrehung im Zuschnitt; das Original bleibt,
/// und der Entwicklungsverlauf nimmt es zurück.
class AusrichtungScreen extends StatefulWidget {
  const AusrichtungScreen({super.key, required this.library});

  final LibraryState library;

  @override
  State<AusrichtungScreen> createState() => _AusrichtungScreenState();
}

class _Treffer {
  _Treffer(this.asset, this.ausrichtung);
  final AssetData asset;
  final Ausrichtung ausrichtung;
  bool gewaehlt = true;
}

class _AusrichtungScreenState extends State<AusrichtungScreen> {
  bool _nurOhneGesichter = true;
  bool _laeuft = false;
  bool _abbrechen = false;
  int _erledigt = 0;
  int _gesamt = 0;
  List<_Treffer>? _treffer;

  Future<void> _suche() async {
    final t = AppTexte.of(context);
    final library = widget.library;
    setState(() {
      _laeuft = true;
      _abbrechen = false;
      _treffer = null;
      _erledigt = 0;
      _gesamt = 0;
    });
    final engine = await library.faceEngineHalter.leihen();
    if (engine == null) {
      if (mounted) setState(() => _laeuft = false);
      melde.warnung(t.ausrKeinModell);
      return;
    }
    final gefunden = <_Treffer>[];
    try {
      final kandidaten = await library.db.kandidatenFuerAusrichtung(
        nurOhneGesichter: _nurOhneGesichter,
      );
      if (!mounted) return;
      setState(() => _gesamt = kandidaten.length);
      for (final asset in kandidaten) {
        if (_abbrechen || !mounted) break;
        try {
          final bild = await library.auswertungen.decodeAsset(asset);
          if (bild != null) {
            final befund = await erkenneAusrichtung(bild, engine);
            if (befund != null) gefunden.add(_Treffer(asset, befund));
          }
        } catch (_) {
          // Eine Datei, die sich nicht lesen lässt, ist kein Vorschlag.
        }
        if (mounted) setState(() => _erledigt++);
      }
    } finally {
      library.faceEngineHalter.zurueckgeben();
    }
    if (!mounted) return;
    setState(() {
      _laeuft = false;
      _treffer = gefunden;
    });
  }

  Future<void> _drehen() async {
    final t = AppTexte.of(context);
    final gewaehlt = [
      for (final x in _treffer ?? const <_Treffer>[])
        if (x.gewaehlt) x,
    ];
    if (gewaehlt.isEmpty) return;
    setState(() {
      _laeuft = true;
      _erledigt = 0;
      _gesamt = gewaehlt.length;
    });
    var gedreht = 0, gescheitert = 0;
    // Je Drehung eine Vorgabe, die nur den Zuschnitt dreht – über
    // denselben Weg wie „Entwicklung übertragen“.
    for (final r in const [1, 2, 3]) {
      final ids = [
        for (final x in gewaehlt)
          if (x.ausrichtung.vierteldrehungen == r) x.asset.id,
      ];
      if (ids.isEmpty) continue;
      final vorgabe = Entwicklungswerte(
        regler: DevelopAdjustments(zuschnitt: Bildzuschnitt(drehungen: r)),
      );
      await for (final stand in widget.library.uebertrageEntwicklung(
        ids,
        vorgabe: vorgabe,
      )) {
        if (stand.total == 0) continue;
        if (stand.gescheitert) gescheitert++;
        if (mounted) setState(() => _erledigt++);
        if (stand.getan case final getan?) gedreht += getan;
      }
    }
    if (!mounted) return;
    final erledigt = {for (final x in gewaehlt) x.asset.id};
    setState(() {
      _laeuft = false;
      _treffer = [
        for (final x in _treffer!)
          if (!erledigt.contains(x.asset.id)) x,
      ];
    });
    if (gescheitert > 0) {
      melde.warnung(t.ausrGedrehtMitFehlern(gedreht, gescheitert));
    } else {
      melde.erfolg(t.ausrGedreht(gedreht));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final treffer = _treffer;
    final gewaehlt = treffer?.where((x) => x.gewaehlt).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(t.ausrTitel)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(t.ausrText),
          const SizedBox(height: AppSpacing.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _nurOhneGesichter,
            onChanged: _laeuft
                ? null
                : (an) => setState(() => _nurOhneGesichter = an),
            title: Text(t.ausrNurOhneGesichter),
            subtitle: Text(t.ausrNurOhneGesichterText),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _laeuft ? null : _suche,
                icon: const Icon(Icons.screen_rotation_alt_outlined),
                label: Text(t.ausrSuchen),
              ),
              const SizedBox(width: AppSpacing.md),
              if (_laeuft && treffer == null)
                TextButton(
                  onPressed: () => setState(() => _abbrechen = true),
                  child: Text(t.allgAbbrechen),
                ),
            ],
          ),
          if (_laeuft) ...[
            const SizedBox(height: AppSpacing.md),
            LinearProgressIndicator(
              value: _gesamt == 0 ? null : _erledigt / _gesamt,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(t.ausrFortschritt(_erledigt, _gesamt)),
          ],
          if (treffer != null && !_laeuft) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              treffer.isEmpty ? t.ausrKeine : t.ausrGefunden(treffer.length),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [for (final x in treffer) _kachel(context, x)],
            ),
            if (treffer.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: gewaehlt == 0 ? null : _drehen,
                  child: Text(t.ausrDrehen(gewaehlt)),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                t.ausrDrehenHinweis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Das Vorschaubild schon so gedreht, wie es nachher steht – so sieht
  /// man auf einen Blick, ob der Vorschlag stimmt.
  Widget _kachel(BuildContext context, _Treffer x) {
    final t = AppTexte.of(context);
    final asset = x.asset;
    final vorschau = asset.thumbnailRelativePath ?? asset.relativePath;
    return SizedBox(
      width: 168,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => x.gewaehlt = !x.gewaehlt),
            child: Stack(
              children: [
                SizedBox(
                  width: 168,
                  height: 168,
                  child: RotatedBox(
                    quarterTurns: x.ausrichtung.vierteldrehungen,
                    child: bibliotheksbild(
                      widget.library.paths,
                      vorschau,
                      fit: BoxFit.contain,
                      cacheWidth: 336,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: Checkbox(
                    value: x.gewaehlt,
                    onChanged: (an) => setState(() => x.gewaehlt = an ?? false),
                  ),
                ),
              ],
            ),
          ),
          Text(
            t.ausrUmGrad(x.ausrichtung.vierteldrehungen * 90),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(
            asset.originalFileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
