import 'package:teilen_ui/collage.dart' show Collagewahl;
import 'package:teilen_ui/erinnerungen_beobachten.dart';
import 'package:teilen_ui/erinnerungsfilter.dart';
import 'package:teilen_ui/geteilte_alben.dart' show teilenTexte;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/collage.dart';
import 'package:kern/services/jahresrueckblick.dart';
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/rueckblickseite.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/diashow_export.dart';
import '../widgets/fotobuch_export.dart';
import '../widgets/month_grouped_asset_grid.dart';
import '../widgets/profilbild.dart';
import '../widgets/selection_action_bar.dart' show oeffneCollageseite;
import 'asset_viewer_screen.dart';
import 'person_detail_screen.dart';
import 'reise_detail_screen.dart';

typedef _Inhalt = Jahresinhalt;

/// Die Zahlen eines Jahres in einer Zeile – „1.234 Fotos · 187 Tage ·
/// 5 Länder“, dieselben wie oben auf der Seite. So steht es auf der Karte
/// zum Jahresende (#684) und auf der Schlusskarte des Jahresfilms (#685);
/// was darin steht, regelt der Kern für alle Oberflächen
/// ([jahreszahlenzeile], #695).
String jahreskennzahlen(AppTexte t, Jahreszahlen z) =>
    zahlenzeileText(t, jahreszahlenzeile(z));

/// Eine [zahlenzeile] in Worten.
String zahlenzeileText(AppTexte t, List<Zahlenteil> teile) =>
    [for (final z in teile) _zahlwort(t, z.art, z.anzahl)].join(' · ');

String _zahlwort(AppTexte t, Jahreszahl art, int n) => switch (art) {
  Jahreszahl.fotos => t.jahresendeFotos(n),
  Jahreszahl.videos => t.jahresendeVideos(n),
  Jahreszahl.tage => t.jahresendeTage(n),
  Jahreszahl.laender => t.jahresendeLaender(n),
};

/// **Ein Jahr in Zahlen und Bildern** – siehe [jahresauswahl].
class JahresrueckblickScreen extends StatefulWidget {
  final LibraryState library;
  final int jahr;

  /// Schreibt den Jahresfilm; ohne: [jahresfilmExportieren]. Für Tests.
  final Future<void> Function(Jahresfilmauftrag auftrag)? jahresfilm;

  const JahresrueckblickScreen({
    super.key,
    required this.library,
    required this.jahr,
    this.jahresfilm,
  });

  @override
  State<JahresrueckblickScreen> createState() => _JahresrueckblickScreenState();
}

