import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/services/kalenderquellen.dart';
import 'package:kern/services/kalendertermine.dart' show ausschlusswoerterAus;
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/meldungsdienst.dart';
import '../../state/library_state.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/einfuegbares_menue.dart';

/// Was eine Kennung aus [Kalenderfehler] dem Nutzer sagt.
String kalenderFehlertext(AppTexte t, Object fehler) {
  final kennung = fehler is Kalenderfehler ? fehler.kennung : '$fehler';
  return switch (kennung) {
    'pv_kalender_kein_kalender' => t.kalenderFehlerKeinKalender,
    'pv_kalender_zu_gross' => t.kalenderFehlerZuGross,
    'pv_kalender_zu_viele' => t.kalenderFehlerZuViele,
    'pv_kalender_nur_https' => t.kalenderFehlerNurHttps,
    'pv_kalender_adresse' => t.kalenderFehlerAdresse,
    'pv_kalender_nicht_erreichbar' ||
    'pv_kalender_antwort' => t.kalenderFehlerAbruf,
    'pv_kalender_verweigert' ||
    'pv_kalender_nicht_gefunden' => t.kalenderFehlerVerweigert,
    _ => t.kalenderFehlerAllgemein(
      fehler is Kalenderfehler ? kennung : '${fehler.runtimeType}',
    ),
  };
}

/// Der Familienkalender (#763): ICS-Dateien und – verbunden – Abo-Adressen,
/// Ausschlusswörter und, verbunden, ob Partner die Termine sehen.
///
/// Die Abo-Adresse geht einmal zum Server und kommt nicht zurück; das Feld
/// leert sich danach. Was die Liste zeigt, kommt immer frisch aus
/// [LibraryState.kalender] – zugeklappt geht nichts verloren als ein halb
/// getipptes Feld.
class KalenderGruppe extends StatefulWidget {
  const KalenderGruppe(this.library, {super.key});

  final LibraryState library;

  @override
  State<KalenderGruppe> createState() => _KalenderGruppeState();
}

class _KalenderGruppeState extends State<KalenderGruppe> {
  final _abo = TextEditingController();
  final _ausschluss = TextEditingController();
  Kalenderstand? _stand;
  Object? _ladefehler;
  var _laeuft = false;

  Kalenderverwaltung get _kalender => widget.library.kalender;

  @override
  void initState() {
    super.initState();
    unawaited(_lade());
  }

  @override
  void dispose() {
    _abo.dispose();
    _ausschluss.dispose();
    super.dispose();
  }

  Future<void> _lade() async {
    try {
      final s = await _kalender.stand();
      if (!mounted) return;
      setState(() {
        _stand = s;
        _ladefehler = null;
        _ausschluss.text = s.ausschluss.join(', ');
      });
    } on Object catch (e) {
      if (mounted) setState(() => _ladefehler = e);
    }
  }

