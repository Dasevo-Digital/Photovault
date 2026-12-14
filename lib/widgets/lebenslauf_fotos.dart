import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/ereignisvorschlaege.dart';
import 'package:kern/services/lebenslauf.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../screens/asset_viewer_screen.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'asset_thumbnail_tile.dart';

/// Öffnet [liste] im Betrachter, ab [i].
void _oeffnen(
  BuildContext context,
  LibraryState library,
  List<AssetData> liste,
  int i,
) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => AssetViewerScreen(
        assets: liste,
        initialIndex: i,
        paths: library.paths,
        db: library.db,
        library: library,
        onToggleFavorite: (a) =>
            library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
      ),
    ),
  );
}

/// Eine Reihe kleiner Bilder.
class _Bildreihe extends StatelessWidget {
  const _Bildreihe({required this.library, required this.fotos});

  final LibraryState library;
  final List<AssetData> fotos;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: fotos.length,
      separatorBuilder: (_, _) => const SizedBox(width: 4),
      itemBuilder: (context, i) => SizedBox(
        width: 64,
        child: AssetThumbnailTile(
          asset: Rasterzeile.aus(fotos[i]),
          paths: library.paths,
          onTap: () => _oeffnen(context, library, fotos, i),
        ),
      ),
    ),
  );
}

/// Die Fotos der Person vom Tag eines Ereignisses (#608).
class Tagesfotos extends StatefulWidget {
  const Tagesfotos({
    super.key,
    required this.library,
    required this.personId,
    required this.tag,
  });

  final LibraryState library;
  final String personId;
  final DateTime tag;

  @override
  State<Tagesfotos> createState() => _TagesfotosState();
}

class _TagesfotosState extends State<Tagesfotos> {
  /// Einmal je Person und Tag – nicht bei jedem Neuaufbau neu gefragt,
  /// sonst springen die Zeilen beim Ändern eines Ereignisses (#617).
  late Future<List<AssetData>> _fotos = _lade();

  Future<List<AssetData>> _lade() =>
      widget.library.db.fotosDerPersonAmTag(widget.personId, widget.tag);

  @override
  void didUpdateWidget(Tagesfotos alt) {
    super.didUpdateWidget(alt);
    if (alt.personId != widget.personId || alt.tag != widget.tag) {
      _fotos = _lade();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _fotos,
    builder: (context, s) {
      final fotos = s.data ?? const <AssetData>[];
      if (fotos.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: _Bildreihe(library: widget.library, fotos: fotos),
      );
    },
  );
}

/// Sucht Vorschläge für den Lebenslauf von [person] – mit dem
/// Text-Encoder, sofern installiert, sonst keine.
Future<List<Ereignisvorschlag>> lebenslaufvorschlaege(
  LibraryState library,
  PersonData person,
  List<DateTime> vorhanden,
) async {
  final texte = await library.clipTextHalter.mit(
    (c) async => (
      ereignisse: {
        for (final e in ereignisbeschreibungen.entries)
          e.key: await c.embedText(e.value),
      },
      kontraste: [for (final k in ereigniskontraste) await c.embedText(k)],
    ),
  );
  if (texte == null) return const [];
  // Gescannte Fotos tragen den Tag des Scannens – Omas Hochzeitsbilder
  // ergäben sonst eine Hochzeit im Jahr des Scannens (#617).
  final kandidaten = [
    for (final a in await library.db.assetsFuerPersonen([person.id]))
      if (!a.datumGeschaetzt &&
          a.type != 'VIDEO' &&
          !vomScanner(a.cameraMake, a.cameraModel))
        a,
  ];
  // Die Vektoren in einer Abfrage je Stück, nicht je Foto (#617).
  final vektoren = await library.db.einbettungenFuer([
    for (final a in kandidaten) a.id,
  ]);
  final fotos = [
    for (final a in kandidaten)
      if (vektoren[a.id] case final v?)
        (id: a.id, datum: a.fileCreatedAt, vektor: v),
  ];
  return ereignisvorschlaege(
    fotos: fotos,
    geburt: person.geburtsdatum,
    ereignisse: texte.ereignisse,
    kontraste: texte.kontraste,
    vorhanden: vorhanden,
  );
}

/// Der Text, den ein angenommener Vorschlag im Lebenslauf trägt.
String vorschlagsname(AppTexte t, Vorschlagsereignis a) => switch (a) {
  Vorschlagsereignis.taufe => t.lebenslaufTaufe,
  Vorschlagsereignis.einschulung => t.lebenslaufEinschulung,
  Vorschlagsereignis.hochzeit => t.lebenslaufHochzeit,
};

/// Die Vorschläge über dem Lebenslauf: annehmen trägt das Ereignis ein,
/// verwerfen blendet es für diesen Besuch aus.
class Lebenslaufvorschlaege extends StatefulWidget {
  const Lebenslaufvorschlaege({
    super.key,
    required this.library,
    required this.person,
    required this.vorhanden,
  });

