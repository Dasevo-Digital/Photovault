import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:kern/db/database.dart';
import '../l10n/app_localizations.dart';
import '../services/platform/speicherort.dart';
import 'package:kern/services/asset_display_path.dart';
import '../services/diashow.dart';
import '../services/flugvideo.dart';
import '../services/meldungsdienst.dart';
import '../services/tonspur.dart';
import '../state/library_state.dart';
import '../theme/zierbaum_farben.dart' show zierschrift;

/// Nur die Fotos aus [aufnahmen], ohne Gesperrtes – siehe
/// [diashowExportieren].
List<AssetData> _nurFotos(Iterable<AssetData> aufnahmen) => [
  for (final a in aufnahmen)
    if (a.type != 'VIDEO' && !a.isLocked) a,
];

/// Macht aus [aufnahmen] eine Diashow als MP4 – mit Rückfrage nach dem
/// Ziel und einem Fenster, das den Fortschritt zeigt und abbrechen lässt.
///
/// Nur Fotos: Ein Video in einer Diashow müsste mitlaufen, und das kann
/// diese Ausgabe nicht. Gesperrte Aufnahmen bleiben ebenfalls draussen –
/// ein Video, das man weitergibt, ist kein Ort für den Tresor.
Future<void> diashowExportieren(
  BuildContext context,
  LibraryState library,
  List<AssetData> aufnahmen, {
  required String titel,
  String? untertitel,
  required String dateiname,
}) async {
  final t = AppTexte.of(context);
  final alleFotos = _nurFotos(aufnahmen);
  final fotos = alleFotos.take(diashowHoechstensBilder).toList();
  await _videoExportieren(
    context,
    anzahl: fotos.length,
    // Gesagt, nicht still gekürzt – wie beim Fotobuch (BEA-109).
    gekuerzt: alleFotos.length > fotos.length,
    dateiname: dateiname,
    fenstertitel: t.diashowWirdErstellt,
    bilder: () async => Diashowbilder(
      dateien: [for (final a in fotos) await _datei(library, a)],
      titel: titel,
      untertitel: untertitel,
      schrift: zierschrift,
    ),
  );
}

/// Ein Kapitel des Jahresfilms: seine Karte (der Monat) und seine Fotos.
typedef Jahresfilmkapitel = ({String titel, List<AssetData> fotos});

/// Alles, was der Jahresfilm (#685) braucht – zusammengestellt auf der
/// Seite des Jahresrückblicks, geschrieben von [jahresfilmExportieren].
typedef Jahresfilmauftrag = ({
  /// Die Titelkarte: die Jahreszahl …
  String titel,

  /// … und eine Zeile darunter.
  String? untertitel,

  /// Je Monat mit Fotos ein Kapitel, Januar zuerst.
  List<Jahresfilmkapitel> kapitel,

  /// Die Schlusskarte mit den Zahlen der Seite.
  Diashowkarte schluss,

  /// Der vorgeschlagene Dateiname, etwa `jahresfilm-2026.mp4`.
  String dateiname,
});

/// Die Bilder des Jahresfilms aus [auftrag] – [dateien] hat je Kapitel die
/// Dateien seiner Fotos, in derselben Folge. Ein Kapitel ohne Datei fällt
/// samt Karte weg ([Diashowbilder.jahresfilm]).
Diashowbilder jahresfilmbilder(
  Jahresfilmauftrag auftrag,
  List<List<File>> dateien, {
  String? schrift,
}) => Diashowbilder.jahresfilm(
  kapitel: [
    for (var i = 0; i < auftrag.kapitel.length; i++)
      (titel: auftrag.kapitel[i].titel, untertitel: null, dateien: dateien[i]),
  ],
  titel: auftrag.titel,
  untertitel: auftrag.untertitel,
  schluss: auftrag.schluss,
  schrift: schrift,
);

