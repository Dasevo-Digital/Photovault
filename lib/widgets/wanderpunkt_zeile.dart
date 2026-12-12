import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/wanderobjekte.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import 'eigene_orte.dart' show radiusText;

/// Der Gipfel, die Hütte oder der Aussichtspunkt, an dem ein Foto
/// entstand (#606) – aus den Punkten, die eine Tour schon aus
/// OpenStreetMap geholt hat (siehe `WanderpunktAbfragen`). Ohne einen
/// solchen Punkt in der Nähe bleibt die Zeile leer.
class WanderpunktZeile extends StatefulWidget {
  const WanderpunktZeile({super.key, required this.db, required this.asset});

  final AppDatabase db;
  final AssetData asset;

  @override
  State<WanderpunktZeile> createState() => _WanderpunktZeileState();
}

class _WanderpunktZeileState extends State<WanderpunktZeile> {
  ({WanderpunkteData punkt, double meter})? _punkt;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void didUpdateWidget(WanderpunktZeile alt) {
    super.didUpdateWidget(alt);
    if (alt.asset.latitude != widget.asset.latitude ||
        alt.asset.longitude != widget.asset.longitude) {
      _lade();
    }
  }

  Future<void> _lade() async {
    final b = widget.asset.latitude, l = widget.asset.longitude;
    final p = b == null || l == null
        ? null
        : await widget.db.naechsterWanderpunkt(b, l);
    if (mounted) setState(() => _punkt = p);
  }

  @override
  Widget build(BuildContext context) {
    final p = _punkt;
    if (p == null) return const SizedBox.shrink();
    final t = AppTexte.of(context);
    final grau = Theme.of(context).colorScheme.onSurfaceVariant;
    final art = p.punkt.artNr >= 0 && p.punkt.artNr < Wanderart.values.length
        ? Wanderart.values[p.punkt.artNr]
        : null;
    final teile = [
      if (art != null) wanderartText(t, art),
      if (p.punkt.hoehe case final h?) '${h.round()} m',
      p.meter < 30
          ? t.wanderpunktHier
          : t.wanderpunktEntfernt(radiusText(context, p.meter)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(wanderartSymbol(art), size: 20, color: grau),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.punkt.name ?? ''),
                const SizedBox(height: 2),
                Text(
                  teile.join(' · '),
                  style: TextStyle(fontSize: 12, color: grau),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData wanderartSymbol(Wanderart? art) => switch (art) {
  Wanderart.gipfel => Icons.terrain_outlined,
  Wanderart.sattel => Icons.landscape_outlined,
  Wanderart.aussicht => Icons.visibility_outlined,
  Wanderart.huette || Wanderart.schutzhuette => Icons.cabin_outlined,
  Wanderart.quelle || Wanderart.wasserfall => Icons.water_drop_outlined,
  Wanderart.ruine => Icons.fort_outlined,
  Wanderart.wegweiser || null => Icons.signpost_outlined,
};

String wanderartText(AppTexte t, Wanderart art) => switch (art) {
  Wanderart.gipfel => t.wanderartGipfel,
  Wanderart.sattel => t.wanderartSattel,
  Wanderart.aussicht => t.wanderartAussicht,
  Wanderart.huette => t.wanderartHuette,
  Wanderart.schutzhuette => t.wanderartSchutzhuette,
  Wanderart.quelle => t.wanderartQuelle,
  Wanderart.wasserfall => t.wanderartWasserfall,
  Wanderart.wegweiser => t.wanderartWegweiser,
  Wanderart.ruine => t.wanderartRuine,
};
