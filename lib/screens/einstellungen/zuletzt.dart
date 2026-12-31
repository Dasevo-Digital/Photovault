import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/services/zuletzt.dart';

import '../../l10n/app_localizations.dart';
import '../../services/zuletzt_verlauf.dart';

/// Fragt, ob der Verlauf geleert werden soll, und leert ihn – [ablage],
/// ohne Angabe die des Rechners.
Future<void> zuletztLeerenFragen(
  BuildContext context, [
  Zuletztablage? ablage,
]) async {
  final t = AppTexte.of(context);
  final ja = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.zuletztVerlaufLeerenFrage),
      content: Text(t.zuletztVerlaufLeerenText),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.zuletztVerlaufLeeren),
        ),
      ],
    ),
  );
  if (ja == true) await (ablage ?? await Zuletztverlauf.ablage()).leere();
}

/// Der Schalter „Verlauf führen“ und „Verlauf leeren“ – auf der Seite
/// „Zuletzt“ und in den Einstellungen derselbe.
///
/// Aus heisst: nichts mehr merken und das Bisherige vergessen (siehe
/// [Zuletztablage.setzeAn]). Er steht auch in den Einstellungen, weil die
/// Streifen in Entdecken mit dem Verlauf verschwinden – und mit ihnen der
/// Weg zur Seite.
class ZuletztVerlaufSchalter extends StatefulWidget {
  const ZuletztVerlaufSchalter({super.key, this.ablage});

  /// Ohne Angabe die des Rechners ([Zuletztverlauf.ablage]).
  final Zuletztablage? ablage;

  @override
  State<ZuletztVerlaufSchalter> createState() => _ZuletztVerlaufSchalterState();
}

class _ZuletztVerlaufSchalterState extends State<ZuletztVerlaufSchalter> {
  Zuletztablage? _ablage;
  StreamSubscription<void>? _abo;

  @override
  void initState() {
    super.initState();
    unawaited(_lade());
  }

  Future<void> _lade() async {
    try {
      final a = widget.ablage ?? await Zuletztverlauf.ablage();
      await a.lade();
      if (!mounted) return;
      _abo = a.aenderungen.listen((_) {
        if (mounted) setState(() {});
      });
      setState(() => _ablage = a);
    } catch (_) {
      // Ohne Datenordner kein Verlauf – und kein Schalter dafür.
    }
  }

  @override
  void dispose() {
    unawaited(_abo?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final a = _ablage;
    return Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            title: Text(t.zuletztVerlaufFuehren),
            subtitle: Text(t.zuletztVerlaufHinweis),
            value: a?.an ?? true,
            onChanged: a == null ? null : (an) => unawaited(a.setzeAn(an)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(t.zuletztVerlaufLeeren),
            enabled: a != null && a.an,
            onTap: () => unawaited(zuletztLeerenFragen(context, a)),
          ),
        ],
      ),
    );
  }
}
