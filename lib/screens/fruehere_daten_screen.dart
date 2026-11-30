import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/library_location.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';

/// Steht anstelle der Bibliothek, wenn die Daten einer früheren Kennung im
/// Container der alten App liegen und das System sie dieser Fassung nicht
/// freigibt (#510, siehe [FruehereDatenGesperrt]).
///
/// Bis dahin arbeitete die App in diesem Fall am alten Ort weiter, konnte
/// dort aber nichts öffnen und blieb auf der Ladeanzeige stehen. Mit
/// Probe-Apps gemessen: Eine Fassung vom selben Team darf den alten
/// Container ohnehin öffnen, dorthin kommt also nur, wer anders signiert
/// ist (etwa die Testfassung). Wählt man den alten Ordner einmal im
/// Ordnerdialog aus, ist die Sperre aufgehoben, und die App benennt ihn um.
///
/// Wie [BibliothekUnerreichbarScreen] ein Bildschirm und kein Dialog:
/// Dahinter ist nichts geöffnet.
class FruehereDatenScreen extends StatefulWidget {
  final LibraryState library;
  const FruehereDatenScreen({super.key, required this.library});

  @override
  State<FruehereDatenScreen> createState() => _FruehereDatenScreenState();
}

class _FruehereDatenScreenState extends State<FruehereDatenScreen> {
  bool _laeuft = false;
  Freigabeergebnis? _ergebnis;

  Future<void> _freigeben(FruehereDatenGesperrt sperre) async {
    final texte = AppTexte.of(context);
    setState(() {
      _laeuft = true;
      _ergebnis = null;
    });
    final ergebnis = await LibraryLocation.gibFruehereDatenFrei(
      sperre,
      dialogMessage: texte.fruehereDialog,
    );
    if (ergebnis == Freigabeergebnis.uebernommen) {
      await widget.library.fruehereDatenGeklaert();
    }
    if (!mounted) return;
    setState(() {
      _laeuft = false;
      _ergebnis = ergebnis;
    });
  }

  Future<void> _neuBeginnen(FruehereDatenGesperrt sperre) async {
    final texte = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (kontext) => AlertDialog(
        title: Text(texte.fruehereNeuFrage),
        content: Text(texte.fruehereNeuText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(kontext, false),
            child: Text(texte.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(kontext, true),
            child: Text(texte.fruehereNeuBestaetigen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    setState(() {
      _laeuft = true;
      _ergebnis = null;
    });
    await LibraryLocation.verzichteAufFruehereDaten(sperre);
    await widget.library.fruehereDatenGeklaert();
    if (mounted) setState(() => _laeuft = false);
  }

  @override
  Widget build(BuildContext context) {
    final texte = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final sperre = widget.library.fruehereGesperrt;
    if (sperre == null) return const SizedBox.shrink();
    final hinweis = switch (_ergebnis) {
      Freigabeergebnis.andererOrdner => texte.fruehereAndererOrdner,
      Freigabeergebnis.gescheitert => texte.fruehereGescheitert,
      _ => null,
    };

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xxxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.drive_file_move_outline,
                  size: 48,
                  color: farben.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  texte.fruehereTitel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  texte.fruehereText,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: farben.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texte.sperreOrt,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SelectableText(
                        sperre.alt.path,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (hinweis != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    hinweis,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: farben.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.xxl),
                FilledButton.icon(
                  onPressed: _laeuft ? null : () => _freigeben(sperre),
                  icon: _laeuft
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open_outlined),
                  label: Text(texte.fruehereFreigeben),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: _laeuft ? null : () => _neuBeginnen(sperre),
                  child: Text(texte.fruehereNeuBeginnen),
                ),
                TextButton(
                  // Nichts ist geöffnet – kein Grund für eine Rückfrage.
                  onPressed: _laeuft ? null : () => exit(0),
                  child: Text(texte.sperreBeenden),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
