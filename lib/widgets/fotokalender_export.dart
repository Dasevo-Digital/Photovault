import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/familientage.dart';
import 'package:kern/services/fotokalender.dart';

import '../l10n/app_localizations.dart';
import '../services/fotobuch.dart';
import '../services/fotokalender_pdf.dart';
import '../services/meldungsdienst.dart';
import '../services/native_image_converter.dart';
import '../services/platform/speicherort.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'einfuegbares_menue.dart';
import 'fotobuch_export.dart' show Fotobuchwandler, mitPdfEndung;

/// Was im Dialog gewählt wurde.
typedef Kalenderwahl = ({int jahr, Fotobuchformat format, String titel});

/// Längste Kante eines Monatsbildes: A4 quer in 300 dpi.
const kalenderBildPixel = 3508;

/// Macht aus [aufnahmen] einen Fotokalender als PDF (#607) – zwölf
/// Monate, je ein Foto, im Kalendarium die Familientage.
///
/// Nur Fotos und nichts Gesperrtes, wie beim Fotobuch.
Future<void> fotokalenderExportieren(
  BuildContext context,
  LibraryState library,
  List<AssetData> aufnahmen,
) async {
  final t = AppTexte.of(context);
  final sprache = Localizations.localeOf(context).toString();
  final material = MaterialLocalizations.of(context);
  final fotos = [
    for (final a in aufnahmen)
      if (a.type != 'VIDEO' && !a.isLocked) a,
  ];
  if (fotos.isEmpty) {
    melde.hinweis(t.fotobuchKeineFotos);
    return;
  }
  final wahl = await showDialog<Kalenderwahl>(
    context: context,
    builder: (_) => _KalenderDialog(anzahl: fotos.length),
  );
  if (wahl == null || !context.mounted) return;
  final pfad = await waehleSpeicherort(
    dialogTitel: t.fotobuchSpeichern,
    dateiname: mitPdfEndung(t.kalenderDateiname(wahl.jahr)),
    mitEndung: (pfad) => mitDateiendung(pfad, fotobuchFormatKuerzel),
  );
  if (pfad == null || !context.mounted) return;

  // Sonntag ist 0 bei Material, 7 bei DateTime.
  final wochenbeginn = material.firstDayOfWeekIndex == 0
      ? DateTime.sunday
      : material.firstDayOfWeekIndex;
  final kurz = DateFormat.E(sprache);
  final wochentage = [
    // Der 7. Januar 2024 war ein Sonntag.
    for (var i = 0; i < 7; i++)
      kurz.format(DateTime(2024, 1, 7 + (wochenbeginn % 7) + i)),
  ];

  final fenster = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      content: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(t.kalenderWirdErstellt)),
        ],
      ),
    ),
  );
  Object? fehler;
  var monate = 0;
  try {
    monate = await erstelleFotokalender(
      library,
      fotos,
      wahl,
      ziel: File(pfad),
      monatsname: (j, m) => DateFormat.yMMMM(sprache).format(DateTime(j, m)),
      wochentage: wochentage,
      wochenbeginn: wochenbeginn,
      eintrag: (f, namen) => kalendereintrag(t, f, namen),
    );
  } catch (e) {
    fehler = e;
  }
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  await fenster;
  if (fehler != null || monate == 0) leerenPlatzhalterEntfernen(pfad);
  if (fehler != null) {
    melde.fehler(t.fotobuchFehler('$fehler'));
  } else if (monate == 0) {
    melde.warnung(t.fotobuchKeineFotos);
  } else {
    melde.erfolg(t.kalenderFertig(File(pfad).uri.pathSegments.last));
  }
}

/// Wie ein Familientag im Kalendarium steht.
String kalendereintrag(AppTexte t, Familientag f, List<String> namen) {
  final wer = namen.join(' & ');
  return switch (f.art) {
    Familientagart.geburtstag =>
      f.verstorben
          ? t.kalenderGeburtstagVerstorben(wer, f.jahre)
          : t.kalenderGeburtstag(wer, f.jahre),
    Familientagart.todestag => t.kalenderTodestag(wer, f.jahre),
    Familientagart.hochzeitstag => t.kalenderHochzeitstag(wer, f.jahre),
  };
}

Future<Uint8List?> _nativ(File datei, {int? maxDimension}) =>
    NativeImageConverter.convertToJpegBytes(
      datei,
      maxDimension: maxDimension,
      quality: 0.9,
    );

