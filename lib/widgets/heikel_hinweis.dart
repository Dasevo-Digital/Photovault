import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/heikle_fotos.dart';
import 'package:kern/services/storage_paths.dart';

import '../l10n/app_localizations.dart';
import '../state/library_state.dart';
import 'bibliotheksbild.dart';

/// Was nach dem Hinweis auf heikle Fotos geteilt wird (#727).
class Heikelergebnis {
  const Heikelergebnis._(this.assets, [this._db, this._trotzdem = const []]);

  /// Was hinausgeht.
  final List<AssetData> assets;

  final AppDatabase? _db;

  /// Die heiklen, bei denen „Trotzdem teilen“ gewählt wurde.
  final List<String> _trotzdem;

  /// Merkt sich „Trotzdem teilen“, sobald das Paket bzw. die Weitergabe
  /// wirklich entstanden ist – danach fragt bei diesen Fotos keine App
  /// mehr. Vorher nicht: Bricht der Nutzer danach ab (Passphrase,
  /// Speicherort, Teilen-Dialog) oder scheitert es, wird beim nächsten Mal
  /// wieder gefragt. Ein Fehler beim Merken bleibt still, mit derselben
  /// Folge.
  Future<void> geteilt() async {
    final db = _db;
    if (db == null || _trotzdem.isEmpty) return;
    try {
      await db.fuehreAus(TrotzdemTeilen(_trotzdem, DateTime.now()));
    } on Object catch (f) {
      debugPrint('Trotzdem teilen nicht gemerkt: $f');
    }
  }
}

/// Heikle Fotos vor dem Teilen (#727) am Rechner – wie im Browser und auf
/// dem Telefon, nur ohne Server: Bildvektoren und Textmodell der Suche
/// liegen hier.
///
/// Gibt zurück, was geteilt wird: [assets] unverändert („Trotzdem teilen“,
/// oder nichts wirkt heikel, oder es lässt sich nicht prüfen), ohne die
/// heiklen („Weglassen“) – `null`, wenn abgebrochen wurde. Ohne
/// Textmodell wird ohne Frage geteilt wie bisher: Es ist ein Hinweis, kein
/// Filter. Ist geteilt, ruft der Aufrufer [Heikelergebnis.geteilt].
///
/// [pruefung] nur für Tests – sonst die aus dem Textmodell der Bibliothek.
Future<Heikelergebnis?> heikleVorDemTeilen(
  BuildContext context,
  LibraryState library,
  List<AssetData> assets, {
  Heikelpruefung? pruefung,
}) async {
  if (assets.isEmpty) return Heikelergebnis._(assets);
  final p = pruefung ?? await heikelpruefungMit(library.clipTextHalter);
  if (p == null) return Heikelergebnis._(assets);
  final ids = await heikleUnter(library.db, [for (final a in assets) a.id], p);
  if (ids.isEmpty || !context.mounted) return Heikelergebnis._(assets);
  final heikel = {for (final id in ids) id};
  final wahl = await showDialog<_Wahl>(
    context: context,
    builder: (context) => _Heikeldialog(
      paths: library.paths,
      aufnahmen: [
        for (final a in assets)
          if (heikel.contains(a.id)) a,
      ],
    ),
  );
  switch (wahl) {
    case null:
      return null;
    case _Wahl.trotzdem:
      return Heikelergebnis._(assets, library.db, ids);
    case _Wahl.weglassen:
      return Heikelergebnis._([
        for (final a in assets)
          if (!heikel.contains(a.id)) a,
      ]);
  }
}

enum _Wahl { trotzdem, weglassen }

class _Heikeldialog extends StatelessWidget {
  const _Heikeldialog({required this.paths, required this.aufnahmen});

  final StoragePaths paths;
  final List<AssetData> aufnahmen;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final kante = (96 * MediaQuery.devicePixelRatioOf(context)).round();
    return AlertDialog(
      title: Text(t.heikelTitel),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.heikelText(aufnahmen.length)),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.extent(
                shrinkWrap: true,
                maxCrossAxisExtent: 96,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (final a in aufnahmen)
                    Tooltip(
                      message: a.originalFileName,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: switch (a.thumbnailRelativePath) {
                          final pfad? => bibliotheksbild(
                            paths,
                            pfad,
                            fit: BoxFit.cover,
                            cacheWidth: kante,
                            errorBuilder: (_, _, _) => ColoredBox(
                              color: farben.surfaceContainerHighest,
                            ),
                          ),
                          null => ColoredBox(
                            color: farben.surfaceContainerHighest,
                          ),
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t.heikelHinweis,
              style: TextStyle(fontSize: 12, color: farben.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _Wahl.weglassen),
          child: Text(t.heikelWeglassen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _Wahl.trotzdem),
          child: Text(t.heikelTrotzdem),
        ),
      ],
    );
  }
}
