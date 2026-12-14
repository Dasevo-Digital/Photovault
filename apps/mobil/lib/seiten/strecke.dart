import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../formate.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import '../strecke/geraetestandort.dart';
import '../strecke/streckenaufzeichnung.dart';

/// Die eine Aufzeichnung der App. Sie gehört nicht der Seite: Wer die
/// Seite verlässt, um nebenher Fotos anzusehen, soll die Strecke nicht
/// beenden. Wohl aber dem Konto – siehe [verwirfStrecke].
Streckenaufzeichnung? _laufende;

/// Für Tests: die eine Aufzeichnung der App setzen.
@visibleForTesting
set laufendeStrecke(Streckenaufzeichnung? a) => _laufende = a;

/// Für Tests: die eine Aufzeichnung der App, sofern es sie gibt.
@visibleForTesting
Streckenaufzeichnung? get laufendeStrecke => _laufende;

Streckenaufzeichnung _aufzeichnung(AppTexte t) =>
    _laufende ??= Streckenaufzeichnung(
      datei: () => _datei ??= _streckendatei(),
      quelle: Geraetestandort(
        mitteilungTitel: t.streckeMitteilungTitel,
        mitteilungText: t.streckeMitteilungText,
      ),
    );

Future<File>? _datei;

/// Die Strecke liegt in der Kopie der Bibliothek (#619): Ein Ortsverlauf
/// gehört nicht ins Backup des Geräts, und den Ordner nimmt die App
/// schon heraus (#595, `Gemeinsam.ohneBackup`, unter Android die
/// Backup-Regeln). Beim Abmelden geht sie mit ihm.
///
/// Bis zur Handy-App 1.3.0 lag sie daneben; eine liegende von dort zieht
/// beim ersten Mal um.
Future<File> _streckendatei() async {
  final datei = File(
    p.join((await Sitzung.vorgabeOrdner()).path, 'strecke.jsonl'),
  );
  try {
    final alt = await _fruehereDatei();
    if (await alt.exists()) {
      if (await datei.exists()) {
        await alt.delete();
      } else {
        await datei.parent.create(recursive: true);
        await alt.rename(datei.path);
      }
    }
  } on Object catch (f) {
    debugPrint('Strecke nicht umgezogen: $f');
  }
  return datei;
}

Future<File> _fruehereDatei() async => File(
  p.join((await getApplicationSupportDirectory()).path, 'strecke.jsonl'),
);

/// Beim Abmelden (#619), bevor die Kopie gelöscht wird: Eine laufende
/// Aufzeichnung hält an – sonst ortete das Handy weiter, unter Android
/// samt Mitteilung –, und eine liegende ist weg. Das nächste Konto sähe
/// sie sonst und könnte sie als seine speichern.
Future<void> verwirfStrecke() async {
  final a = _laufende;
  _laufende = null;
  await a?.verwirf();
  // Auch eine, die noch am alten Ort liegt (siehe [_streckendatei]).
  try {
    final alt = await _fruehereDatei();
    if (await alt.exists()) await alt.delete();
  } on Object {
    // Ohne Telefon (Tests): nichts zu räumen.
  }
}

/// Strecke für die Kamera aufzeichnen (#611).
class StreckeSeite extends StatefulWidget {
  const StreckeSeite({super.key, required this.sitzung, this.aufzeichnung});

  final Sitzung sitzung;

  /// Für Tests; sonst die eine der App.
  final Streckenaufzeichnung? aufzeichnung;

  @override
  State<StreckeSeite> createState() => _StreckeSeiteState();
}