class _JahresrueckblickScreenState extends State<JahresrueckblickScreen>
    with ErinnerungenBeobachten<JahresrueckblickScreen> {
  @override
  AppDatabase get erinnerungsDb => widget.library.db;
  @override
  Future<void> erinnerungenNeuLaden() {
    _wechsle(_jahr);
    return _inhalt;
  }

  late int _jahr = widget.jahr;
  late Future<_Inhalt> _inhalt = _laden(_jahr);

  void _wechsle(int jahr) => setState(() {
    _jahr = jahr;
    _inhalt = _laden(jahr);
  });

  Future<_Inhalt> _laden(int jahr) => jahresinhalt(widget.library.db, jahr);

  /// Ob es die Jahrescollage hier gibt (#687): ohne Server immer –
  /// gezeichnet wird dann am Rechner –, verbunden nur, wenn der Server
  /// die Fähigkeit `jahresrueckblick` meldet. Ein älterer kennt die
  /// Vorlage „12 Monate“ nicht und zeichnete still ein gewöhnliches Raster.
  late final Future<bool> _collageMoeglich = widget.library.verbunden
      ? widget.library.serverKennt('jahresrueckblick')
      : Future.value(true);

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final heute = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(t.jahresrueckblickTitel(_jahr)),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_alt_outlined),
            tooltip: teilenTexte(context).erinnerungsfilterTitel,
            onPressed: () async {
              if (await zeigeErinnerungsfilter(context, widget.library.db) &&
                  mounted) {
                _wechsle(_jahr);
              }
            },
          ),

          IconButton(
            tooltip: t.jahresrueckblickVorjahr,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _wechsle(_jahr - 1),
          ),
          IconButton(
            tooltip: t.jahresrueckblickFolgejahr,
            icon: const Icon(Icons.chevron_right),
            onPressed: _jahr >= heute.year ? null : () => _wechsle(_jahr + 1),
          ),
        ],
      ),
      body: FutureBuilder<_Inhalt>(
        key: ObjectKey(_inhalt),
        future: _inhalt,
        builder: (context, schnappschuss) {
          if (schnappschuss.hasError) {
            return Center(
              child: Text(teilenTexte(context).erinnerungenLadeFehler),
            );
          }
          final inhalt = schnappschuss.data;
          if (inhalt == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final z = inhalt.zahlen;
          if (z.fotos + z.videos == 0) {
            return Center(child: Text(t.jahresrueckblickLeer(_jahr)));
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _kennzahlen(context, t, z),
              const SizedBox(height: AppSpacing.lg),
              _monate(context, z),
              _aktionen(context, t, inhalt),
              ..._hoehepunkte(context, t, inhalt),
              if (inhalt.auswahl.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                _ueberschrift(
                  context,
                  t.jahresrueckblickAuswahl,
                  aktion: IconButton(
                    tooltip: t.fotobuchAlsPdf,
                    icon: const Icon(Icons.menu_book_outlined),
                    onPressed: () => fotobuchExportieren(
                      context,
                      widget.library,
                      inhalt.auswahl,
                      titel: t.jahresrueckblickTitel(_jahr),
                      untertitel: t.jahresrueckblickUmfang(z.fotos, z.tage),
                      dateiname: 'jahresrueckblick-$_jahr.pdf',
                    ),
                  ),
                ),
                _auswahl(context, inhalt.auswahl),
              ],
              if (inhalt.personen.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                _ueberschrift(context, t.jahresrueckblickPersonen),
                _personen(context, t, inhalt.personen),
              ],
              if (inhalt.reisen.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                _ueberschrift(context, t.jahresrueckblickReisen),
                for (final r in inhalt.reisen)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.luggage_outlined),
                    title: Text(r.name),
                    subtitle: Text(_zeitraum(context, r.von, r.bis)),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReiseDetailScreen(
                          library: widget.library,
                          reise: r,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Was sich aus dem Jahr machen lässt: der Jahresfilm (#685) und die
  /// Collage „12 Monate“ (#687). Das Fotobuch steht wie bisher bei den
  /// besten Fotos, aus denen es entsteht.
  Widget _aktionen(BuildContext context, AppTexte t, _Inhalt inhalt) {
    final film = inhalt.film.isNotEmpty;
    final collage = inhalt.monatsbeste.length >= collageMindestens;
    if (!film && !collage) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          if (film)
            Tooltip(
              message: t.jahresfilmTooltip,
              child: FilledButton.tonalIcon(
                key: const ValueKey('jahresfilm'),
                onPressed: () => _jahresfilm(context, t, inhalt),
                icon: const Icon(Icons.movie_creation_outlined),
                label: Text(t.jahresfilm),
              ),
            ),
          if (collage)
            FutureBuilder<bool>(
              future: _collageMoeglich,
              builder: (context, moeglich) => moeglich.data ?? false
                  ? Tooltip(
                      message: t.jahrescollageTooltip,
                      child: FilledButton.tonalIcon(
                        key: const ValueKey('jahrescollage'),
                        onPressed: () => _jahrescollage(context, inhalt),
                        icon: const Icon(Icons.calendar_view_month_outlined),
                        label: Text(t.jahrescollage),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  /// Der Jahresfilm (#685): Titelkarte mit dem Jahr, je Monat eine Karte
  /// mit seinem Namen und seinen Fotos, zum Schluss die Zahlen der Seite.
  Future<void> _jahresfilm(BuildContext context, AppTexte t, _Inhalt inhalt) {
    final sprache = Localizations.localeOf(context).toString();
    final jahr = _jahr;
    final Jahresfilmauftrag auftrag = (
      titel: '$jahr',
      untertitel: t.jahresfilmUntertitel,
      kapitel: [
        for (final k in inhalt.film)
          (
            titel: DateFormat.MMMM(sprache).format(DateTime(jahr, k.monat)),
            fotos: k.fotos,
          ),
      ],
      schluss: (titel: '$jahr', untertitel: jahreskennzahlen(t, inhalt.zahlen)),
      dateiname: 'jahresfilm-$jahr.mp4',
    );
    return (widget.jahresfilm ??
        (a) => jahresfilmExportieren(context, widget.library, a))(auftrag);
  }

  /// Die Collage „12 Monate“ (#687): je Monat das beste Foto in
  /// Monatsfolge, gelegt auf den 31.12. des Jahres.
  Future<void> _jahrescollage(BuildContext context, _Inhalt inhalt) async {
    final bote = ScaffoldMessenger.of(context);
    final gespeichert = teilenTexte(context).collageGespeichert;
    final fotos = [for (final b in inhalt.monatsbeste) b.foto];
    if (await oeffneCollageseite(
      context,
      widget.library,
      fotos,
      anfang: Collagewahl(
        ids: [for (final a in fotos) a.id],
        vorlage: jahrescollageVorlageId,
        format: jahrescollageFormat,
        jahr: _jahr,
      ),
    )) {
      bote.showSnackBar(SnackBar(content: Text(gespeichert)));
    }
  }

  /// Was in diesem Jahr besonders war (#686) – nur die Karten, die belegt
  /// sind. Ohne eine einzige bleibt auch die Überschrift weg.
  List<Widget> _hoehepunkte(BuildContext context, AppTexte t, _Inhalt inhalt) {
    final h = inhalt.hoehepunkte;
    final sprache = Localizations.localeOf(context).toString();
    final zahl = NumberFormat.decimalPattern(sprache);
    final karten = <Widget>[
      if (h.staerksterTag case final tag?)
        _hoehepunkt(
          context,
          schluessel: 'tag',
          symbol: Icons.local_fire_department_outlined,
          titel: t.hoehepunktStaerksterTag,
          hinweis: t.hoehepunktTagZeigen,
          gross: DateFormat.yMMMMEEEEd(sprache).format(tag.tag),
          klein: t.jahresrueckblickAufnahmen(tag.fotos + tag.videos),
          beiTippen: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => JahresrueckblickTagScreen(
                library: widget.library,
                tag: tag.tag,
                titel: DateFormat.yMMMMd(sprache).format(tag.tag),
              ),
            ),
          ),
        ),
      if (_erstbesuche(t, h.zumErstenMal, sprache) case (final g, final k))
        _hoehepunkt(
          context,
          schluessel: 'erstmals',
          symbol: Icons.explore_outlined,
          titel: t.hoehepunktZumErstenMal,
          gross: g,
          klein: k,
        ),
      if (h.vorjahr case final v?) _vorjahr(context, t, zahl, inhalt.zahlen, v),
      if (h.person case (:final person, :final anzahl)?)
        _hoehepunkt(
          context,
          schluessel: 'person',
          symbol: Icons.person_outline,
          titel: t.hoehepunktPerson,
          bild: Profilbild(
            datei: person.coverFaceCropPath == null
                ? null
                : widget.library.paths.absolute(person.coverFaceCropPath!),
            radius: 24,
          ),
          gross: person.name.isEmpty ? '—' : person.name,
          klein: t.jahresrueckblickAufnahmen(anzahl),
          beiTippen: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  PersonDetailScreen(library: widget.library, person: person),
            ),
          ),
        ),
      if (h.reise case (:final reise, :final tage)?)
        _hoehepunkt(
          context,
          schluessel: 'reise',
          symbol: Icons.luggage_outlined,
          titel: t.hoehepunktReise,
          gross: reise.name,
          klein: [
            t.jahresendeTage(tage),
            _zeitraum(context, reise.von, reise.bis),
          ].join(' · '),
          beiTippen: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  ReiseDetailScreen(library: widget.library, reise: reise),
            ),
          ),
        ),
    ];
    if (karten.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpacing.lg),
      _ueberschrift(context, t.jahresrueckblickHoehepunkte),
      Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: karten),
    ];
  }

  /// „Zum ersten Mal in …“: die neuen Länder in ihrem Namen für diese
  /// Sprache, darunter die neuen Orte – ohne die, deren Land ohnehin neu
  /// ist. Gibt es keine neuen Länder, stehen die Orte oben.
  (String, String?)? _erstbesuche(AppTexte t, Erstbesuche? e, String sprache) {
    if (e == null) return null;
    final laender = [for (final l in e.laender) landAnzeige(l.land, sprache)];
    final neueLaender = {for (final l in e.laender) l.land};
    final orte = [
      for (final o in e.orte)
        if (!neueLaender.contains(o.land)) o.ort,
    ];
    String liste(List<String> namen) => namen.length <= 4
        ? namen.join(', ')
        : t.hoehepunktWeitere(namen.take(3).join(', '), namen.length - 3);
    if (laender.isEmpty) {
      return orte.isEmpty ? null : (liste(orte), null);
    }
    return (
      liste(laender),
      orte.isEmpty ? null : t.hoehepunktErstmalsOrte(liste(orte)),
    );
  }

  /// Der Vergleich zum Vorjahr: was dazugekommen oder weggefallen ist,
  /// darunter die Zahlen von damals – beides nach der Regel des Kerns
  /// ([vorjahresunterschiede], [vorjahreszeile]; #695).
  Widget _vorjahr(
    BuildContext context,
    AppTexte t,
    NumberFormat zahl,
    Jahreszahlen z,
    Vorjahr v,
  ) {
    // Ein echtes Minuszeichen, nicht der Bindestrich.
    String unterschied(int d) => d > 0
        ? '+${zahl.format(d)}'
        : d < 0
        ? '\u2212${zahl.format(-d)}'
        : '±0';
    final werte = [
      for (final u in vorjahresunterschiede(z, v))
        (
          unterschied(u.anzahl),
          switch (u.art) {
            Jahreszahl.fotos => t.jahresrueckblickFotos,
            Jahreszahl.videos => t.jahresrueckblickVideos,
            Jahreszahl.tage => t.jahresrueckblickTage,
            Jahreszahl.laender => t.jahresrueckblickLaender,
          },
        ),
    ];
    final damals = zahlenzeileText(t, vorjahreszeile(v));
    return _hoehepunkt(
      context,
      schluessel: 'vorjahr',
      symbol: Icons.compare_arrows,
      titel: t.hoehepunktVorjahr(v.jahr),
      inhalt: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        children: [
          for (final (wert, beschriftung) in werte)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(wert, style: Theme.of(context).textTheme.titleLarge),
                Text(beschriftung, style: const TextStyle(fontSize: 12)),
              ],
            ),
        ],
      ),
      klein: t.hoehepunktVorjahrZahlen(v.jahr, damals),
    );
  }

  /// Eine Karte unter den Höhepunkten: Symbol und Überschrift, darunter
  /// [gross] (oder [inhalt]) und [klein]. Mit [beiTippen] führt sie
  /// weiter; [hinweis] sagt wohin, wo es die Karte nicht selbst sagt.
  Widget _hoehepunkt(
    BuildContext context, {
    required String schluessel,
    required IconData symbol,
    required String titel,
    String? gross,
    Widget? inhalt,
    String? klein,
    Widget? bild,
    String? hinweis,
    VoidCallback? beiTippen,
  }) {
    final thema = Theme.of(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (gross != null)
          Text(
            gross,
            style: thema.textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ?inhalt,
        if (klein != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(klein, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ],
    );
    Widget karte = Card(
      key: ValueKey(('hoehepunkt', schluessel)),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: beiTippen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(symbol, size: 18, color: thema.colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(titel, style: thema.textTheme.labelLarge),
                  ),
                  if (beiTippen != null)
                    const Icon(Icons.chevron_right, size: 18),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (bild == null)
                text
              else
                Row(
                  children: [
                    bild,
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: text),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    if (hinweis != null) karte = Tooltip(message: hinweis, child: karte);
    return SizedBox(width: 280, child: karte);
  }

  Widget _ueberschrift(BuildContext context, String text, {Widget? aktion}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
            ?aktion,
          ],
        ),
      );

  Widget _kennzahlen(BuildContext context, AppTexte t, Jahreszahlen z) {
    final sprache = Localizations.localeOf(context).toString();
    final monat = z.staerksterMonat;
    final werte = [
      (t.jahresrueckblickFotos, '${z.fotos}'),
      if (z.videos > 0) (t.jahresrueckblickVideos, '${z.videos}'),
      (t.jahresrueckblickTage, '${z.tage}'),
      if (z.laender.isNotEmpty)
        (t.jahresrueckblickLaender, '${z.laender.length}'),
      if (z.orte.isNotEmpty) (t.jahresrueckblickOrte, '${z.orte.length}'),
      if (monat != null)
        (
          t.jahresrueckblickStaerksterMonat,
          DateFormat.MMMM(sprache).format(DateTime(_jahr, monat)),
        ),
    ];
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final (beschriftung, wert) in werte)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(wert, style: Theme.of(context).textTheme.headlineSmall),
                  Text(beschriftung),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Zwölf Balken, einer je Monat – wann im Jahr fotografiert wurde.
  Widget _monate(BuildContext context, Jahreszahlen z) {
    final sprache = Localizations.localeOf(context).toString();
    final hoechster = z.jeMonat.reduce((a, b) => a > b ? a : b);
    final farbe = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var m = 0; m < 12; m++)
            Expanded(
              child: Tooltip(
                message: '${z.jeMonat[m]}',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: hoechster == 0
                          ? 0
                          : 80 * z.jeMonat[m] / hoechster,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: farbe,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat.MMM(sprache).format(DateTime(_jahr, m + 1)),
                      style: const TextStyle(fontSize: 11),
                      overflow: TextOverflow.clip,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _auswahl(BuildContext context, List<AssetData> auswahl) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final a in auswahl)
        SizedBox(
          width: 120,
          height: 120,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: AssetThumbnailTile(
              asset: Rasterzeile.aus(a),
              paths: widget.library.paths,
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => AssetViewerScreen(
                    assets: auswahl,
                    initialIndex: auswahl.indexOf(a),
                    paths: widget.library.paths,
                    db: widget.library.db,
                    library: widget.library,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _personen(
    BuildContext context,
    AppTexte t,
    List<({PersonData person, int anzahl})> personen,
  ) => Wrap(
    spacing: AppSpacing.md,
    runSpacing: AppSpacing.md,
    children: [
      for (final (:person, :anzahl) in personen)
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  PersonDetailScreen(library: widget.library, person: person),
            ),
          ),
          child: SizedBox(
            width: 88,
            child: Column(
              children: [
                Profilbild(
                  datei: person.coverFaceCropPath == null
                      ? null
                      : widget.library.paths.absolute(
                          person.coverFaceCropPath!,
                        ),
                  radius: 32,
                ),
                const SizedBox(height: 4),
                Text(
                  person.name.isEmpty ? '—' : person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  t.jahresrueckblickAufnahmen(anzahl),
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  String _zeitraum(BuildContext context, DateTime von, DateTime bis) {
    final f = DateFormat.yMMMd(Localizations.localeOf(context).toString());
    return '${f.format(von)} – ${f.format(bis)}';
  }
}

/// Die Aufnahmen des Tages mit den meisten (#686) – genau die, die die
/// Karte zählt ([aufnahmenDesTages], #692).
///
/// Vorher ging hier die Suche mit diesem Tag als Zeitraum auf. Die nimmt
/// jede Datierung, die den Tag überlappt, und geratene Daten: Fotos, die
/// nur auf „1985“ oder „Juli“ datiert sind, standen dann an jedem Tag
/// dieses Zeitraums, und die Liste war viel länger als die Zahl.
class JahresrueckblickTagScreen extends StatefulWidget {
  final LibraryState library;
  final DateTime tag;
  final String titel;

  const JahresrueckblickTagScreen({
    super.key,
    required this.library,
    required this.tag,
    required this.titel,
  });

  @override
  State<JahresrueckblickTagScreen> createState() =>
      _JahresrueckblickTagScreenState();
}

class _JahresrueckblickTagScreenState extends State<JahresrueckblickTagScreen> {
  late final Future<List<AssetData>> _aufnahmen = aufnahmenDesTages(
    widget.library.db,
    widget.tag,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.titel)),
    body: FutureBuilder<List<AssetData>>(
      future: _aufnahmen,
      builder: (context, schnappschuss) {
        final aufnahmen = schnappschuss.data;
        if (aufnahmen == null) {
          return schnappschuss.hasError
              ? Center(child: Text(teilenTexte(context).erinnerungenLadeFehler))
              : const Center(child: CircularProgressIndicator());
        }
        return MonthGroupedAssetGrid(
          assets: [for (final a in aufnahmen) Rasterzeile.aus(a)],
          paths: widget.library.paths,
          // Ein Tag braucht keine Monatsüberschrift; der Titel nennt ihn.
          gliedern: false,
          onTap: (z) => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute(
              builder: (_) => AssetViewerScreen(
                assets: aufnahmen,
                initialIndex: aufnahmen.indexWhere((a) => a.id == z.id),
                paths: widget.library.paths,
                db: widget.library.db,
                library: widget.library,
              ),
            ),
          ),
        );
      },
    ),
  );
}