/// Schreibt den Jahresfilm (#685) als MP4: Titelkarte mit dem Jahr, je
/// Monat eine Karte und seine Fotos, am Ende die Zahlen. Rückfragen,
/// Musik, Fortschritt und Abbrechen wie bei [diashowExportieren]; die
/// Musik läuft so lang wie der Film ([Diashowbilder.dauer]).
Future<void> jahresfilmExportieren(
  BuildContext context,
  LibraryState library,
  Jahresfilmauftrag auftrag,
) async {
  final t = AppTexte.of(context);
  final kapitel = [
    for (final k in auftrag.kapitel)
      if (_nurFotos(k.fotos) case final fotos when fotos.isNotEmpty)
        (titel: k.titel, fotos: fotos),
  ];
  final alle = kapitel.fold(0, (n, k) => n + k.fotos.length);
  final anzahl = math.min(alle, diashowHoechstensBilder);
  await _videoExportieren(
    context,
    anzahl: anzahl,
    gekuerzt: alle > anzahl,
    dateiname: auftrag.dateiname,
    fenstertitel: t.jahresfilmWirdErstellt,
    bilder: () async {
      // Nur bereitstellen, was in den Film kommt – am verbundenen Rechner
      // heisst bereitstellen herunterladen.
      var frei = anzahl;
      final dateien = <List<File>>[];
      for (final k in kapitel) {
        final dabei = k.fotos.take(frei).toList();
        frei -= dabei.length;
        dateien.add([for (final a in dabei) await _datei(library, a)]);
      }
      return jahresfilmbilder(
        (
          titel: auftrag.titel,
          untertitel: auftrag.untertitel,
          kapitel: kapitel,
          schluss: auftrag.schluss,
          dateiname: auftrag.dateiname,
        ),
        dateien,
        schrift: zierschrift,
      );
    },
  );
}

Future<File> _datei(LibraryState library, AssetData a) =>
    library.paths.bereit(displayRelativePath(a, mitAnsichtsbild: false));

