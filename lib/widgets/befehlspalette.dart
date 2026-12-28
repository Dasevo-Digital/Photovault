import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/laendernamen.dart' show landAnzeige;
import 'package:kern/services/suchlauf.dart' show suchauswahl;
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:zierbild/bibliothek_eintraege.dart';

import '../l10n/app_localizations.dart';
import '../services/globale_suche.dart';
import 'seitenleiste.dart';

/// Ein Ort aus der Bibliothek: ein Land oder eine Stadt darin.
typedef Ortsfund = ({String land, String? stadt, String name});

/// Was die Palette ausser den Befehlen durchsucht (#728): Personen,
/// Alben samt intelligenten und geteilten, Orte, Reisen und Schlagwörter.
///
/// Erst das, was in der Bibliothek liegt; die geteilten Alben fragt sie
/// beim Server nach und hängt sie an, sobald sie da sind. Scheitert das
/// (offline), fehlen nur sie.
ValueListenable<List<Fund>> ladeSuchbestand(
  AppDatabase db,
  AppTexte t, {
  required String sprache,
  Teilungszugang? zugang,
}) {
  final bestand = ValueNotifier<List<Fund>>(const []);
  unawaited(() async {
    try {
      final w = await suchauswahl(db);
      final alben = await db.alleAlben();
      final klug = await db.gespeicherteSuchen();
      final reisen = await db.alleReisen();
      final schlagwoerter = await db.alleTags();
      bestand.value = [
        ...bestand.value,
        for (final p in w.personen) Fund(Fundart.person, p.name, wert: p),
        for (final a in alben) Fund(Fundart.album, a.name, wert: a),
        for (final s in klug)
          Fund(
            Fundart.album,
            s.name,
            unterzeile: t.befehlspaletteIntelligent,
            wert: s,
          ),
        for (final o in w.orte) ...[
          Fund(
            Fundart.ort,
            landAnzeige(o.land, sprache),
            unterzeile: t.befehlspaletteLand,
            wert: (
              land: o.land,
              stadt: null,
              name: landAnzeige(o.land, sprache),
            ),
          ),
          for (final s in o.staedte)
            Fund(
              Fundart.ort,
              s,
              unterzeile: landAnzeige(o.land, sprache),
              wert: (land: o.land, stadt: s, name: s),
            ),
        ],
        for (final r in reisen)
          Fund(
            Fundart.reise,
            r.name,
            unterzeile: r.von.year == r.bis.year
                ? '${r.von.year}'
                : '${r.von.year}–${r.bis.year}',
            wert: r,
          ),
        for (final s in schlagwoerter)
          Fund(Fundart.schlagwort, s.name, wert: s),
      ];
    } on Object catch (e) {
      debugPrint('Befehlspalette: Bibliothek nicht gelesen – $e');
    }
    final v = zugang?.verbindung;
    if (v == null) return;
    try {
      final d = await v.hole(
        'api/v1/geteilt',
        zeitlimit: const Duration(seconds: 10),
      );
      final geteilt = [
        for (final x in (d['alben'] as List? ?? const []))
          GeteiltesAlbum.aus((x as Map).cast<String, Object?>()),
      ];
      bestand.value = [
        ...bestand.value,
        // Eine verschlossene Zeitkapsel lässt sich noch nicht öffnen.
        for (final g in geteilt)
          if (g.freiAb == null)
            Fund(
              Fundart.album,
              g.name,
              unterzeile: t.befehlspaletteGeteilt(g.besitzer),
              wert: g,
            ),
      ];
    } on KeineVerbindung {
      // Offline: die geteilten Alben fehlen.
    } on Serverfehler {
      // Ein Server ohne geteilte Alben.
    }
  }());
  return bestand;
}

/// Die Befehlspalette hinter ⌘K: Bereiche der App und, was in der
/// Bibliothek liegt, nach Art gruppiert (siehe [paletteTreffer]). Enter
/// öffnet den ersten Treffer; als letzter steht die Satzsuche.
class Befehlspalette extends SearchDelegate<Fund?> {
  Befehlspalette({
    required this.ziele,
    required this.current,
    required this.bestand,
    required this.texte,
  }) : super(searchFieldLabel: texte.befehlspaletteHinweis);

  final List<Leisteneintrag> ziele;
  final int current;
  final ValueListenable<List<Fund>> bestand;
  final AppTexte texte;

  List<Fund> get _befehle => [
    for (var i = 0; i < ziele.length; i++)
      Fund(Fundart.befehl, ziele[i].text, wert: i),
  ];

  List<Fund> get _treffer =>
      paletteTreffer(query, [..._befehle, ...bestand.value]);

  /// Enter im Suchfeld öffnet den ersten Treffer, statt eine zweite
  /// Liste zu zeigen.
  @override
  void showResults(BuildContext context) {
    final t = _treffer;
    if (t.isNotEmpty) close(context, t.first);
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
        onPressed: () => query = '',
        icon: const Icon(Icons.clear),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _liste(context);

  @override
  Widget buildSuggestions(BuildContext context) => _liste(context);

  String? _gruppe(Fundart art) => switch (art) {
    Fundart.befehl => texte.befehlspaletteBefehle,
    Fundart.person => texte.navPersonen,
    Fundart.album => texte.navAlben,
    Fundart.ort => texte.navOrte,
    Fundart.reise => texte.navReisen,
    Fundart.schlagwort => texte.befehlspaletteSchlagwoerter,
    Fundart.satz => null,
  };

  Widget _symbol(BuildContext context, Fund f) {
    final (IconData icon, Color? farbe) = switch (f.art) {
      Fundart.befehl => (
        ziele[f.wert! as int].icon,
        ziele[f.wert! as int].farbe,
      ),
      Fundart.person => (
        Bibliothekssymbole.personen,
        Bibliotheksfarben.personen,
      ),
      Fundart.album => (Bibliothekssymbole.alben, null),
      Fundart.ort => (Bibliothekssymbole.orte, Bibliotheksfarben.orte),
      Fundart.reise => (Bibliothekssymbole.reisen, Bibliotheksfarben.reisen),
      Fundart.schlagwort => (Icons.sell_outlined, null),
      Fundart.satz => (Bibliothekssymbole.suche, null),
    };
    return Farbsymbol(
      icon: icon,
      farbe: farbe ?? Theme.of(context).colorScheme.primary,
      groesse: 32,
      aktiv: f.art == Fundart.befehl && f.wert == current,
    );
  }

  Widget _liste(BuildContext context) => ValueListenableBuilder<List<Fund>>(
    valueListenable: bestand,
    builder: (context, _, _) {
      final treffer = _treffer;
      final zeilen = <Widget>[
        if (query.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              texte.befehlspalettePraefixe,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ];
      Fundart? vorher;
      for (var i = 0; i < treffer.length; i++) {
        final f = treffer[i];
        final gruppe = _gruppe(f.art);
        if (f.art != vorher && gruppe != null) {
          zeilen.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(
                gruppe,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          );
        }
        vorher = f.art;
        zeilen.add(
          ListTile(
            leading: _symbol(context, f),
            title: Text(
              f.art == Fundart.satz
                  ? texte.befehlspaletteSatz(f.titel)
                  : f.titel,
            ),
            subtitle: f.unterzeile == null ? null : Text(f.unterzeile!),
            // Was Enter öffnet.
            selected: i == 0 && query.trim().isNotEmpty,
            onTap: () => close(context, f),
          ),
        );
      }
      if (treffer.isEmpty) {
        zeilen.add(
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(texte.befehlspaletteLeer)),
          ),
        );
      }
      return ListView(children: zeilen);
    },
  );
}
