import 'dart:async';

import 'package:flutter/material.dart';

import 'package:kern/db/database.dart';
import 'package:kern/services/urheberangaben.dart';
import '../../l10n/app_localizations.dart';
import '../../services/meldungsdienst.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/einfuegbares_menue.dart';
import '../camera_presets_screen.dart';
import 'einstellungsstand.dart';

/// Der Platzhalter für das Aufnahmejahr in der Sprache der Oberfläche.
/// Die Vorlage versteht beide (siehe [Urheberangaben.fuerJahr]); gezeigt
/// wird der, den jemand in dieser Sprache erwartet.
String jahrPlatzhalterFuer(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'de'
    ? Urheberangaben.jahrPlatzhalter
    : Urheberangaben.jahrPlatzhalterEnglisch;

/// Urheber und Copyright (#542): die Vorlage der Bibliothek, mit der der
/// Import Fotos ohne eigene Angabe ergänzt, und der Knopf, der sie auf die
/// vorhandenen anwendet. Je Kamera abweichend: in den Kamera-Presets.
///
/// Die Vorlage gilt für die ganze Bibliothek und kommt über den Abgleich
/// auf alle Geräte – wer am Rechner importiert und wer vom Telefon
/// hochlädt, bekommt dieselbe.
class UrheberangabenGruppe extends StatelessWidget {
  const UrheberangabenGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) {
    // Wie der CARTO-Schlüssel: beim Aufklappen einmal geladen, danach
    // gehört das Feld dem Nutzer.
    unawaited(_ladeVorlage(stand));
    final t = AppTexte.of(context);
    final jahr = jahrPlatzhalterFuer(context);
    final laeuft = stand.urhebervorlageLaeuft;
    final leise = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text(t.einstUrheberText, style: leise),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  contextMenuBuilder: einfuegbaresMenue,
                  controller: stand.urheberVorlage,
                  decoration: InputDecoration(
                    labelText: t.einstUrheberFeld,
                    hintText: t.einstUrheberFeldHinweis,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _speichere(stand),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  contextMenuBuilder: einfuegbaresMenue,
                  controller: stand.rechteVorlage,
                  decoration: InputDecoration(
                    labelText: t.einstRechteFeld,
                    hintText: t.einstRechteFeldHinweis(jahr),
                    helperText: t.einstRechteJahr(jahr),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _speichere(stand),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton(
                      onPressed: laeuft ? null : () => _speichere(stand),
                      child: Text(t.allgSpeichern),
                    ),
                    OutlinedButton.icon(
                      onPressed: laeuft ? null : () => _wendeAn(stand),
                      icon: laeuft
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.done_all_outlined),
                      label: Text(t.einstUrheberAnwenden),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(t.einstUrheberAnwendenText, style: leise),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: Text(t.einstUrheberJeKamera),
            subtitle: Text(t.einstUrheberJeKameraText),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CameraPresetsScreen(library: stand.library),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _ladeVorlage(Einstellungsstand stand) async {
  if (stand.urhebervorlageGeladen) return;
  stand.urhebervorlageGeladen = true;
  final vorlage = await stand.library.db.urhebervorlage();
  if (!stand.aktiv || vorlage.leer) return;
  stand.aendere(() {
    stand.urheberVorlage.text = vorlage.urheber ?? '';
    stand.rechteVorlage.text = vorlage.rechte ?? '';
  });
}

/// Speichert, was in den Feldern steht; `false`, wenn es scheiterte.
Future<bool> _speichere(Einstellungsstand stand, {bool melden = true}) async {
  final t = AppTexte.of(stand.kontext);
  try {
    await stand.library.db.fuehreAus(
      UrhebervorlageSetzen(
        Urheberangaben.bereinigt(
          stand.urheberVorlage.text,
          stand.rechteVorlage.text,
        ),
      ),
    );
  } on Object catch (e) {
    melde.fehler(t.einstUrheberFehler('$e'));
    return false;
  }
  if (melden) melde.erfolg(t.einstUrheberGespeichert);
  return true;
}

/// Speichert die Felder und füllt damit alle Fotos ohne Urheber und ohne
/// Copyright.
///
/// Ohne Server liest es vorher einmal, was die Dateien selbst schon nennen
/// ([leseUrheberangabenNach]): Fotos aus der Zeit vor diesen Angaben
/// tragen ihren Urheber womöglich im EXIF, und die Vorlage soll ihn nicht
/// verdecken. Verbunden tut beides der Server; die Angaben kommen mit dem
/// Abgleich.
Future<void> _wendeAn(Einstellungsstand stand) async {
  if (stand.urhebervorlageLaeuft) return;
  final t = AppTexte.of(stand.kontext);
  stand.aendere(() => stand.urhebervorlageLaeuft = true);
  try {
    if (!await _speichere(stand, melden: false)) return;
    final db = stand.library.db;
    if ((await db.urhebervorlagen()).leer) {
      melde.hinweis(t.einstUrheberKeineVorlage);
      return;
    }
    final verbunden = stand.library.verbunden;
    if (!verbunden &&
        await db.aufgabeFertigAm(nachlaufUrheberangaben) == null) {
      melde.hinweis(t.einstUrheberLiestDateien);
      await leseUrheberangabenNach(db, stand.library.paths);
      await db.merkeAufgabenlauf(nachlaufUrheberangaben);
    }
    final anzahl = await db.fuehreAus(const UrhebervorlageAnwenden());
    if (verbunden && anzahl == 0) {
      melde.hinweis(t.einstUrheberAmServer);
    } else {
      melde.erfolg(t.einstUrheberAngewendet(anzahl));
    }
  } on Object catch (e) {
    melde.fehler(t.einstUrheberFehler('$e'));
  } finally {
    stand.urhebervorlageLaeuft = false;
    if (stand.aktiv) stand.aendere(() {});
  }
}