/// Der gemeinsame Weg von Diashow und Jahresfilm in die Datei: Musik
/// erfragen, Ziel wählen, im Fenster mit Fortschritt [bilder] schreiben,
/// danach melden. [anzahl] Fotos kommen ins Video.
Future<void> _videoExportieren(
  BuildContext context, {
  required int anzahl,
  required bool gekuerzt,
  required String dateiname,
  required String fenstertitel,
  required Future<Diashowbilder> Function() bilder,
}) async {
  final t = AppTexte.of(context);
  if (anzahl == 0) {
    melde.hinweis(t.diashowKeineFotos);
    return;
  }
  if (!await videoausgabeMoeglich()) {
    melde.warnung(t.flugVideoKeinWerkzeug);
    return;
  }
  if (!context.mounted) return;
  final musik = await _frageNachMusik(context);
  if (musik == null || !context.mounted) return;
  final pfad = await waehleSpeicherort(
    dialogTitel: t.diashowSpeichern,
    dateiname: dateiname,
    mitEndung: (pfad) => mitDateiendung(pfad, 'mp4'),
  );
  if (pfad == null || !context.mounted) return;
  final ziel = File(pfad);

  final stand = ValueNotifier<double>(0);
  var abbrechen = false;
  final fenster = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (kontext) => AlertDialog(
      title: Text(fenstertitel),
      content: ValueListenableBuilder<double>(
        valueListenable: stand,
        builder: (_, anteil, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: anteil),
            const SizedBox(height: 8),
            Text(t.diashowUmfang(anzahl)),
            if (gekuerzt) ...[
              const SizedBox(height: 4),
              Text(t.diashowGekuerzt(diashowHoechstensBilder)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => abbrechen = true,
          child: Text(t.allgAbbrechen),
        ),
      ],
    ),
  );

  // Mit Musik entsteht das stumme Video erst daneben; die Tonspur kommt
  // im zweiten Schritt und schreibt das Ziel (siehe tonspur.dart).
  final stumm = musik.datei == null
      ? ziel
      : File(
          '${(await Directory.systemTemp.createTemp('pv_diashow_')).path}'
          '/stumm.mp4',
        );
  Videoergebnis ergebnis;
  try {
    final b = await bilder();
    // Die Musik läuft so lang wie das Video – beim Jahresfilm mit seinen
    // Karten länger als Titel plus Fotos.
    final dauer = b.dauer;
    ergebnis = await schreibeDiashowbilder(
      ziel: stumm,
      bilder: b,
      fortschritt: (a) => stand.value = a * (musik.datei == null ? 1 : 0.9),
      abbruch: () => abbrechen,
    );
    if (musik.datei case final ton?) {
      if (ergebnis.ausgang == Videoausgang.fertig && !abbrechen) {
        ergebnis = await unterlegeMusik(
          video: stumm,
          musik: ton,
          ziel: ziel,
          dauer: dauer,
        );
        stand.value = 1;
      }
    }
  } on Object catch (e) {
    // Etwa ein Foto, das sich nicht holen liess: Das Fenster muss trotzdem
    // zugehen, sonst stünde es ohne Ausweg da.
    ergebnis = (ausgang: Videoausgang.fehler, meldung: '$e');
  }
  if (musik.datei != null) {
    try {
      await stumm.parent.delete(recursive: true);
    } on FileSystemException {
      // Liegt im temporären Ordner; das System räumt ihn ohnehin.
    }
  }
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  await fenster;
  stand.dispose();
  // Ohne fertiges Video bliebe sonst der leere Platzhalter der
  // Speicherortwahl am Ziel liegen – mit Musik schreibt erst der zweite
  // Schritt dorthin (BEA-116).
  if (ergebnis.ausgang != Videoausgang.fertig) leerenPlatzhalterEntfernen(pfad);
  switch (ergebnis.ausgang) {
    case Videoausgang.fertig:
      melde.erfolg(
        [
          t.flugVideoFertig(ziel.uri.pathSegments.last),
          if (gekuerzt) t.diashowGekuerzt(diashowHoechstensBilder),
        ].join(' '),
      );
    case Videoausgang.abgebrochen:
      melde.hinweis(t.flugVideoAbgebrochen);
    case Videoausgang.keinWerkzeug:
      melde.warnung(t.flugVideoKeinWerkzeug);
    case Videoausgang.fehler:
      melde.warnung(t.flugVideoFehler(ergebnis.meldung ?? '?'));
  }
}

/// Die Antwort auf „mit Musik?": [datei] ist `null` für „ohne".
typedef _Musikwahl = ({File? datei});

/// Fragt, ob Musik unter die Diashow soll, und lässt sie gegebenenfalls
/// wählen. `null` heisst abgebrochen – dann entsteht kein Video.
Future<_Musikwahl?> _frageNachMusik(BuildContext context) async {
  final t = AppTexte.of(context);
  final mitMusik = await showDialog<bool>(
    context: context,
    builder: (kontext) => AlertDialog(
      title: Text(t.diashowMusikTitel),
      content: Text(t.diashowMusikText),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(kontext).pop(),
          child: Text(t.allgAbbrechen),
        ),
        TextButton(
          onPressed: () => Navigator.of(kontext).pop(false),
          child: Text(t.diashowOhneMusik),
        ),
        FilledButton(
          onPressed: () => Navigator.of(kontext).pop(true),
          child: Text(t.diashowMusikWaehlen),
        ),
      ],
    ),
  );
  if (mitMusik == null) return null;
  if (!mitMusik) return (datei: null);
  final wahl = await FilePicker.pickFile(
    dialogTitle: t.diashowMusikWaehlen,
    type: FileType.custom,
    allowedExtensions: tonEndungen,
  );
  final pfad = wahl?.path;
  return pfad == null ? null : (datei: File(pfad));
}
