import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';

import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';

// Schlagwörter und Farbmarken setzen (#538) – für eine Aufnahme in den
// Angaben und für eine Auswahl im Blatt unter dem Raster. Dieselben Befehle
// wie am Rechner und im Browser, also überall gleich sichtbar.

/// Die Farbmarken in der Reihenfolge des Rechners; die Schlüssel stehen so
/// in `Assets.colorLabel`.
const farbmarken = {
  'red': Color(0xFFE53935),
  'yellow': Color(0xFFFDD835),
  'green': Color(0xFF43A047),
  'blue': Color(0xFF1E88E5),
  'purple': Color(0xFF8E24AA),
};

/// Der Name einer Farbmarke – für VoiceOver: Die Kreise tragen keinen Text.
String farbname(AppTexte t, String schluessel) => switch (schluessel) {
  'red' => t.farbeRot,
  'yellow' => t.farbeGelb,
  'green' => t.farbeGruen,
  'blue' => t.farbeBlau,
  'purple' => t.farbeViolett,
  _ => schluessel,
};

/// Fünf Kreise, einer je Farbe. Ein Tipp auf die gewählte nimmt sie wieder
/// ab (`null`) – wie am Rechner.
class Farbmarkenwahl extends StatelessWidget {
  const Farbmarkenwahl({super.key, required this.farbe, required this.wahl});

  final String? farbe;
  final ValueChanged<String?> wahl;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final rand = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 4,
      children: [
        for (final MapEntry(key: k, value: c) in farbmarken.entries)
          Semantics(
            label: farbname(t, k),
            selected: farbe == k,
            button: true,
            excludeSemantics: true,
            child: IconButton(
              tooltip: farbname(t, k),
              onPressed: () => wahl(farbe == k ? null : k),
              icon: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: farbe == k ? Border.all(color: rand, width: 3) : null,
                ),
                child: farbe == k
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// Fragt nach der Farbmarke für [anzahl] Aufnahmen. `''` heisst „keine“,
/// `null` abgebrochen.
Future<String?> frageFarbmarke(BuildContext context, int anzahl) =>
    showDialog<String>(
      context: context,
      builder: (context) {
        final t = AppTexte.of(context);
        return AlertDialog(
          title: Text(t.farbeTitel(anzahl)),
          content: Farbmarkenwahl(
            farbe: null,
            wahl: (f) => Navigator.pop(context, f ?? ''),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: Text(t.farbeKeine),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.abbrechen),
            ),
          ],
        );
      },
    );

/// Fragt nach einem Schlagwort – mit den vorhandenen als Vorschlag, damit
/// aus „Urlaub“ nicht nebenbei „urlaub“ wird. `null` heisst abgebrochen.
Future<String?> frageSchlagwort(BuildContext context, AppDatabase db) async {
  final vorhanden = [for (final s in await db.alleTags()) s.name];
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    builder: (_) => _Schlagwortfrage(vorhanden: vorhanden),
  );
}

class _Schlagwortfrage extends StatefulWidget {
  const _Schlagwortfrage({required this.vorhanden});

  final List<String> vorhanden;

  @override
  State<_Schlagwortfrage> createState() => _SchlagwortfrageState();
}

class _SchlagwortfrageState extends State<_Schlagwortfrage> {
  var _text = '';

  void _fertig([String? wahl]) {
    final name = (wahl ?? _text).trim();
    if (name.isEmpty) return;
    // Gross und klein wie das vorhandene – sonst entstünde ein zweites.
    final gleich = widget.vorhanden.where(
      (v) => v.toLowerCase() == name.toLowerCase(),
    );
    Navigator.pop(context, gleich.firstOrNull ?? name);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.schlagwortHinzufuegen),
      content: Autocomplete<String>(
        optionsBuilder: (v) {
          final q = v.text.trim().toLowerCase();
          if (q.isEmpty) return const [];
          return widget.vorhanden
              .where((s) => s.toLowerCase().contains(q))
              .take(8);
        },
        onSelected: _fertig,
        fieldViewBuilder: (context, feld, fokus, abschicken) => TextField(
          controller: feld,
          focusNode: fokus,
          autofocus: true,
          contextMenuBuilder: einfuegbaresMenue,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: t.schlagwortFeld,
            border: const OutlineInputBorder(),
          ),
          onChanged: (s) => _text = s,
          onSubmitted: (_) => _fertig(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.abbrechen),
        ),
        FilledButton(
          onPressed: () => _fertig(),
          child: Text(t.schlagwortAnheften),
        ),
      ],
    );
  }
}

/// Die Schlagwörter einer Auswahl: was davon wie oft vorkommt, je mit
/// „Entfernen“, und darunter „Hinzufügen“ für alle.
Future<void> schlagwoerterDerAuswahl(
  BuildContext context,
  AppDatabase db,
  List<String> ids,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _Schlagwortblatt(db: db, ids: ids),
);

class _Schlagwortblatt extends StatefulWidget {
  const _Schlagwortblatt({required this.db, required this.ids});

  final AppDatabase db;
  final List<String> ids;

  @override
  State<_Schlagwortblatt> createState() => _SchlagwortblattState();
}

class _SchlagwortblattState extends State<_Schlagwortblatt> {
  /// Je Schlagwort die Aufnahmen der Auswahl, die es tragen.
  List<(TagData, List<String>)>? _stand;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    final je = <String, (TagData, List<String>)>{};
    for (final id in widget.ids) {
      for (final s in await widget.db.tagsForAsset(id)) {
        (je[s.id] ??= (s, <String>[])).$2.add(id);
      }
    }
    final stand = je.values.toList()
      ..sort((a, b) => a.$1.name.toLowerCase().compareTo(b.$1.name));
    if (mounted) setState(() => _stand = stand);
  }

  Future<void> _dazu() async {
    final name = await frageSchlagwort(context, widget.db);
    if (name == null) return;
    await widget.db.fuehreAus(SchlagwortAnheften(widget.ids, name));
    await _lade();
  }

  /// Nimmt es nur von dieser Auswahl; das Schlagwort selbst bleibt, wie
  /// beim Lösen an einer einzelnen Aufnahme.
  Future<void> _weg(TagData s, List<String> traeger) async {
    for (final id in traeger) {
      await widget.db.fuehreAus(SchlagwortLoesen(id, s.id));
    }
    await _lade();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final stand = _stand;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.schlagwoerterTitel(widget.ids.length),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (stand == null)
              const Center(child: CircularProgressIndicator())
            else if (stand.isEmpty)
              Text(t.schlagwoerterKeine)
            else
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (s, traeger) in stand)
                    InputChip(
                      label: Text(
                        traeger.length == widget.ids.length
                            ? s.name
                            : '${s.name} (${traeger.length})',
                      ),
                      deleteButtonTooltipMessage: t.schlagwortEntfernen(s.name),
                      onDeleted: () => _weg(s, traeger),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _dazu,
              icon: const Icon(Icons.add),
              label: Text(t.schlagwortHinzufuegen),
            ),
          ],
        ),
      ),
    );
  }
}
