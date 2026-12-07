/// Was die Karte zeigt, wenn sie nicht die ganze Bibliothek zeigt (#542).
///
/// Ein Suchergebnis, ein Album, die Fotos einer Person – und darüber ein
/// Zeitraum. Eigene Datei statt weiterer Zeilen im Kartenbildschirm: Der
/// Filter entscheidet nur, **welche** Punkte auf die Karte kommen; wie sie
/// gezeichnet werden, bleibt dort.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';

import '../../l10n/app_localizations.dart';
import '../../state/library_state.dart';
import '../../theme/app_spacing.dart';
import '../map_screen.dart';

/// Woher eine Auswahl auf der Karte stammt – für ihre Beschriftung.
enum Kartenauswahl { suche, album, person }

/// Welche Fotos die Karte zeigt.
@immutable
class Kartenfilter {
  const Kartenfilter({this.auswahl, this.name, this.ids, this.zeitraum});

  /// Die ganze Bibliothek.
  static const keiner = Kartenfilter();

  /// Woher [ids] stammen; `null` ohne Auswahl.
  final Kartenauswahl? auswahl;

  /// Suchtext, Albumname oder Name der Person.
  final String? name;

  /// Nur diese Aufnahmen; `null` heisst alle.
  final Set<String>? ids;

  /// Nur Aufnahmen aus diesen Tagen, beide Enden eingeschlossen.
  final DateTimeRange? zeitraum;

  bool get aktiv => ids != null || zeitraum != null;

  Kartenfilter mitZeitraum(DateTimeRange? neu) =>
      Kartenfilter(auswahl: auswahl, name: name, ids: ids, zeitraum: neu);

  /// Ohne Suchergebnis, Album oder Person; der Zeitraum bleibt.
  Kartenfilter get ohneAuswahl => Kartenfilter(zeitraum: zeitraum);

  /// Ob [ort] dazugehört.
  ///
  /// Der Zeitraum zählt in ganzen Tagen der Ortszeit: Wer „3. bis 5. Mai“
  /// wählt, meint auch das Foto vom 5. Mai um 22 Uhr. Die Auswahl liefert
  /// beide Tage um Mitternacht.
  bool passt(Kartenort ort) {
    if (ids case final nur? when !nur.contains(ort.id)) return false;
    if (zeitraum case final z?) {
      final ab = DateTime(z.start.year, z.start.month, z.start.day);
      final vor = DateTime(z.end.year, z.end.month, z.end.day + 1);
      if (ort.zeit.isBefore(ab) || !ort.zeit.isBefore(vor)) return false;
    }
    return true;
  }

  /// Was von [alle] dazugehört, in derselben Reihenfolge.
  List<Kartenort> anwenden(List<Kartenort> alle) => aktiv
      ? [
          for (final o in alle)
            if (passt(o)) o,
        ]
      : alle;

  /// Die Beschriftung der Auswahl, `null` ohne.
  String? auswahlText(AppTexte t) => switch (auswahl) {
    null => null,
    Kartenauswahl.suche =>
      name == null || name!.trim().isEmpty
          ? t.karteFilterSuchergebnis
          : t.karteFilterSuche(name!.trim()),
    Kartenauswahl.album => t.karteFilterAlbum(name ?? ''),
    Kartenauswahl.person => t.karteFilterPerson(name ?? ''),
  };

  /// Der Zeitraum als Text, `null` ohne.
  String? zeitraumText(BuildContext context) {
    final z = zeitraum;
    if (z == null) return null;
    final format = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final von = format.format(z.start), bis = format.format(z.end);
    return von == bis
        ? von
        : AppTexte.of(context).karteZeitraumVonBis(von, bis);
  }
}

/// Ersetzt die Punkte zu [ids] in [alle] durch [neu] – nach der
/// Vollansicht, in der genau diese Fotos offen waren (#536).
///
/// `null`, wenn sich nichts geändert hat: Dann muss die Karte weder neu
/// gruppieren noch neu zeichnen. Bisher lud sie nach jeder Rückkehr die
/// ganze Bibliothek neu, auch wenn man nur ein Foto angesehen hatte.
List<Kartenort>? kartenorteErsetzt(
  List<Kartenort> alle,
  Iterable<String> ids,
  List<Kartenort> neu,
) {
  final betroffen = ids.toSet();
  final vorher = {
    for (final o in alle)
      if (betroffen.contains(o.id)) o.id: o,
  };
  final nachher = {for (final o in neu) o.id: o};
  if (vorher.length == nachher.length &&
      vorher.entries.every((e) => nachher[e.key] == e.value)) {
    return null;
  }
  return [
    for (final o in alle)
      if (!betroffen.contains(o.id)) o,
    ...neu,
  ]..sort(kartenortNeuesteZuerst);
}

