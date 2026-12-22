import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/neuester_stand.dart';
import 'package:kern/services/rueckblick.dart';

import '../bilder.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'betrachter.dart';

/// „Vor x Jahren“ über der Zeitleiste (Issue #130): je ein Kärtchen pro
/// Jahrgang mit Aufnahmen von heute – oder, wenn der Tag nichts hat, aus
/// diesem Monat (siehe [waehleRueckblick] im Kern, dieselbe Wahl wie am
/// Rechner). Ein Tipp öffnet den Jahrgang im Betrachter.
class Erinnerungsstreifen extends StatefulWidget {
  const Erinnerungsstreifen({
    super.key,
    required this.sitzung,
    this.heute,
    this.stand = 0,
    @visibleForTesting this.uhr = DateTime.now,
  });

  final Sitzung sitzung;

  /// Für Tests; sonst der heutige Tag. Gelesen bei jedem Laden.
  final DateTime? heute;

  /// Ändert sich das (etwa die Zahl der Aufnahmen), wird neu gefragt –
  /// höchstens einmal je Minute (siehe [_ErinnerungsstreifenState]).
  final int stand;

  /// Die Uhr, wenn [heute] fehlt – für Tests, die Mitternacht erleben.
  final DateTime Function() uhr;

  @override
  State<Erinnerungsstreifen> createState() => _ErinnerungsstreifenState();
}

/// Ein geladener Rückblick samt dem Tag, für den er gilt.
typedef _Stand = ({DateTime heute, Rueckblick<AssetData> rueckblick});

/// **Wann der Streifen neu fragt (#642).** Vorher bei jeder Änderung von
/// [Erinnerungsstreifen.stand], also bei jeder Aufnahme, die eine
/// Sicherung hochlud – und den Tag bestimmte nur dieses Laden. Blieb die
/// App über Nacht im Speicher, zeigte der Streifen am Morgen die
/// Erinnerungen von gestern, bis zufällig neue Fotos kamen.
///
/// Jetzt über [neuesterStand]: Eine neue Menge lädt sofort, weitere
/// innerhalb einer Minute werden zu einem Nachlauf. Der Tag wird bei
/// jedem Laden bestimmt, jede Minute geprüft und beim Zurückkehren aus dem
/// Hintergrund – dort laufen keine Zeitgeber, und das Telefon kommt am
/// Morgen meist von dort.
class _ErinnerungsstreifenState extends State<Erinnerungsstreifen> {
  final _aenderungen = StreamController<void>();
  final _tagPruefen = StreamController<void>();
  late final AppLifecycleListener _lebenslauf;
  late final Stream<_Stand> _rueckblick = neuesterStand(
    aenderungen: _aenderungen.stream,
    laden: _lade,
    fenster: const Duration(minutes: 1),
    jetzt: () => widget.heute ?? widget.uhr(),
    tagPruefen: _tagPruefen.stream,
  );

  @override
  void initState() {
    super.initState();
    // Das erste Laden; der Strom hält die Meldung, bis jemand zuhört.
    _aenderungen.add(null);
    _lebenslauf = AppLifecycleListener(onResume: () => _tagPruefen.add(null));
  }

  @override
  void dispose() {
    _lebenslauf.dispose();
    unawaited(_aenderungen.close());
    unawaited(_tagPruefen.close());
    super.dispose();
  }

  Future<_Stand> _lade(DateTime heute) async {
    final db = widget.sitzung.db;
    final amTag = await db.assetsOnThisDay(heute);
    final imMonat = amTag.isEmpty
        ? await db.assetsInDiesemMonat(heute)
        : const <AssetData>[];
    return (
      heute: heute,
      rueckblick: waehleRueckblick(
        amTag: amTag,
        imMonat: imMonat,
        wann: (a) => a.fileCreatedAt.toLocal(),
        heute: heute,
      ),
    );
  }

  @override
  void didUpdateWidget(Erinnerungsstreifen alt) {
    super.didUpdateWidget(alt);
    if (alt.stand != widget.stand) _aenderungen.add(null);
    if (alt.heute != widget.heute) _tagPruefen.add(null);
  }

  void _oeffne(List<AssetData> dinge) => Navigator.of(context).push(
    betrachterWeg(
      Betrachter(
        sitzung: widget.sitzung,
        zeilen: [for (final a in dinge) Rasterzeile.aus(a)],
        start: 0,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    return StreamBuilder<_Stand>(
      stream: _rueckblick,
      builder: (context, s) {
        final stand = s.data;
        if (stand == null || stand.rueckblick.art == Rueckblickart.keiner) {
          return const SizedBox.shrink();
        }
        final (:heute, rueckblick: r) = stand;
        final monat = DateFormat.MMMM(
          sprache,
        ).format(DateTime(heute.year, heute.month));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                t.erinnerungenTitel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: r.gruppen.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final g = r.gruppen[i];
                  final text = r.art == Rueckblickart.tag
                      ? t.erinnerungenVorJahren(g.jahreHer)
                      : t.erinnerungenMonatVorJahren(monat, g.jahreHer);
                  return _Karte(
                    sitzung: widget.sitzung,
                    titelbild: g.dinge.first,
                    text: text,
                    anzahl: g.dinge.length,
                    onTap: () => _oeffne(g.dinge),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Karte extends StatelessWidget {
  const _Karte({
    required this.sitzung,
    required this.titelbild,
    required this.text,
    required this.anzahl,
    required this.onTap,
  });

  final Sitzung sitzung;
  final AssetData titelbild;
  final String text;
  final int anzahl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 120,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Miniatur(
              paths: sitzung.paths,
              relativ: titelbild.thumbnailRelativePath,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                  ),
                  Text(
                    AppTexte.of(context).erinnerungenAnzahl(anzahl),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