  /// Führt [schritt] aus, meldet einen Fehler, lädt Liste und Termine neu.
  Future<void> _mit(Future<void> Function() schritt) async {
    if (_laeuft) return;
    final t = AppTexte.of(context);
    setState(() => _laeuft = true);
    try {
      await schritt();
    } on Object catch (e) {
      melde.fehler(kalenderFehlertext(t, e));
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
    await _lade();
    await widget.library.ladeTermine();
  }

  Future<void> _datei() async {
    final t = AppTexte.of(context);
    final wahl = await FilePicker.pickFile(
      dialogTitle: t.einstKalenderDatei,
      type: FileType.custom,
      allowedExtensions: const ['ics', 'ical', 'ifb', 'icalendar'],
    );
    final pfad = wahl?.path;
    if (pfad == null || !mounted) return;
    await _mit(() async {
      final datei = File(pfad);
      if (await datei.length() > kalenderHoechstensBytes) {
        throw const Kalenderfehler('pv_kalender_zu_gross');
      }
      final inhalt = utf8.decode(
        await datei.readAsBytes(),
        allowMalformed: true,
      );
      final q = await _kalender.dateiHinzufuegen(
        p.basenameWithoutExtension(pfad),
        inhalt,
      );
      melde.erfolg(t.einstKalenderHinzugefuegt(q.name));
    });
  }

  Future<void> _abonniere() async {
    final t = AppTexte.of(context);
    final adresse = _abo.text.trim();
    if (adresse.isEmpty) return;
    await _mit(() async {
      final q = await _kalender.aboHinzufuegen(adresse);
      _abo.clear();
      melde.erfolg(t.einstKalenderHinzugefuegt(q.name));
    });
  }

  Future<void> _entferne(Kalenderquelle q) async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.einstKalenderEntfernen),
        content: Text(t.einstKalenderEntfernenFrage(q.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.allgEntfernen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    await _mit(() => _kalender.entferne(q.id));
  }

  Future<void> _speichereAusschluss() async {
    final t = AppTexte.of(context);
    await _mit(() async {
      await _kalender.setzeAusschluss(ausschlusswoerterAus(_ausschluss.text));
      melde.erfolg(t.einstKalenderAusschlussGespeichert);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toString();
    final leise = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final stand = _stand;
    final kalender = _kalender;
    final termine = widget.library.termine.where((x) => x.konto == null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text(t.einstKalenderText, style: leise),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stand == null && _ladefehler == null)
                  const LinearProgressIndicator()
                else if (_ladefehler != null)
                  Text(kalenderFehlertext(t, _ladefehler!))
                else if (stand!.quellen.isEmpty)
                  Text(t.einstKalenderKeiner)
                else ...[
                  for (final q in stand.quellen)
                    _Quellenzeile(
                      quelle: q,
                      sprache: sprache,
                      gesperrt: _laeuft,
                      aktiv: (an) =>
                          _mit(() => kalender.schalte(q.id, aktiv: an)),
                      abrufen: q.art == Kalenderart.abo
                          ? () => _mit(() async {
                              final neu = await kalender.rufeAb(q.id);
                              if (neu.fehler != null) {
                                melde.fehler(
                                  kalenderFehlertext(
                                    t,
                                    Kalenderfehler(neu.fehler!),
                                  ),
                                );
                              }
                            })
                          : null,
                      entfernen: () => _entferne(q),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(t.einstKalenderTermineMitFotos(termine), style: leise),
                ],
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: _laeuft ? null : _datei,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(t.einstKalenderDatei),
                ),
                const SizedBox(height: AppSpacing.md),
                if (kalender.mitAbo) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          contextMenuBuilder: einfuegbaresMenue,
                          controller: _abo,
                          autocorrect: false,
                          enableSuggestions: false,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: t.einstKalenderAboFeld,
                            hintText: t.einstKalenderAboFeldHinweis,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _abonniere(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton(
                        onPressed: _laeuft ? null : _abonniere,
                        child: Text(t.einstKalenderAbonnieren),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(t.einstKalenderAboText, style: leise),
                ] else
                  Text(t.einstKalenderNurDatei, style: leise),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        contextMenuBuilder: einfuegbaresMenue,
                        controller: _ausschluss,
                        decoration: InputDecoration(
                          labelText: t.einstKalenderAusschlussFeld,
                          helperText: t.einstKalenderAusschlussHinweis,
                          helperMaxLines: 3,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _speichereAusschluss(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton(
                      onPressed: _laeuft || stand == null
                          ? null
                          : _speichereAusschluss,
                      child: Text(t.allgSpeichern),
                    ),
                  ],
                ),
                if (kalender.mitPartnern && stand != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: stand.anPartner,
                    onChanged: _laeuft
                        ? null
                        : (an) => _mit(() => kalender.setzeAnPartner(an)),
                    title: Text(t.einstKalenderAnPartner),
                    subtitle: Text(t.einstKalenderAnPartnerText),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Quellenzeile extends StatelessWidget {
  const _Quellenzeile({
    required this.quelle,
    required this.sprache,
    required this.gesperrt,
    required this.aktiv,
    required this.entfernen,
    this.abrufen,
  });

  final Kalenderquelle quelle;
  final String sprache;
  final bool gesperrt;
  final ValueChanged<bool> aktiv;
  final VoidCallback entfernen;
  final VoidCallback? abrufen;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final q = quelle;
    final abgerufen = q.abgerufen;
    final teile = [
      t.einstKalenderEintraege(q.anzahl),
      if (q.art == Kalenderart.abo && abgerufen != null)
        t.einstKalenderAbgerufen(
          DateFormat.yMd(sprache).add_Hm().format(abgerufen),
        ),
      if (q.fehler case final f?) kalenderFehlertext(t, Kalenderfehler(f)),
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        q.art == Kalenderart.abo
            ? Icons.cloud_sync_outlined
            : Icons.event_note_outlined,
      ),
      title: Text(q.name),
      subtitle: Text(teile.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (abrufen != null)
            IconButton(
              tooltip: t.einstKalenderAbrufen,
              onPressed: gesperrt ? null : abrufen,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: t.einstKalenderEntfernen,
            onPressed: gesperrt ? null : entfernen,
            icon: const Icon(Icons.delete_outline),
          ),
          Switch(value: q.aktiv, onChanged: gesperrt ? null : aktiv),
        ],
      ),
    );
  }
}