/// Öffnet die Karte mit genau diesen Fotos.
///
/// Die Einstiege übergeben, was sie gerade zeigen – dieselbe Menge, die
/// man vor sich hat, statt sie für die Karte eigens neu zu erfragen.
Future<void> zeigeAufKarte(
  BuildContext context,
  LibraryState library, {
  required Kartenauswahl auswahl,
  String? name,
  required Iterable<String> ids,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => MapScreen(
      library: library,
      filter: Kartenfilter(auswahl: auswahl, name: name, ids: ids.toSet()),
    ),
  ),
);

/// Fragt nach einem Zeitraum zwischen dem ersten und dem letzten Foto.
Future<DateTimeRange?> waehleKartenzeitraum(
  BuildContext context, {
  required List<Kartenort> orte,
  DateTimeRange? bisher,
}) {
  var frueh = DateTime.now(), spaet = DateTime.now();
  for (final o in orte) {
    if (o.zeit.isBefore(frueh)) frueh = o.zeit;
    if (o.zeit.isAfter(spaet)) spaet = o.zeit;
  }
  final erster = DateTime(frueh.year, frueh.month, frueh.day);
  final letzter = DateTime(spaet.year, spaet.month, spaet.day);
  DateTime klemme(DateTime d) => d.isBefore(erster)
      ? erster
      : d.isAfter(letzter)
      ? letzter
      : d;
  return showDateRangePicker(
    context: context,
    firstDate: erster,
    lastDate: letzter,
    initialDateRange: bisher == null
        ? null
        : DateTimeRange(start: klemme(bisher.start), end: klemme(bisher.end)),
    helpText: AppTexte.of(context).karteZeitraum,
  );
}

/// Die Leiste über einer gefilterten Karte.
///
/// Deutlich abgesetzt, weil eine Karte mit zwanzig Punkten sonst aussieht
/// wie eine Bibliothek mit zwanzig verorteten Fotos. Jeder Teil lässt sich
/// einzeln wegnehmen, der Knopf rechts nimmt alles.
class Kartenfilterleiste extends StatelessWidget {
  const Kartenfilterleiste({
    super.key,
    required this.filter,
    required this.anzahl,
    required this.beiAuswahlWeg,
    required this.beiZeitraumWaehlen,
    required this.beiZeitraumWeg,
    required this.beiAllesWeg,
  });

  final Kartenfilter filter;

  /// Wie viele Fotos der Filter auf der Karte lässt.
  final int anzahl;
  final VoidCallback beiAuswahlWeg;
  final VoidCallback beiZeitraumWaehlen;
  final VoidCallback beiZeitraumWeg;
  final VoidCallback beiAllesWeg;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final auswahl = filter.auswahlText(t);
    final zeitraum = filter.zeitraumText(context);
    return Material(
      color: farben.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.filter_alt,
              size: 18,
              color: farben.onSecondaryContainer,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    t.karteGefiltert(anzahl),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: farben.onSecondaryContainer,
                    ),
                  ),
                  if (auswahl != null)
                    InputChip(
                      avatar: Icon(switch (filter.auswahl) {
                        Kartenauswahl.album => Icons.photo_album_outlined,
                        Kartenauswahl.person => Icons.person_outline,
                        _ => Icons.search,
                      }, size: 16),
                      label: Text(auswahl),
                      onDeleted: beiAuswahlWeg,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (zeitraum != null)
                    InputChip(
                      avatar: const Icon(Icons.date_range, size: 16),
                      label: Text(zeitraum),
                      onPressed: beiZeitraumWaehlen,
                      onDeleted: beiZeitraumWeg,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: beiAllesWeg,
              child: Text(t.karteFilterAufheben),
            ),
          ],
        ),
      ),
    );
  }
}
