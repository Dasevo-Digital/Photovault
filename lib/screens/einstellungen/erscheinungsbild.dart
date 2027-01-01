import 'dart:async';

import 'package:flutter/material.dart';

import 'package:kern/db/database.dart';
import '../../l10n/app_localizations.dart';
import '../../services/hdr_anzeige.dart';
import '../../theme/app_theme.dart';
import 'einstellungsstand.dart';

/// Erscheinungsbild: helles oder dunkles Design, Schwebe-Vorschau.
class ErscheinungsbildGruppe extends StatelessWidget {
  const ErscheinungsbildGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Card(
        child: StreamBuilder<AppSettingsData?>(
          stream: stand.library.db.watchAppSettings(),
          builder: (context, snapshot) {
            final mode = themeModeFromString(snapshot.data?.themeMode);
            return ListTile(
              leading: const Icon(Icons.contrast_outlined),
              title: Text(AppTexte.of(context).einstDesign),
              subtitle: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text(AppTexte.of(context).einstDesignHell),
                    icon: const Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text(AppTexte.of(context).einstDesignDunkel),
                    icon: const Icon(Icons.dark_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text(AppTexte.of(context).einstDesignSystem),
                    icon: const Icon(Icons.brightness_auto_outlined),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (selection) => stand.library.db
                    .setThemeMode(themeModeToString(selection.first)),
              ),
            );
          },
        ),
      ),
      // Die Schwebe-Vorschau steht beim Erscheinungsbild und nicht bei
      // den Videos: Sie aendert nicht, wie ein Video abgespielt wird,
      // sondern wie sich die Kachelwand anfuehlt.
      Card(
        child: StreamBuilder<AppSettingsData?>(
          stream: stand.library.db.watchAppSettings(),
          builder: (context, snapshot) {
            final t = AppTexte.of(context);
            return SwitchListTile(
              secondary: const Icon(Icons.slow_motion_video_outlined),
              title: Text(t.einstSchwebeVorschauTitel),
              subtitle: Text(t.einstSchwebeVorschauText),
              value: snapshot.data?.schwebeVorschau ?? true,
              onChanged: (an) => stand.library.db.setzeSchwebeVorschau(an),
            );
          },
        ),
      ),
      // HDR-Fotos im Vollbild (#669) – nur am Mac, und nur für ihn.
      if (HdrAnzeige.moeglich)
        Card(
          child: FutureBuilder<void>(
            future: HdrAnzeige.lies(),
            builder: (context, _) => ValueListenableBuilder<bool>(
              valueListenable: HdrAnzeige.an,
              builder: (context, an, _) {
                final t = AppTexte.of(context);
                return SwitchListTile(
                  secondary: const Icon(Icons.hdr_on_outlined),
                  title: Text(t.einstHdrAnzeigenTitel),
                  subtitle: Text(t.einstHdrAnzeigenText),
                  isThreeLine: true,
                  value: an,
                  onChanged: HdrAnzeige.setze,
                );
              },
            ),
          ),
        ),
      // Gilt für die ganze Bibliothek und damit für alle ihre Geräte.
      Card(
        child: StreamBuilder<AppSettingsData?>(
          stream: stand.library.db.watchAppSettings(),
          builder: (context, snapshot) {
            final t = AppTexte.of(context);
            return SwitchListTile(
              secondary: const Icon(Icons.layers_outlined),
              title: Text(t.einstFormateStapelnTitel),
              subtitle: Text(t.einstFormateStapelnText),
              isThreeLine: true,
              value: snapshot.data?.formateStapeln ?? false,
              onChanged: (an) async {
                final bote = ScaffoldMessenger.of(context);
                try {
                  await stand.library.db.fuehreAus(FormateStapelnSetzen(an));
                  // Die Messenger-Kopien (#513) brauchen die Bilddateien;
                  // das kann der Befehl nicht, und es darf dauern.
                  if (an) unawaited(stand.library.stapleMessengerKopien());
                } on Object catch (e) {
                  bote.showSnackBar(
                    SnackBar(content: Text(t.einstFormateStapelnFehler('$e'))),
                  );
                }
              },
            );
          },
        ),
      ),
    ],
  );
}
