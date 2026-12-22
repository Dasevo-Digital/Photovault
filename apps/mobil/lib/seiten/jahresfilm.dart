import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gelaende/diashow.dart' as video;
import 'package:gelaende/flugvideo.dart' show Videoschreiber;
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/rueckblickseite.dart' show Jahresinhalt;
import 'package:zierbild/zierschrift.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'diashow.dart' show schreibeFotovideo;
import 'jahresende.dart' show jahreszahlenZeile;
import 'landschaft.dart' show HandyVideoschreiber;

/// Wer den Jahresfilm schreibt: auf dem iPhone AVFoundation wie bei der
/// Diashow, in Tests eine Attrappe. `null`, wo kein Video entstehen kann –
/// dann bietet der Jahresrückblick den Film nicht an.
@visibleForTesting
Videoschreiber? jahresfilmSchreiber = Platform.isIOS
    ? const HandyVideoschreiber()
    : null;

/// Ob der Jahresrückblick den Film für [inhalt] anbietet.
bool jahresfilmMoeglich(Jahresinhalt inhalt) =>
    jahresfilmSchreiber != null && inhalt.film.isNotEmpty;

/// Die Kapitel, wie sie in den Film kommen: höchstens
/// [video.diashowHoechstensBilder] Fotos, von hinten gekürzt, und kein
/// Kapitel ohne Fotos – wie [video.Diashowbilder.jahresfilm] rechnet.
List<({int monat, List<AssetData> fotos})> _kapitel(Jahresinhalt inhalt) {
  final kapitel = <({int monat, List<AssetData> fotos})>[];
  var frei = video.diashowHoechstensBilder;
  for (final k in inhalt.film) {
    final fotos = k.fotos.take(frei).toList();
    if (fotos.isEmpty) continue;
    kapitel.add((monat: k.monat, fotos: fotos));
    frei -= fotos.length;
  }
  return kapitel;
}

/// **Der Jahresfilm (#685)** aus dem Jahresrückblick: Titelkarte mit der
/// Jahreszahl, je Monat eine Karte mit seinem Namen und den besten zwei
/// bis vier Fotos, am Ende eine Karte mit den Zahlen des Jahres – dieselbe
/// Zeile wie auf der Karte zum Jahresende ([jahreszahlenZeile]).
///
/// Vorher war das Video zum Rückblick eine flache Diashow ohne Gliederung.
/// Die Auswahl rechnet der Kern ([Jahresinhalt.film]), den Takt mit den
/// Kapiteln und das Malen das Paket `gelaende`
/// ([video.Diashowbilder.jahresfilm]) – am Rechner und im Browser
/// genauso. Geschrieben wird wie die Diashow als Video
/// ([schreibeFotovideo]); danach steht der Film zum Ansehen und Teilen da.
Future<void> erstelleJahresfilm(
  BuildContext context, {
  required Sitzung sitzung,
  required int jahr,
  required Jahresinhalt inhalt,
}) async {
  final schreiber = jahresfilmSchreiber;
  final kapitel = _kapitel(inhalt);
  if (schreiber == null || kapitel.isEmpty) return;
  final t = AppTexte.of(context);
  final sprache = Localizations.localeOf(context).toLanguageTag();
  final monat = DateFormat.MMMM(sprache);
  final anzahl = kapitel.fold(0, (n, k) => n + k.fotos.length);
  final dauer = video.diashowAblaufDauer(
    video.jahresfilmAblauf([for (final k in kapitel) k.fotos.length]),
  );
  final sekunden = dauer.inSeconds % 60;
  final laenge = '${dauer.inMinutes}:${'$sekunden'.padLeft(2, '0')}';
  final titel = t.jrFilmTitel(jahr);
  final los = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(titel),
      content: Text(t.jrFilmUmfang(anzahl, laenge)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(t.abbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(t.diashowVideoErstellen),
        ),
      ],
    ),
  );
  if (los != true || !context.mounted) return;
  final schluss = (
    titel: '$jahr',
    untertitel: jahreszahlenZeile(t, inhalt.zahlen),
  );
  await schreibeFotovideo(
    context,
    sitzung: sitzung,
    fotos: [
      for (final k in kapitel)
        for (final a in k.fotos) Rasterzeile.aus(a),
    ],
    titel: titel,
    schreiber: schreiber,
    bilder: (dateien) {
      // Die Dateien kommen in der Folge der Fotos zurück; abgebrochen
      // können es weniger sein.
      final kapitelkarten = <video.Diashowkapitel>[];
      var i = 0;
      for (final k in kapitel) {
        final bis = (i + k.fotos.length).clamp(0, dateien.length);
        kapitelkarten.add((
          titel: monat.format(DateTime(jahr, k.monat)),
          untertitel: null,
          dateien: dateien.sublist(i.clamp(0, bis), bis),
        ));
        i += k.fotos.length;
      }
      return video.Diashowbilder.jahresfilm(
        kapitel: kapitelkarten,
        titel: '$jahr',
        untertitel: t.jrFilmUntertitel,
        schluss: schluss,
        schrift: zierschrift,
      );
    },
  );
}
