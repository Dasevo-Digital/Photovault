import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/stichwortliste.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../services/platform/speicherort.dart';
import '../state/library_state.dart';

/// Stichwortliste einlesen und speichern (#511, angeregt von digiKam 8.8)
/// – zwei Karten für den Abschnitt „Interoperabilität“ der Werkzeuge.
class StichwortlisteKarten extends StatelessWidget {
  const StichwortlisteKarten({super.key, required this.library});

  final LibraryState library;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Column(
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.playlist_add_outlined),
            title: Text(t.werkzStichwortImportTitel),
            subtitle: Text(t.werkzStichwortImportText),
            isThreeLine: true,
            onTap: () => stichwortlisteEinlesen(context, library),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.text_snippet_outlined),
            title: Text(t.werkzStichwortExportTitel),
            subtitle: Text(t.werkzStichwortExportText),
            isThreeLine: true,
            onTap: () => stichwortlisteSpeichern(context, library),
          ),
        ),
      ],
    );
  }
}

/// Was eine eingelesene Liste neu anlegen würde.
@visibleForTesting
({List<String> neu, int vorhanden, int ordnung, int synonyme})
stichwortlistePlan(List<Stichwort> liste, Set<String> bekannt) {
  final neu = <String>[];
  var vorhanden = 0, ordnung = 0, synonyme = 0;
  for (final s in liste) {
    synonyme += s.synonyme.length;
    if (s.nurOrdnung) {
      ordnung++;
    } else if (bekannt.contains(s.name)) {
      vorhanden++;
    } else {
      neu.add(s.name);
    }
  }
  return (neu: neu, vorhanden: vorhanden, ordnung: ordnung, synonyme: synonyme);
}

Future<void> stichwortlisteEinlesen(
  BuildContext context,
  LibraryState library,
) async {
  final t = AppTexte.of(context);
  final wahl = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['txt'],
  );
  final pfad = wahl?.path;
  if (pfad == null || !context.mounted) return;
  try {
    final liste = liesStichwortliste(
      dekodiereStichwortliste(await File(pfad).readAsBytes()),
    );
    if (liste.isEmpty) {
      melde.warnung(t.stichwortLeer);
      return;
    }
    final bekannt = {for (final tag in await library.db.alleTags()) tag.name};
    final plan = stichwortlistePlan(liste, bekannt);
    if (!context.mounted) return;
    if (plan.neu.isEmpty) {
      melde.hinweis(t.stichwortNichtsNeues);
      return;
    }
    final ja = await showDialog<bool>(
      context: context,
      builder: (kontext) => AlertDialog(
        title: Text(t.stichwortFrage(plan.neu.length)),
        content: Text(
          [
            t.stichwortFrageText(liste.length, plan.vorhanden),
            if (plan.ordnung > 0) t.stichwortOrdnung(plan.ordnung),
            if (plan.synonyme > 0) t.stichwortSynonyme(plan.synonyme),
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(kontext, false),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(kontext, true),
            child: Text(t.stichwortAnlegen),
          ),
        ],
      ),
    );
    if (ja != true) return;
    await library.db.fuehreAus(SchlagwoerterAnlegen(plan.neu));
    melde.erfolg(t.stichwortAngelegt(plan.neu.length));
  } catch (e) {
    melde.warnung(t.stichwortFehler('$e'));
  }
}

Future<void> stichwortlisteSpeichern(
  BuildContext context,
  LibraryState library,
) async {
  final t = AppTexte.of(context);
  final namen = [for (final tag in await library.db.alleTags()) tag.name];
  if (namen.isEmpty) {
    melde.hinweis(t.stichwortKeine);
    return;
  }
  final ziel = await waehleSpeicherort(
    dialogTitel: t.werkzStichwortExportTitel,
    dateiname: 'Stichwoerter.txt',
    mitEndung: (p) => p.toLowerCase().endsWith('.txt') ? p : '$p.txt',
  );
  if (ziel == null) return;
  try {
    await File(
      ziel,
    ).writeAsString(schreibeStichwortliste(namen), encoding: utf8, flush: true);
    melde.erfolg(t.stichwortGespeichert(namen.length));
  } catch (e) {
    melde.warnung(t.stichwortFehler('$e'));
  }
}