/// Lädt die Monatsbilder, sammelt die Familientage und schreibt das PDF.
/// Gibt die Zahl der Monatsseiten zurück; 0, wenn kein Bild zu lesen war.
Future<int> erstelleFotokalender(
  LibraryState library,
  List<AssetData> fotos,
  Kalenderwahl wahl, {
  required File ziel,
  required String Function(int jahr, int monat) monatsname,
  required List<String> wochentage,
  required int wochenbeginn,
  required String Function(Familientag f, List<String> namen) eintrag,
  Fotobuchwandler wandle = _nativ,
}) async {
  final zuordnung = kalenderbilder([
    for (final a in fotos) (datum: a.anzeigeDatum, favorit: a.isFavorite),
  ]);
  final bilder = <int, Uint8List>{};
  for (final i in zuordnung.toSet()) {
    final a = fotos[i];
    final abgeleitet = a.restoredRelativePath ?? a.developedRelativePath;
    File datei;
    try {
      datei = await library.paths.bereit(abgeleitet ?? a.relativePath);
      if (!await datei.exists()) {
        datei = await library.paths.bereit(a.relativePath);
      }
    } catch (_) {
      datei = await library.paths.bereit(a.relativePath);
    }
    final roh = await wandle(datei, maxDimension: kalenderBildPixel);
    if (roh == null) continue;
    final jpeg = jpegOhneBeipackzettel(roh);
    if (jpegGroesse(jpeg) == null) continue;
    bilder[i] = jpeg;
  }
  if (bilder.isEmpty) return 0;
  // Ein Monat, dessen Bild nicht zu lesen war, nimmt das nächste lesbare.
  final lesbar = bilder.keys.toList();

  final feste = await familientageFuerKalender(library.db, wahl.jahr);
  final blaetter = <Kalenderblatt>[];
  for (var m = 1; m <= 12; m++) {
    final eintraege = <int, List<String>>{};
    for (final f in feste) {
      if (f.tag.month != m) continue;
      (eintraege[f.tag.day] ??= []).add(eintrag(f.fest, f.namen));
    }
    final i = zuordnung[m - 1];
    blaetter.add(
      Kalenderblatt(
        jpeg: bilder[i] ?? bilder[lesbar[(m - 1) % lesbar.length]]!,
        ueberschrift: monatsname(wahl.jahr, m),
        jahr: wahl.jahr,
        monat: m,
        eintraege: eintraege,
      ),
    );
  }
  final pdf = await baueFotokalender(
    blaetter: blaetter,
    wochentage: wochentage,
    wochenbeginn: wochenbeginn,
    format: wahl.format,
    schrift: await rootBundle.load(fotobuchSchriftDatei),
    titel: wahl.titel,
  );
  await ziel.writeAsBytes(pdf, flush: true);
  return blaetter.length;
}

class _KalenderDialog extends StatefulWidget {
  const _KalenderDialog({required this.anzahl});

  final int anzahl;

  @override
  State<_KalenderDialog> createState() => _KalenderDialogState();
}

class _KalenderDialogState extends State<_KalenderDialog> {
  // Ab September plant man meist das nächste Jahr.
  late int _jahr = DateTime.now().month >= 9
      ? DateTime.now().year + 1
      : DateTime.now().year;
  var _format = Fotobuchformat.a4Hoch;
  late final _titel = TextEditingController(text: '$_jahr');

  @override
  void dispose() {
    _titel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final heuer = DateTime.now().year;
    return AlertDialog(
      title: Text(t.kalenderTitel),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.kalenderErklaerung(widget.anzahl)),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Text(t.kalenderJahr),
                const SizedBox(width: AppSpacing.md),
                DropdownButton<int>(
                  value: _jahr,
                  onChanged: (j) {
                    if (j == null) return;
                    setState(() {
                      if (_titel.text == '$_jahr') _titel.text = '$j';
                      _jahr = j;
                    });
                  },
                  items: [
                    for (var j = heuer - 1; j <= heuer + 2; j++)
                      DropdownMenuItem(value: j, child: Text('$j')),
                  ],
                ),
                const SizedBox(width: AppSpacing.xl),
                Text(t.fotobuchFormat),
                const SizedBox(width: AppSpacing.md),
                DropdownButton<Fotobuchformat>(
                  value: _format,
                  onChanged: (f) => setState(() => _format = f ?? _format),
                  items: [
                    for (final f in Fotobuchformat.values)
                      DropdownMenuItem(
                        value: f,
                        child: Text(switch (f) {
                          Fotobuchformat.a4Hoch => t.fotobuchA4Hoch,
                          Fotobuchformat.a4Quer => t.fotobuchA4Quer,
                          Fotobuchformat.quadrat => t.fotobuchQuadrat,
                        }),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _titel,
              contextMenuBuilder: einfuegbaresMenue,
              decoration: InputDecoration(labelText: t.kalenderDeckblatt),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            jahr: _jahr,
            format: _format,
            titel: _titel.text.trim(),
          )),
          child: Text(t.kalenderErstellen),
        ),
      ],
    );
  }
}
