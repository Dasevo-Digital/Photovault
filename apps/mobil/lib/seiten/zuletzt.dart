import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/zuletzt.dart';

import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'raster.dart';

/// „Zuletzt angesehen“, „Zuletzt bearbeitet“ und „Zuletzt geteilt“ (#764)
/// – je bis zu [zuletztGrenze] Fotos, oben die Wahl der Liste und der
/// Verlauf.
///
/// Angesehenes und Geteiltes merkt sich das Telefon selbst
/// ([Sitzung.zuletzt]), Bearbeitetes steht in der Bibliothek, Links und
/// Albumteilungen meldet der Server. Gesperrte Fotos stehen nie darin.
class ZuletztSeite extends StatefulWidget {
  const ZuletztSeite({
    super.key,
    required this.sitzung,
    this.art = Zuletztart.angesehen,
  });

  final Sitzung sitzung;
  final Zuletztart art;

  @override
  State<ZuletztSeite> createState() => _ZuletztSeiteState();
}

class _ZuletztSeiteState extends State<ZuletztSeite> {
  late var _art = widget.art;
  late var _strom = widget.sitzung.zuletztStrom(_art);
  Zuletztablage? _ablage;
  StreamSubscription<void>? _abo;

  @override
  void initState() {
    super.initState();
    unawaited(_ladeAblage());
  }

  Future<void> _ladeAblage() async {
    try {
      final a = await widget.sitzung.zuletzt();
      if (!mounted) return;
      _abo = a.aenderungen.listen((_) {
        if (mounted) setState(() {});
      });
      setState(() => _ablage = a);
    } on Object {
      // Ohne Ordner kein Verlauf – und kein Schalter dafür.
    }
  }

  @override
  void dispose() {
    unawaited(_abo?.cancel());
    super.dispose();
  }

  void _waehle(Zuletztart art) => setState(() {
    _art = art;
    _strom = widget.sitzung.zuletztStrom(art);
  });

  Future<void> _leeren() async {
    final a = _ablage;
    if (a == null) return;
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.zuletztVerlaufLeerenFrage),
        content: Text(t.zuletztVerlaufLeerenText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.zuletztVerlaufLeeren),
          ),
        ],
      ),
    );
    if (ja == true) await a.leere();
  }

  String _leer(AppTexte t) {
    if (_art != Zuletztart.bearbeitet && _ablage?.an == false) {
      return t.zuletztAus;
    }
    return switch (_art) {
      Zuletztart.angesehen => t.zuletztLeerAngesehen,
      Zuletztart.bearbeitet => t.zuletztLeerBearbeitet,
      Zuletztart.geteilt => t.zuletztLeerGeteilt,
    };
  }

  Widget _kopf(AppTexte t) {
    final a = _ablage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<Zuletztart>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: Zuletztart.angesehen,
                label: Text(t.zuletztAngesehen),
              ),
              ButtonSegment(
                value: Zuletztart.bearbeitet,
                label: Text(t.zuletztBearbeitet),
              ),
              ButtonSegment(
                value: Zuletztart.geteilt,
                label: Text(t.zuletztGeteilt),
              ),
            ],
            selected: {_art},
            onSelectionChanged: (s) => _waehle(s.first),
          ),
        ),
        if (_art != Zuletztart.bearbeitet && a != null) ...[
          SwitchListTile(
            dense: true,
            title: Text(t.zuletztVerlaufFuehren),
            subtitle: Text(t.zuletztVerlaufHinweis),
            value: a.an,
            onChanged: (an) => unawaited(a.setzeAn(an)),
          ),
          if (a.an)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton.icon(
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(t.zuletztVerlaufLeeren),
                  onPressed: _leeren,
                ),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return StreamBuilder<List<AssetData>>(
      key: ValueKey(_art),
      stream: _strom,
      builder: (context, snap) {
        final daten = snap.data;
        if (daten == null && !snap.hasError) {
          return Column(
            children: [
              _kopf(t),
              const Expanded(child: Center(child: CircularProgressIndicator())),
            ],
          );
        }
        if (daten == null || daten.isEmpty) {
          return Column(
            children: [
              _kopf(t),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_leer(t), textAlign: TextAlign.center),
                  ),
                ),
              ),
            ],
          );
        }
        return AufnahmenRaster(
          sitzung: widget.sitzung,
          zeilen: [for (final a in daten) Rasterzeile.aus(a)],
          kopf: _kopf(t),
        );
      },
    );
  }
}
