import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/db/rasterzeile.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'weitergabe.dart';

/// Was [ladeOriginale] geschafft hat: je Datei die Aufnahme, die Datei und
/// der Name, unter dem sie hinausgeht; dazu, was scheiterte und was aus
/// einer Privatzone liegen blieb (#542, nur mit `weitergabe`).
typedef Originalladung = ({
  List<(Rasterzeile, File, String)> geladen,
  int fehlgeschlagen,
  int ausgelassen,
});

/// Lädt die Originale von [zeilen] nacheinander – mit Fortschritt,
/// „Abbrechen“ und, wenn [bisherige] gesetzt ist, einem Knopf mit diesem
/// Text, der aufhört und mit dem weitermacht, was schon da ist (#540).
///
/// **Warum.** Vorher stand beim Teilen mehrerer Originale nur „Die
/// Originale werden geladen …“ – ohne Fortschritt, ohne Abbrechen, und
/// scheiterte eines, ging gar nichts. Jetzt zählt ein Fehlschlag nur für
/// seine Datei.
///
/// [jeDatei] läuft gleich nach dem Laden einer Datei (etwa: in Apple Fotos
/// ablegen); scheitert es, zählt die Datei als fehlgeschlagen. `null` heisst
/// abgebrochen – dann ist mit dem Geladenen nichts zu tun. Eine Datei, die
/// gerade lädt, wird noch fertig; danach hört es auf.
///
/// Mit [weitergabe] geht es ans Teilen (#542): Was in einer Privatzone
/// liegt, kommt ohne Ort, ein Video von dort bleibt liegen und zählt unter
/// `ausgelassen`. Ohne – „Aufs Gerät“ – kommen die Originale.
Future<Originalladung?> ladeOriginale(
  BuildContext context,
  Sitzung sitzung,
  List<Rasterzeile> zeilen, {
  String? bisherige,
  Future<void> Function(Rasterzeile z, File f)? jeDatei,
  Weitergabe? weitergabe,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final stand = ValueNotifier((versucht: 0, geladen: 0));
  var offen = true;
  _Ende? ende;
  final vorzeitig = Completer<void>();
  void schliesse(_Ende e) {
    ende ??= e;
    if (!vorzeitig.isCompleted) vorzeitig.complete();
    if (offen) {
      offen = false;
      navigator.pop();
    }
  }

  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: _Ladedialog(
        stand: stand,
        gesamt: zeilen.length,
        bisherige: bisherige,
        abbrechen: () => schliesse(_Ende.abgebrochen),
        weiter: () => schliesse(_Ende.bisherige),
      ),
    ),
  );
  final geladen = <(Rasterzeile, File, String)>[];
  var fehlgeschlagen = 0;
  var ausgelassen = 0;
  // Läuft weiter, bis die Datei, die gerade lädt, da ist – gewartet wird
  // darauf nach „Abbrechen“ oder „Bisherige …“ nicht mehr, und was danach
  // ankommt, zählt nicht.
  final lauf = () async {
    for (final z in zeilen) {
      if (ende != null) return;
      try {
        final (:datei, :name, ohneOrt: _) = weitergabe == null
            ? (
                datei: await sitzung.paths.bereit(z.relativePath),
                name: z.originalFileName,
                ohneOrt: false,
              )
            : await weitergabe.fuerZeile(z);
        if (ende != null) return;
        await jeDatei?.call(z, datei);
        geladen.add((z, datei, name));
      } on OrtNichtEntfernbar {
        if (ende != null) return;
        ausgelassen++;
      } on Object catch (f) {
        if (ende != null) return;
        debugPrint('Original ${z.id}: $f');
        fehlgeschlagen++;
      }
      stand.value = (
        versucht: stand.value.versucht + 1,
        geladen: geladen.length,
      );
    }
  }();
  await Future.any([lauf, vorzeitig.future]);
  schliesse(_Ende.fertig);
  // Der Dialog blendet noch aus und hört dabei auf [stand]; der fällt
  // danach mit ihm weg.
  await dialog;
  if (ende == _Ende.abgebrochen) return null;
  return (
    geladen: List.of(geladen),
    fehlgeschlagen: fehlgeschlagen,
    ausgelassen: ausgelassen,
  );
}

enum _Ende { fertig, abgebrochen, bisherige }

class _Ladedialog extends StatelessWidget {
  const _Ladedialog({
    required this.stand,
    required this.gesamt,
    required this.bisherige,
    required this.abbrechen,
    required this.weiter,
  });

  final ValueNotifier<({int versucht, int geladen})> stand;
  final int gesamt;
  final String? bisherige;
  final VoidCallback abbrechen;
  final VoidCallback weiter;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return ValueListenableBuilder(
      valueListenable: stand,
      builder: (context, s, _) => AlertDialog(
        title: Text(t.originaleLaden),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.originaleStand(s.versucht, gesamt)),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: gesamt == 0 ? null : s.versucht / gesamt,
              semanticsLabel: t.originaleLaden,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: abbrechen, child: Text(t.abbrechen)),
          if (bisherige != null)
            FilledButton(
              onPressed: s.geladen == 0 ? null : weiter,
              child: Text(bisherige!),
            ),
        ],
      ),
    );
  }
}