  final LibraryState library;
  final PersonData person;
  final List<DateTime> vorhanden;

  @override
  State<Lebenslaufvorschlaege> createState() => _LebenslaufvorschlaegeState();
}

class _LebenslaufvorschlaegeState extends State<Lebenslaufvorschlaege> {
  late final Future<List<Ereignisvorschlag>> _suche = lebenslaufvorschlaege(
    widget.library,
    widget.person,
    widget.vorhanden,
  );
  final _erledigt = <Vorschlagsereignis>{};

  Future<void> _annehmen(Ereignisvorschlag v) async {
    final t = AppTexte.of(context);
    setState(() => _erledigt.add(v.art));
    await widget.library.db.fuehreAus(
      EreignisHinzufuegen((
        id: const Uuid().v4(),
        personId: widget.person.id,
        art: ereignisartZuText(switch (v.art) {
          Vorschlagsereignis.hochzeit => Ereignisart.hochzeit,
          Vorschlagsereignis.einschulung => Ereignisart.ausbildung,
          Vorschlagsereignis.taufe => Ereignisart.sonstiges,
        }),
        datum: v.tag,
        ort: null,
        notiz: v.art == Vorschlagsereignis.hochzeit
            ? null
            : vorschlagsname(t, v.art),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return FutureBuilder(
      future: _suche,
      builder: (context, s) {
        final offen = [
          for (final v in s.data ?? const <Ereignisvorschlag>[])
            if (!_erledigt.contains(v.art)) v,
        ];
        if (offen.isEmpty) return const SizedBox.shrink();
        final grau = Theme.of(context).colorScheme.onSurfaceVariant;
        return Card(
          margin: const EdgeInsets.all(AppSpacing.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.lebenslaufVorschlaege,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  t.lebenslaufVorschlaegeHinweis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: grau),
                ),
                for (final v in offen) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.lebenslaufVorschlag(
                            vorschlagsname(t, v.art),
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(v.tag),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _erledigt.add(v.art)),
                        child: Text(t.lebenslaufVorschlagVerwerfen),
                      ),
                      FilledButton.tonal(
                        onPressed: () => _annehmen(v),
                        child: Text(t.lebenslaufVorschlagEintragen),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  FutureBuilder(
                    future: _fotos(v.fotoIds),
                    builder: (context, f) => _Bildreihe(
                      library: widget.library,
                      fotos: f.data ?? const [],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  final _fotoCache = <String, Future<List<AssetData>>>{};

  Future<List<AssetData>> _fotos(List<String> ids) =>
      _fotoCache[ids.join(',')] ??= () async {
        final db = widget.library.db;
        final zeilen = await (db.select(
          db.assets,
        )..where((t) => t.id.isIn(ids.take(8)))).get();
        final nachId = {for (final a in zeilen) a.id: a};
        return [for (final id in ids.take(8)) ?nachId[id]];
      }();
}
