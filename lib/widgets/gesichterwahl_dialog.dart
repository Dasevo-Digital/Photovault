import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/gesichterwahl.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';

/// Fragt vor dem Datenschutzexport, welche Gesichter verdeckt werden
/// (#604). [personen] sind die benannten auf den gewählten Fotos.
/// `null` heisst abgebrochen.
Future<Gesichterwahl?> frageGesichterwahl(
  BuildContext context,
  List<PersonData> personen,
) => showDialog<Gesichterwahl>(
  context: context,
  builder: (_) => _GesichterwahlDialog(personen: personen),
);

class _GesichterwahlDialog extends StatefulWidget {
  const _GesichterwahlDialog({required this.personen});

  final List<PersonData> personen;

  @override
  State<_GesichterwahlDialog> createState() => _GesichterwahlDialogState();
}

class _GesichterwahlDialogState extends State<_GesichterwahlDialog> {
  var _alle = true;
  var _unbenannte = true;
  var _kinder = false;
  var _kinderUnter = 14;
  final _personen = <String>{};

  Gesichterwahl get _wahl => _alle
      ? const Gesichterwahl.alle()
      : Gesichterwahl(
          unbenannte: _unbenannte,
          kinderUnter: _kinder ? _kinderUnter : null,
          personen: {..._personen},
        );

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final gezielt = !_alle;
    return AlertDialog(
      title: Text(t.gesichterwahlTitel),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: RadioGroup<bool>(
            groupValue: _alle,
            onChanged: (w) => setState(() => _alle = w ?? true),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioListTile<bool>(
                  value: true,
                  title: Text(t.gesichterwahlAlle),
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<bool>(
                  value: false,
                  title: Text(t.gesichterwahlGezielt),
                  subtitle: Text(t.gesichterwahlKennzeichen),
                  contentPadding: EdgeInsets.zero,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CheckboxListTile(
                        value: _unbenannte,
                        enabled: gezielt,
                        onChanged: (v) =>
                            setState(() => _unbenannte = v ?? false),
                        title: Text(t.gesichterwahlUnbenannte),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      CheckboxListTile(
                        value: _kinder,
                        enabled: gezielt,
                        onChanged: (v) => setState(() => _kinder = v ?? false),
                        title: Row(
                          children: [
                            Flexible(child: Text(t.gesichterwahlKinderUnter)),
                            const SizedBox(width: AppSpacing.sm),
                            DropdownButton<int>(
                              value: _kinderUnter,
                              onChanged: gezielt
                                  ? (v) => setState(
                                      () => _kinderUnter = v ?? _kinderUnter,
                                    )
                                  : null,
                              items: [
                                for (final j in const [6, 12, 14, 16, 18])
                                  DropdownMenuItem(
                                    value: j,
                                    child: Text(t.gesichterwahlJahre(j)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        subtitle: Text(t.gesichterwahlKinderHinweis),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      if (widget.personen.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(t.gesichterwahlPersonen),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final p in widget.personen)
                              FilterChip(
                                label: Text(p.name),
                                selected: _personen.contains(p.id),
                                onSelected: gezielt
                                    ? (an) => setState(
                                        () => an
                                            ? _personen.add(p.id)
                                            : _personen.remove(p.id),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _wahl),
          child: Text(t.gesichterwahlWeiter),
        ),
      ],
    );
  }
}
