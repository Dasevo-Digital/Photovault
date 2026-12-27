import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kern/db/rasterzeile.dart';

import '../app_sperre.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'betrachter.dart';

/// Die Gastansicht (#696): Das Telefon zum Zeigen weiterreichen, ohne den
/// Rest der Bibliothek freizugeben.
///
/// **Warum.** Im Betrachter kam man per Wischen zu den Nachbarfotos, per
/// Zurück in die Zeitleiste, und Teilen, Löschen und das Infoblatt (Ort,
/// Personen) waren erreichbar. Die App-Sperre schützt nur den Start.
///
/// **Was sie ist.** Der Betrachter mit genau den gewählten Aufnahmen:
/// wischen, zoomen, Videos und Live Photos abspielen – keine Leiste, kein
/// Infoblatt, kein Teilen, Löschen oder Bearbeiten. Verlassen (Zurück,
/// der Knopf zum Beenden, die Rückkehr nach einem App-Wechsel) verlangt
/// die Gerätesperre; wer abbricht, bleibt in der Gastansicht.
///
/// Ohne Gerätesperre geht sie nicht: Dann könnte jeder sie beenden.
/// [beimStart] läuft, sobald sie bestätigt ist (etwa: die Auswahl
/// aufheben).
Future<void> starteGastansicht(
  BuildContext context,
  Sitzung sitzung,
  List<Rasterzeile> zeilen, {
  int start = 0,
  VoidCallback? beimStart,
}) async {
  if (zeilen.isEmpty) return;
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final schloss = gastschloss(sitzung);
  if (!await schloss.verfuegbar()) {
    bote.showSnackBar(SnackBar(content: Text(t.gastOhneSperre)));
    return;
  }
  if (!context.mounted) return;
  final ja = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.gastTitel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.gastText(zeilen.length)),
          const SizedBox(height: 12),
          Text(
            Platform.isAndroid ? t.gastTippAndroid : t.gastTippIos,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.abbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.gastStarten),
        ),
      ],
    ),
  );
  if (ja != true) return;
  beimStart?.call();
  // Ein Hinweis mit Knopf bleibt stehen, bis man ihn wegtippt, und wanderte
  // mit in die Gastansicht – samt dem Weg zur Fotokammer.
  bote.clearSnackBars();
  await navigator.push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => Gastrahmen(
        sitzung: sitzung,
        child: Betrachter(
          sitzung: sitzung,
          zeilen: List.unmodifiable(zeilen),
          start: start.clamp(0, zeilen.length - 1),
          gast: true,
        ),
      ),
      transitionsBuilder: (_, animation, _, kind) =>
          FadeTransition(opacity: animation, child: kind),
    ),
  );
}

/// Was die Gerätesperre prüft: die App-Sperre der Sitzung – sie weiss,
/// wann sie selbst fragt (#382) –, sonst eine eigene.
AppSperre gastschloss(Sitzung sitzung) => sitzung.appSperre ?? AppSperre();

/// Hält die Gastansicht fest: Zurück und die Rückkehr nach einem
/// App-Wechsel fragen nach der Gerätesperre; erst danach geht die Seite.
class Gastrahmen extends StatefulWidget {
  const Gastrahmen({super.key, required this.sitzung, required this.child});

  final Sitzung sitzung;
  final Widget child;

  @override
  State<Gastrahmen> createState() => _GastrahmenState();
}

class _GastrahmenState extends State<Gastrahmen> with WidgetsBindingObserver {
  late final _schloss = gastschloss(widget.sitzung);
  var _frei = false;
  var _fragt = false;

  /// Ob die App seit der letzten Abfrage wirklich weg war (hidden/paused) –
  /// nicht nur inaktiv unter dem Dialog von Face ID.
  var _warWeg = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sitzung.gastansichten.value++;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.sitzung.gastansichten.value--;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        // Nicht während der eigenen Abfrage: Unter Android ist die Eingabe
        // des Codes teils eine eigene Activity (wie bei der App-Sperre).
        if (!_fragt && !_schloss.fragtGerade) _warWeg = true;
      case AppLifecycleState.resumed:
        if (_warWeg) {
          _warWeg = false;
          unawaited(_verlassen());
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  /// Fragt nach der Gerätesperre; mit Erfolg endet die Gastansicht.
  ///
  /// Hat die App-Sperre beim Zurückkommen schon zugeschlagen, fragt sie
  /// selbst: Wer sie öffnet, hat das Gerät entsperrt, und die Gastansicht
  /// endet mit ihr – sonst fragte das Gerät zweimal hintereinander.
  Future<void> _verlassen() async {
    if (_fragt || _frei) return;
    _fragt = true;
    try {
      final sperre = widget.sitzung.appSperre;
      if (sperre != null && sperre.an && sperre.gesperrt) {
        await _bisEntsperrt(sperre);
      } else {
        final grund = AppTexte.of(context).gastBeendenGrund;
        if (!await _schloss.pruefe(grund)) return;
      }
      if (!mounted) return;
      setState(() => _frei = true);
      Navigator.of(context).pop();
    } finally {
      _fragt = false;
    }
  }

  Future<void> _bisEntsperrt(AppSperre sperre) {
    final fertig = Completer<void>();
    void hoere() {
      if (!sperre.gesperrt && !fertig.isCompleted) fertig.complete();
    }

    sperre.addListener(hoere);
    hoere();
    return fertig.future.whenComplete(() => sperre.removeListener(hoere));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _frei,
    onPopInvokedWithResult: (weg, _) {
      if (!weg) unawaited(_verlassen());
    },
    child: widget.child,
  );
}