class _StreckeSeiteState extends State<StreckeSeite> {
  late final Streckenaufzeichnung _a;
  Timer? _uhr;
  bool _arbeitet = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_uhr != null) return;
    _a = widget.aufzeichnung ?? _aufzeichnung(AppTexte.of(context));
    unawaited(_a.laden());
    // Die Dauer läuft sichtbar mit, auch wenn gerade kein Punkt kommt.
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _a.laeuft) setState(() {});
    });
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  void _melde(String text, {SnackBarAction? aktion}) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(text), action: aktion));

  Future<void> _starten() async {
    final t = AppTexte.of(context);
    setState(() => _arbeitet = true);
    final e = await _a.starte();
    if (!mounted) return;
    setState(() => _arbeitet = false);
    switch (e) {
      case Standorterlaubnis.ja:
        break;
      case Standorterlaubnis.nein:
        _melde(t.streckeKeineErlaubnis);
      case Standorterlaubnis.nieMehr:
        _melde(
          t.streckeErlaubnisAbgelehnt,
          aktion: SnackBarAction(
            label: t.streckeEinstellungen,
            onPressed: () => unawaited(Geolocator.openAppSettings()),
          ),
        );
      case Standorterlaubnis.dienstAus:
        _melde(
          t.streckeOrtungAus,
          aktion: SnackBarAction(
            label: t.streckeEinstellungen,
            onPressed: () => unawaited(Geolocator.openLocationSettings()),
          ),
        );
    }
  }

  Future<void> _speichern() async {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    final km = _kmText(sprache, _a.laengeKm);
    final beginn = _a.punkte.firstOrNull?.zeit.toLocal() ?? DateTime.now();
    final db = widget.sitzung.db;
    setState(() => _arbeitet = true);
    try {
      final spur = await _a.beende(
        id: const Uuid().v4(),
        name: t.streckeName(datumZeitMittel(sprache).format(beginn)),
        jetzt: DateTime.now(),
        // Als Befehl: Er geht mit dem nächsten Abgleich an den Server,
        // auch wenn gerade kein Netz ist. Erst danach ist die Datei weg.
        speichere: db.fuehreAus,
      );
      if (!mounted) return;
      _melde(spur == null ? t.streckeZuKurz : t.streckeGespeichert(km));
    } on Object catch (f) {
      debugPrint('Strecke nicht gespeichert: $f');
      if (!mounted) return;
      _melde(t.streckeNichtGespeichert);
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  Future<void> _verwerfen() async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.streckeVerwerfenFrage),
        content: Text(t.streckeVerwerfenText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.streckeVerwerfen),
          ),
        ],
      ),
    );
    if (ja == true) await _a.verwirf();
  }

  static String _kmText(String sprache, double km) =>
      NumberFormat.decimalPatternDigits(
        locale: sprache,
        decimalDigits: 1,
      ).format(km);

  static String _dauerText(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    final farben = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.streckeTitel)),
      body: ListenableBuilder(
        listenable: _a,
        builder: (context, _) {
          final punkte = _a.punkte;
          final dauer = punkte.isEmpty
              ? Duration.zero
              : (_a.laeuft ? DateTime.now().toUtc() : punkte.last.zeit)
                    .difference(punkte.first.zeit);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(t.streckeErklaerung),
              const SizedBox(height: 24),
              if (_a.laeuft || _a.liegtVor) ...[
                Row(
                  children: [
                    Icon(
                      _a.laeuft
                          ? Icons.fiber_manual_record
                          : Icons.pause_circle_outline,
                      color: _a.laeuft ? farben.error : farben.outline,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _a.laeuft ? t.streckeLaeuft : t.streckeAngehalten,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t.streckeStand(
                    _kmText(sprache, _a.laengeKm),
                    punkte.length,
                    _dauerText(dauer),
                  ),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (_a.fehler != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.streckeFehler('${_a.fehler}'),
                    style: TextStyle(color: farben.error),
                  ),
                ],
                if (_a.dateiUnvollstaendig) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.streckeDateiUnvollstaendig,
                    style: TextStyle(color: farben.error),
                  ),
                ],
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    if (_a.laeuft)
                      OutlinedButton.icon(
                        onPressed: _arbeitet ? null : _a.pausiere,
                        icon: const Icon(Icons.pause),
                        label: Text(t.streckeAnhalten),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: _arbeitet ? null : _starten,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(t.streckeFortsetzen),
                      ),
                    FilledButton.icon(
                      onPressed: _arbeitet ? null : _speichern,
                      icon: const Icon(Icons.check),
                      label: Text(t.streckeSpeichern),
                    ),
                    TextButton(
                      onPressed: _arbeitet ? null : _verwerfen,
                      child: Text(t.streckeVerwerfen),
                    ),
                  ],
                ),
              ] else
                FilledButton.icon(
                  onPressed: _arbeitet ? null : _starten,
                  icon: const Icon(Icons.route_outlined),
                  label: Text(t.streckeStarten),
                ),
              const SizedBox(height: 24),
              Text(
                t.streckeAkku,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: farben.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }
}
