import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/kalender_bibliothek.dart';
import 'package:kern/services/kalendertermine.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';

/// Wann ein Termin war, kurz: „14. Juni 2025“ oder „20.–26. Juli 2025“.
String terminzeitraum(Termin t, String sprache) {
  final letzter = t.ganztaegig
      ? DateTime(t.bis.year, t.bis.month, t.bis.day - 1)
      : t.bis.subtract(const Duration(milliseconds: 1));
  final von = DateTime(t.von.year, t.von.month, t.von.day);
  final bis = DateTime(letzter.year, letzter.month, letzter.day);
  final lang = DateFormat.yMMMd(sprache);
  if (!bis.isAfter(von)) return lang.format(von);
  return '${DateFormat.MMMd(sprache).format(von)} – ${lang.format(bis)}';
}

/// „Termine als Album“ (#763): Termine aus dem Familienkalender mit
/// mehreren Fotos, zu denen es noch kein gleichnamiges Album gibt – ein
/// Tipp legt es an und füllt es. Ohne Kalender oder ohne Vorschlag zeigt
/// es nichts.
class Terminalben extends StatefulWidget {
  const Terminalben({super.key, required this.library});

  final LibraryState library;

  @override
  State<Terminalben> createState() => _TerminalbenState();
}

class _TerminalbenState extends State<Terminalben> {
  late Future<List<Terminalbum>> _vorschlaege = _laden();
  final _angelegt = <String>{};

  Future<List<Terminalbum>> _laden() =>
      termineAlsAlben(widget.library.db, widget.library.termine);

  Future<void> _lege(Terminalbum v) async {
    final t = AppTexte.of(context);
    final id = const Uuid().v4();
    try {
      await widget.library.db.fuehreAus(
        AlbumAnlegen(id, v.name, DateTime.now()),
      );
      await widget.library.db.fuehreAus(AlbumFuellen(id, v.ids));
    } on Object catch (e) {
      melde.fehler('$e');
      return;
    }
    melde.erfolg(t.vorschlaegeTerminAngelegt(v.name));
    if (!mounted) return;
    setState(() {
      _angelegt.add(v.name);
      _vorschlaege = _laden();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    return FutureBuilder<List<Terminalbum>>(
      future: _vorschlaege,
      builder: (context, schnappschuss) {
        final liste = [
          for (final v in schnappschuss.data ?? const <Terminalbum>[])
            if (!_angelegt.contains(v.name)) v,
        ];
        if (liste.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(),
            Text(
              t.vorschlaegeTermineTitel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              t.vorschlaegeTermineText,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            for (final v in liste)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(v.name),
                subtitle: Text(
                  t.vorschlaegeTerminFotos(
                    terminzeitraum(v.termin, sprache),
                    v.ids.length,
                  ),
                ),
                trailing: TextButton.icon(
                  onPressed: () => unawaited(_lege(v)),
                  icon: const Icon(Icons.photo_album_outlined),
                  label: Text(t.vorschlaegeTerminAnlegen),
                ),
              ),
          ],
        );
      },
    );
  }
}
