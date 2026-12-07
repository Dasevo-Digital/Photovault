import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/db/rasterzeile.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';

/// Was [ladeOriginale] geschafft hat.
typedef Originalladung = ({
  List<(Rasterzeile, File)> geladen,
  int fehlgeschlagen,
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
Future<Originalladung?> ladeOriginale(
  BuildContext context,
  Sitzung sitzung,
  List<Rasterzeile> zeilen, {
  String? bisherige,
  Future<void> Function(Rasterzeile z, File f)? jeDatei,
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
  final geladen = <(Rasterzeile, File)>[];
  var fehlgeschlagen = 0;
  // Läuft weiter, bis die Datei, die gerade lädt, da ist – gewartet wird
  // darauf nach „Abbrechen“ oder „Bisherige …“ nicht mehr, und was danach
  // ankommt, zählt nicht.
  final lauf = () async {
    for (final z in zeilen) {
      if (ende != null) return;
      try {
        final f = await sitzung.paths.bereit(z.relativePath);
        if (ende != null) return;
        await jeDatei?.call(z, f);
        geladen.add((z, f));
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
  return (geladen: List.of(geladen), fehlgeschlagen: fehlgeschlagen);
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
