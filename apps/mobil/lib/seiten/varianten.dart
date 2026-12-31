import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/groessentext.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:uuid/uuid.dart';

import '../bilder.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';

/// Varianten wie am Rechner (#219): mehrere Fassungen derselben Aufnahme
/// unter einer Hauptversion – ein gewöhnlicher Stapel mit der Kennung
/// `variante:…` (kern/db/abfragen/serien.dart), mit denselben Befehlen.

/// Stapelt [zeilen] als Varianten, nachdem die Hauptversion gewählt ist.
/// Gibt zurück, ob es geschah.
Future<bool> variantenBilden(
  BuildContext context,
  Sitzung sitzung,
  List<Rasterzeile> zeilen,
) async {
  if (zeilen.length < 2) return false;
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  // Ein Foto gehört höchstens zu einem Stapel – Serie oder Varianten.
  if (zeilen.any((z) => z.stackId != null)) {
    bote.showSnackBar(SnackBar(content: Text(t.variantenSchonGestapelt)));
    return false;
  }
  final aufnahmen = {
    for (final a in await sitzung.db.assetsByIds([
      for (final z in zeilen) z.id,
    ]))
      a.id: a,
  };
  if (!context.mounted) return false;
  final haupt = await hauptversionWaehlen(context, sitzung.paths, [
    for (final z in zeilen) ?aufnahmen[z.id],
  ], jetzt: zeilen.first.id);
  if (haupt == null) return false;
  final variantenId = const Uuid().v4();
  await sitzung.db.fuehreAus(
    VariantenBilden(variantenId, [for (final z in zeilen) z.id], haupt),
  );
  bote.showSnackBar(
    SnackBar(
      content: Text(t.variantenGebildet(zeilen.length)),
      persist: false,
      action: SnackBarAction(
        label: t.variantenRueckgaengig,
        onPressed: () => sitzung.db.fuehreAus(
          VariantenAufloesen(variantenstapelId(variantenId)),
        ),
      ),
    ),
  );
  return true;
}

/// Was eine Fassung neben ihrem Namen auszeichnet (#775): bei einem Video
/// die Länge, sonst die Pixel, dazu die Grösse der Datei – etwa
/// „0:42 · 180.0 MB“. Zeitlupe und Original-Clip heissen oft gleich.
String fassungsangaben(AssetData a) {
  final dauer = a.durationSeconds;
  final (breite, hoehe) = (a.widthPx, a.heightPx);
  return [
    if (a.type == 'VIDEO') ...[
      if (dauer != null && dauer > 0) videodauer(dauer),
    ] else if (breite != null && hoehe != null)
      '$breite × $hoehe',
    if (a.fileSizeBytes > 0) groessentext(a.fileSizeBytes),
  ].join(' · ');
}

/// Fragt nach der Hauptversion unter [fassungen]; [jetzt] ist vorgewählt.
/// Jede Fassung zeigt ihr Vorschaubild und [fassungsangaben] (#775).
/// `null` heisst abgebrochen.
Future<String?> hauptversionWaehlen(
  BuildContext context,
  StoragePaths paths,
  List<AssetData> fassungen, {
  required String jetzt,
}) {
  var gewaehlt = jetzt;
  return showDialog<String>(
    context: context,
    builder: (context) {
      final t = AppTexte.of(context);
      return StatefulBuilder(
        builder: (context, setze) => AlertDialog(
          title: Text(t.variantenHauptWaehlen),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.variantenHauptText),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final f in fassungen)
                        ListTile(
                          leading: SizedBox.square(
                            dimension: 48,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Miniatur(
                                paths: paths,
                                relativ: f.thumbnailRelativePath,
                              ),
                            ),
                          ),
                          title: Text(f.originalFileName),
                          subtitle: switch (fassungsangaben(f)) {
                            '' => null,
                            final angaben => Text(angaben),
                          },
                          trailing: Icon(
                            f.id == gewaehlt
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                          ),
                          selected: f.id == gewaehlt,
                          onTap: () => setze(() => gewaehlt = f.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.abbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, gewaehlt),
              child: Text(t.speichern),
            ),
          ],
        ),
      );
    },
  );
}

/// Wechselt die Hauptversion des Variantenstapels [stackId], dessen
/// Fassungen [mitglieder] sind. Gibt zurück, ob sich etwas änderte.
Future<bool> hauptversionWechseln(
  BuildContext context,
  Sitzung sitzung,
  String stackId,
  List<AssetData> mitglieder,
) async {
  final jetzt = mitglieder
      .firstWhere((a) => a.isStackCover, orElse: () => mitglieder.first)
      .id;
  final neu = await hauptversionWaehlen(
    context,
    sitzung.paths,
    mitglieder,
    jetzt: jetzt,
  );
  if (neu == null || neu == jetzt) return false;
  await sitzung.db.fuehreAus(VariantenHauptbildSetzen(stackId, neu));
  return true;
}

/// Zeigt die Fassungen von [stackId] wieder einzeln – nach Rückfrage.
/// Gibt zurück, ob es geschah.
Future<bool> variantenAufloesen(
  BuildContext context,
  Sitzung sitzung,
  String stackId,
  int anzahl,
) async {
  final ja = await showDialog<bool>(
    context: context,
    builder: (context) {
      final t = AppTexte.of(context);
      return AlertDialog(
        content: Text(t.variantenEinzelnFrage(anzahl)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.variantenEinzeln),
          ),
        ],
      );
    },
  );
  if (ja != true) return false;
  await sitzung.db.fuehreAus(VariantenAufloesen(stackId));
  return true;
}
