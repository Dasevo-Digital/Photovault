import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart'
    show NeuereBibliothek, UmstufungOhneKopie;

import '../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';

/// Zeigt einen fehlgeschlagenen Programmstart als bedienbaren Zustand.
/// Ohne diese Ansicht blieb `isReady` falsch und der Ladekreis stand für
/// immer, obwohl der eigentliche Fehler längst feststand.
class InitialisierungsfehlerScreen extends StatefulWidget {
  const InitialisierungsfehlerScreen({
    super.key,
    required this.fehler,
    required this.erneutVersuchen,
    this.ohneKopieUmstufen,
    this.abgebrocheneUmstufung,
    this.umstufungNeuBeginnen,
  });

  final String fehler;
  final Future<void> Function() erneutVersuchen;

  /// Nach [UmstufungOhneKopie] auf Wunsch ohne Kopie weiter (#789).
  final Future<void> Function()? ohneKopieUmstufen;

  /// Wann die Kopie vor einer Umstufung entstand, die nicht zu Ende kam
  /// (#789); dann lässt sie sich mit [umstufungNeuBeginnen] zurückholen.
  final DateTime? abgebrocheneUmstufung;
  final Future<void> Function()? umstufungNeuBeginnen;

  @override
  State<InitialisierungsfehlerScreen> createState() =>
      _InitialisierungsfehlerScreenState();
}

class _InitialisierungsfehlerScreenState
    extends State<InitialisierungsfehlerScreen> {
  bool _laeuft = false;

  Future<void> _erneut([Future<void> Function()? wie]) async {
    if (_laeuft) return;
    setState(() => _laeuft = true);
    await (wie ?? widget.erneutVersuchen)();
    if (mounted) setState(() => _laeuft = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    // Aus dem Hintergrund-Isolat kommt die Ausnahme nur als Text an.
    final neuer = widget.fehler.contains(NeuereBibliothek.kennung);
    final ohneKopie = widget.fehler.contains(UmstufungOhneKopie.kennung);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          // Rollbar: Die längeren Erklärungen passen in ein kleines
          // Fenster sonst nicht.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 56,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  neuer
                      ? t.startFehlerNeuerTitel
                      : ohneKopie
                      ? t.startFehlerOhneKopieTitel
                      : t.startFehlerTitel,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  neuer
                      ? t.startFehlerNeuerText
                      : ohneKopie
                      ? t.startFehlerOhneKopieText
                      : t.startFehlerText,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                SelectableText(
                  widget.fehler,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton.icon(
                  onPressed: _laeuft ? null : _erneut,
                  icon: _laeuft
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(t.startFehlerErneut),
                ),
                if (widget.abgebrocheneUmstufung case final am?
                    when widget.umstufungNeuBeginnen != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    t.startFehlerAbgebrochenText(
                      DateFormat.yMd(
                        Localizations.localeOf(context).toString(),
                      ).add_Hm().format(am),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _laeuft
                        ? null
                        : () => _erneut(widget.umstufungNeuBeginnen),
                    icon: const Icon(Icons.history),
                    label: Text(t.startFehlerAbgebrochenAktion),
                  ),
                ],
                if (ohneKopie && widget.ohneKopieUmstufen != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _laeuft
                        ? null
                        : () => _erneut(widget.ohneKopieUmstufen),
                    child: Text(t.startFehlerOhneKopieFortfahren),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
