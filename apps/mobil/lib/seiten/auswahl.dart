import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/collage.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:uuid/uuid.dart';

import '../bilder.dart';
import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'als_jpeg.dart';
import 'angaben.dart' show kiBeschreibung;
import 'diashow.dart';
import 'loeschen.dart';
import 'markieren.dart';
import 'originale.dart';
import 'ort_waehlen.dart';
import 'varianten.dart';
import 'vergleich.dart';
import 'freigaben.dart';
import 'gastansicht.dart';
import 'weitergabe.dart';

/// Das Blatt unter einem Raster, sobald etwas ausgewählt ist (Issue
/// #128), aufgebaut wie in Immich: oben wie viele, darunter die Aktionen
/// – Favorit, Teilen, aufs Telefon, Papierkorb – und ein Streifen mit den
/// Alben, in die ein Tipp die Auswahl legt. Jede Aktion ist ein Befehl aus
/// dem Kern, also auch am Rechner und auf dem Server sichtbar.
class Auswahlleiste extends StatefulWidget {
  /// Wo „Aufs Gerät“ ablegt – in Tests eine Attrappe.
  @visibleForTesting
  static Geraeteablage ablage = const Geraeteablage();

  /// Wie geteilt wird – in Tests eine Attrappe. Derselbe Weg wie im
  /// Betrachter ([teileDateien]).
  @visibleForTesting
  static Future<void> Function(List<XFile> dateien, List<String> namen)
  get teilen => teileDateien;

  @visibleForTesting
  static set teilen(
    Future<void> Function(List<XFile> dateien, List<String> namen) wie,
  ) => teileDateien = wie;

  const Auswahlleiste({
    super.key,
    required this.sitzung,
    required this.zeilen,
    required this.aufheben,
    this.papierkorb = false,
    this.album,
  });

  final Sitzung sitzung;
  final List<Rasterzeile> zeilen;
  final VoidCallback aufheben;

  /// Das Album, in dem ausgewählt wird (#538): Dann lässt sich die Auswahl
  /// daraus nehmen und eine Aufnahme zum Titelbild machen.
  final AlbumData? album;

  /// Im Papierkorb: teilen und zurückholen, sonst nichts.
  final bool papierkorb;

  @override
  State<Auswahlleiste> createState() => _AuswahlleisteState();
}

class _AuswahlleisteState extends State<Auswahlleiste> {
  // Einmal je Blatt gelesen, nicht bei jedem Neubau – das Blatt baut sich
  // mit jeder gewählten Kachel neu.
  late final Future<List<AlbumData>> _alben = _db.alleAlben();
  final _titelbilder = <String, Future<AssetData?>>{};

  /// Ob das Gerät eine Sperre hat – ohne sie ist die Gastansicht grau
  /// (#696); `null`, solange unbekannt.
  bool? _gastGeht;

  @override
  void initState() {
    super.initState();
    unawaited(
      gastschloss(sitzung).verfuegbar().then((v) {
        if (mounted) setState(() => _gastGeht = v);
      }),
    );
  }

  Sitzung get sitzung => widget.sitzung;
  List<Rasterzeile> get zeilen => widget.zeilen;
  void aufheben() => widget.aufheben();

  List<String> get _ids => [for (final z in zeilen) z.id];

  AppDatabase get _db => sitzung.db;

  Future<void> _favorit() async {
    // Sind schon alle Favoriten, nimmt der Tipp es allen wieder weg.
    final alle = zeilen.every((z) => z.isFavorite);
    await _db.fuehreAus(FavoritSetzen(_ids, !alle));
    aufheben();
  }

  /// Ins Archiv – oder heraus, wenn schon alles darin liegt (#304).
  Future<void> _archiv(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ids = _ids;
    final vorher = await _db.assetsByIds(ids);
    final alle = vorher.every((a) => a.isArchived);
    // „Rückgängig“ stellt nur zurück, was sich geändert hat: In einer
    // gemischten Auswahl blieben die schon archivierten sonst nicht im
    // Archiv.
    final geaendert = [
      for (final a in vorher)
        if (a.isArchived == alle) a.id,
    ];
    await _db.fuehreAus(ArchivSetzen(ids, !alle));
    aufheben();
    bote.showSnackBar(
      SnackBar(
        content: Text(
          alle
              ? t.auswahlAusArchiv(ids.length)
              : t.auswahlArchiviert(ids.length),
        ),
        // Mit einer Aktion bliebe sie sonst stehen, bis jemand tippt, und
        // hielte jede spätere Meldung zurück.
        persist: false,
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () => _db.fuehreAus(ArchivSetzen(geaendert, alle)),
        ),
      ),
    );
  }

  /// Aus dem Album nehmen – in einem Befehl für alle (#538); die
  /// Aufnahmen bleiben in der Bibliothek.
  Future<void> _ausAlbum(BuildContext context, AlbumData album) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ids = _ids;
    await _db.fuehreAus(AusAlbumNehmen(album.id, ids));
    aufheben();
    bote.showSnackBar(
      SnackBar(
        content: Text(t.auswahlAusAlbumFertig(ids.length, album.name)),
        persist: false,
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () => _db.fuehreAus(AlbumFuellen(album.id, ids)),
        ),
      ),
    );
  }

  Future<void> _titelbild(BuildContext context, AlbumData album) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    await _db.fuehreAus(AlbumTitelbildSetzen(album.id, zeilen.single.id));
    aufheben();
    bote.showSnackBar(
      SnackBar(content: Text(t.auswahlTitelbildFertig(album.name))),
    );
  }

  Future<void> _farbe(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ids = _ids;
    final wahl = await frageFarbmarke(context, ids.length);
    if (wahl == null) return;
    final vorher = await _db.markierungen(ids);
    await _db.fuehreAus(FarbmarkeSetzen(ids, wahl.isEmpty ? null : wahl));
    aufheben();
    bote.showSnackBar(
      SnackBar(
        content: Text(t.auswahlFarbeFertig(ids.length)),
        persist: false,
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () => _db.fuehreAus(MarkierungenSetzen(vorher)),
        ),
      ),
    );
  }

  /// Die automatische Beschreibung als eigene, wo noch keine steht (#541);
  /// vorhandene eigene Texte bleiben. Gleiche Texte in einem Befehl.
  Future<void> _kiBeschreibungen(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final je = <String, List<String>>{};
    for (final a in await _db.assetsByIds(_ids)) {
      if ((a.description ?? '').trim().isNotEmpty) continue;
      if (kiBeschreibung(a, sprache) case final k?) (je[k] ??= []).add(a.id);
    }
    if (je.isEmpty) {
      bote.showSnackBar(SnackBar(content: Text(t.auswahlKiBeschreibungKeine)));
      return;
    }
    for (final MapEntry(key: text, value: ids) in je.entries) {
      await _db.fuehreAus(BeschreibungSetzen(ids, text));
    }
    final alle = [for (final l in je.values) ...l];
    aufheben();
    bote.showSnackBar(
      SnackBar(
        content: Text(t.auswahlKiBeschreibungFertig(alle.length)),
        persist: false,
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () => _db.fuehreAus(BeschreibungSetzen(alle, '')),
        ),
      ),
    );
  }

  Future<void> _ort(BuildContext context) async {
    if (await ortWaehlen(context, sitzung, _ids)) aufheben();
  }

  Future<void> _teile(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    // Was in einer Privatzone liegt, geht ohne Ort hinaus (#542) – das
    // Blatt sagt es vorher.
    final weitergabe = Weitergabe(sitzung);
    final privat = await weitergabe.zaehle(_ids);
    if (!context.mounted) return;
    // Original oder als JPEG – wie „Herunterladen“ im Browser (#210).
    final art = await frageTeilart(
      context,
      mitFotos: zeilen.any((z) => z.type != 'VIDEO'),
      mitVideos: zeilen.any((z) => z.type == 'VIDEO'),
      privatzone: privat > 0,
    );
    if (art == null) return;
    if (!art.original) {
      bote.showSnackBar(SnackBar(content: Text(t.teilenWandelt)));
      try {
        await teileAlsJpeg(sitzung, [
          for (final z in zeilen)
            (id: z.id, name: z.originalFileName, video: z.type == 'VIDEO'),
        ], art.kante);
        bote.hideCurrentSnackBar();
        unawaited(sitzung.merkeGeteilt([for (final z in zeilen) z.id]));
        aufheben();
      } catch (_) {
        bote
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(t.betrachterNichtGeladen)));
      }
      return;
    }
    // Mit Fortschritt und Abbrechen; was nicht lädt, fehlt nur selbst
    // (#540). „Bisherige teilen“ teilt, was schon da ist. Aus einer
    // Privatzone ohne Ort, Videos von dort bleiben liegen (#542).
    if (!context.mounted) return;
    final l = await ladeOriginale(
      context,
      sitzung,
      zeilen,
      bisherige: t.originaleBisherigeTeilen,
      weitergabe: weitergabe,
    );
    if (l == null) return;
    final hinweis = [
      if (l.geladen.isEmpty && l.ausgelassen == 0)
        t.betrachterNichtGeladen
      else if (l.geladen.isNotEmpty &&
          l.geladen.length + l.ausgelassen < zeilen.length)
        t.originaleNurTeils(l.geladen.length, zeilen.length),
      if (l.ausgelassen > 0) t.teilenPrivatzoneAusgelassen(l.ausgelassen),
    ];
    if (hinweis.isNotEmpty) {
      bote.showSnackBar(SnackBar(content: Text(hinweis.join(' '))));
    }
    if (l.geladen.isEmpty) return;
    try {
      await teileDateien(
        [for (final (_, f, _) in l.geladen) XFile(f.path)],
        [for (final (_, _, name) in l.geladen) name],
      );
      unawaited(
        sitzung.merkeGeteilt([for (final (z, _, _) in l.geladen) z.id]),
      );
      aufheben();
    } on Object catch (f) {
      debugPrint('Teilen: $f');
      bote.showSnackBar(SnackBar(content: Text(t.betrachterNichtGeladen)));
    }
  }

  /// In [album] legen – oder, ohne Album, erst eines anlegen.
  Future<void> _insAlbum(BuildContext context, AlbumData? album) async {
    final t = AppTexte.of(context);
    final String albumId;
    final String name;
    if (album != null) {
      albumId = album.id;
      name = album.name;
    } else {
      final neu = await showDialog<String>(
        context: context,
        builder: (_) => const _AlbumNameDialog(),
      );
      if (neu == null) return;
      albumId = const Uuid().v4();
      name = neu;
      await _db.fuehreAus(AlbumAnlegen(albumId, name, DateTime.now()));
    }
    await _db.fuehreAus(AlbumFuellen(albumId, _ids));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t.auswahlImAlbum(zeilen.length, name))),
    );
    aufheben();
  }

  /// In die Fotomediathek des Telefons (#540): mit Fortschritt und
  /// Abbrechen, jedes Foto gleich nach dem Laden – was schon dort liegt
  /// (von hier gesichert oder schon einmal „Aufs Gerät“), nicht noch
  /// einmal. Vorher legte ein zweiter Versuch nach einem Fehler die ersten
  /// doppelt an.
  ///
  /// Immer die Originale, auch aus einer Privatzone (#542): Die
  /// Fotomediathek ist die eigene Ablage des Nutzers, kein Weitergeben –
  /// dorthin sichert das Telefon ohnehin, und von dort kommen die Fotos.
  Future<void> _aufsTelefon(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ablage = Auswahlleiste.ablage;
    if (!await ablage.zugriff()) {
      bote.showSnackBar(SnackBar(content: Text(t.auswahlKeinZugriff)));
      return;
    }
    final d = sitzung.sicherung;
    var schonDa = const <String>{};
    if (d != null) {
      try {
        schonDa = await d.loeschung(_db).schonDa(_ids);
      } on Object catch (f) {
        debugPrint('Schon auf dem Gerät: $f');
      }
    }
    final offen = [
      for (final z in zeilen)
        if (!schonDa.contains(z.id)) z,
    ];
    if (!context.mounted) return;
    // Was geladen war, aber nicht in die Fotomediathek ging (#729) – etwa
    // unter Android 7 bis 9 ohne Schreibrecht. Das hiess bisher „ließ sich
    // nicht laden“.
    var nichtAbgelegt = 0;
    final l = offen.isEmpty
        ? (
            geladen: const <(Rasterzeile, File, String)>[],
            fehlgeschlagen: 0,
            ausgelassen: 0,
          )
        : await ladeOriginale(
            context,
            sitzung,
            offen,
            jeDatei: (z, f) async {
              final bewegung = ablage.livePhotos
                  ? await _bewegungsteil(z)
                  : null;
              final ({String id, DateTime geaendert})? neu;
              try {
                neu = await ablage.speichere(
                  f,
                  z,
                  Geraeteangaben.fuer(z, bewegung: bewegung),
                );
              } on Object {
                nichtAbgelegt++;
                rethrow;
              }
              if (neu != null) d?.merkeAufsTelefon(neu.id, neu.geaendert, z.id);
            },
          );
    if (l == null) return; // abgebrochen; was gespeichert ist, bleibt
    final nichtGeladen = l.fehlgeschlagen - nichtAbgelegt;
    bote.showSnackBar(
      SnackBar(
        content: Text(
          [
            t.auswahlGespeichert(l.geladen.length),
            if (schonDa.isNotEmpty) t.auswahlSchonAufDemGeraet(schonDa.length),
            if (nichtGeladen > 0) t.originaleFehlgeschlagen(nichtGeladen),
            if (nichtAbgelegt > 0) t.auswahlNichtAbgelegt(nichtAbgelegt),
          ].join(' '),
        ),
      ),
    );
    if (l.fehlgeschlagen == 0) aufheben();
  }

  /// Die Gastansicht mit genau dieser Auswahl (#696), in der Reihenfolge
  /// des Rasters. Ohne Gerätesperre sagt sie, warum nicht.
  Future<void> _gast(BuildContext context) =>
      starteGastansicht(context, sitzung, [...zeilen], beimStart: aufheben);

  /// Das Video zu einem Live Photo (#706), sonst `null`. Lässt es sich
  /// nicht laden, scheitert die Aufnahme – ein zweiter Versuch bringt sie
  /// dann samt Bewegung, statt sie jetzt still als Standbild abzulegen.
  Future<File?> _bewegungsteil(Rasterzeile z) async {
    final partner = z.linkedAssetId;
    if (z.type == 'VIDEO' || partner == null) return null;
    final v = await _db.assetById(partner);
    if (v == null || v.type != 'VIDEO' || v.isTrashed || v.isLocked) {
      return null;
    }
    return sitzung.paths.bereit(v.relativePath);
  }

  Future<void> _papierkorb(BuildContext context) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ids = _ids;
    // Was davon auch in Apple Fotos / der Galerie liegt, darf dort mit
    // gehen (#205).
    final telefon = await aufDemTelefon(widget.sitzung, ids);
    if (!context.mounted) return;
    final auchTelefon = await fragePapierkorb(
      context,
      sitzung: widget.sitzung,
      titel: t.auswahlPapierkorbTitel(zeilen.length),
      text: t.auswahlPapierkorbText,
      knopf: t.betrachterPapierkorb,
      telefon: telefon,
    );
    if (auchTelefon == null) return;
    await _db.fuehreAus(InDenPapierkorb(ids));
    aufheben();
    if (telefon != null && auchTelefon) {
      await loescheVomTelefon(bote, t, widget.sitzung, telefon);
    }
  }

  Future<void> _zurueckholen() async {
    await _db.fuehreAus(AusDemPapierkorb(_ids));
    aufheben();
  }

  /// Die Collage-Seite (#301), die ältesten Fotos zuerst.
  Future<void> _collage(BuildContext context) async {
    final v = sitzung.abgleich?.verbindung;
    if (v == null) return;
    final bote = ScaffoldMessenger.of(context);
    final text = teilenTexte(context).collageGespeichert;
    final reihe = [...widget.zeilen]
      ..sort((a, b) => a.fileCreatedAt.compareTo(b.fileCreatedAt));
    final gespeichert = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => Collageseite(
          ids: [for (final z in reihe) z.id],
          zeichne: collageAmServer(v),
          speichere: (wahl) async {
            await collageAmServerSpeichern(v, wahl);
            // Gespeichert ist sie damit. Scheitert nur das Abgleichen
            // danach (anderes Schema, Netz gerade weg), darf die Seite das
            // nicht als Fehler zeigen (#454): „Speichern“ würde wieder
            // frei, und jeder weitere Tipp legte eine weitere Collage an.
            // Die Schleife des Abgleichs holt sie nach.
            try {
              await sitzung.gleicheAb();
            } on Object catch (f) {
              debugPrint('Abgleich nach der Collage: $f');
            }
          },
          miniatur: (id) => FernBild(
            v,
            'api/v1/aufnahmen/${Uri.encodeComponent(id)}/miniatur',
          ),
        ),
      ),
    );
    if (gespeichert ?? false) {
      aufheben();
      bote.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _endgueltig(BuildContext context) async {
    final ids = _ids;
    if (await frageEndgueltig(context, ids.length) != true) return;
    if (!context.mounted) return;
    if (await loescheEndgueltig(context, widget.sitzung, ids)) aufheben();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final alleFavorit = zeilen.every((z) => z.isFavorite);
    final papierkorb = widget.papierkorb;
    return Material(
      elevation: 12,
      color: farben.surfaceContainerHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: farben.onSurfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(
              children: [
                IconButton(
                  tooltip: t.auswahlAufheben,
                  icon: const Icon(Icons.close),
                  onPressed: aufheben,
                ),
                Text(
                  t.auswahlAnzahl(zeilen.length),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            if (papierkorb)
              Row(
                children: [
                  _Aktion(
                    icon: Icons.share_outlined,
                    text: t.auswahlTeilen,
                    onPressed: () => _teile(context),
                  ),
                  _Aktion(
                    icon: Icons.restore_from_trash_outlined,
                    text: t.auswahlZurueckholen,
                    onPressed: _zurueckholen,
                  ),
                  _Aktion(
                    icon: Icons.delete_forever_outlined,
                    text: t.bibEndgueltig,
                    onPressed: () => _endgueltig(context),
                  ),
                ],
              ),
            if (!papierkorb) ...[
              _Aktionsreihe(
                children: [
                  _Aktion(
                    icon: Icons.share_outlined,
                    text: t.auswahlTeilen,
                    onPressed: () => _teile(context),
                  ),
                  // Vergleichen für genau zwei – wie am Rechner (Issue #197).
                  if (zeilen.length == 2)
                    _Aktion(
                      icon: Icons.compare_outlined,
                      text: t.auswahlVergleichen,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Vergleich(
                            sitzung: widget.sitzung,
                            links: zeilen[0],
                            rechts: zeilen[1],
                          ),
                        ),
                      ),
                    ),
                  // Fassungen derselben Aufnahme stapeln – wie am Rechner
                  // und im Browser (#219).
                  if (zeilen.length >= 2)
                    _Aktion(
                      icon: Icons.burst_mode_outlined,
                      text: t.variantenBilden,
                      onPressed: () async {
                        if (await variantenBilden(context, sitzung, zeilen)) {
                          aufheben();
                        }
                      },
                    ),
                  // Zwei bis neun Fotos als ein neues (#301) – gezeichnet
                  // am Server.
                  if (zeilen.length >= collageMindestens &&
                      zeilen.length <= collageHoechstens &&
                      zeilen.every((z) => z.type == 'IMAGE') &&
                      sitzung.abgleich?.verbindung != null)
                    _Aktion(
                      icon: Icons.dashboard_customize_outlined,
                      text: teilenTexte(context).collage,
                      onPressed: () => _collage(context),
                    ),
                  _Aktion(
                    icon: Icons.slideshow_outlined,
                    text: t.diashow,
                    onPressed: () =>
                        zeigeDiashow(context, widget.sitzung, zeilen),
                  ),
                  _Aktion(
                    icon: Icons.link_rounded,
                    text: t.auswahlLink,
                    onPressed: () => alsLinkTeilen(
                      context,
                      widget.sitzung.abgleich?.verbindung,
                      ids: [for (final z in zeilen) z.id],
                      titel: t.linkAnzahl(zeilen.length),
                    ),
                  ),
                  _Aktion(
                    icon: alleFavorit ? Icons.favorite : Icons.favorite_border,
                    text: t.auswahlFavorit,
                    onPressed: _favorit,
                  ),
                  _Aktion(
                    icon: Icons.archive_outlined,
                    text: t.auswahlArchiv,
                    onPressed: () => _archiv(context),
                  ),
                  _Aktion(
                    icon: Icons.place_outlined,
                    text: t.auswahlOrt,
                    onPressed: () => _ort(context),
                  ),
                  _Aktion(
                    icon: Icons.sell_outlined,
                    text: t.auswahlSchlagwort,
                    onPressed: () =>
                        schlagwoerterDerAuswahl(context, _db, _ids),
                  ),
                  _Aktion(
                    icon: Icons.palette_outlined,
                    text: t.auswahlFarbe,
                    onPressed: () => _farbe(context),
                  ),
                  _Aktion(
                    icon: Icons.notes_outlined,
                    text: t.auswahlKiBeschreibung,
                    onPressed: () => _kiBeschreibungen(context),
                  ),
                  if (widget.album case final album?) ...[
                    if (zeilen.length == 1)
                      _Aktion(
                        icon: Icons.wallpaper_outlined,
                        text: t.auswahlTitelbild,
                        onPressed: () => _titelbild(context, album),
                      ),
                    _Aktion(
                      icon: Icons.remove_circle_outline,
                      text: t.auswahlAusAlbum,
                      onPressed: () => _ausAlbum(context, album),
                    ),
                  ],
                  _Aktion(
                    icon: Icons.download_outlined,
                    text: t.auswahlHerunterladen,
                    onPressed: () => _aufsTelefon(context),
                  ),
                  _Aktion(
                    icon: Icons.delete_outline,
                    text: t.auswahlPapierkorb,
                    onPressed: () => _papierkorb(context),
                  ),
                  // Nur diese zeigen, Verlassen mit der Gerätesperre (#696).
                  _Aktion(
                    icon: Icons.co_present_outlined,
                    text: t.auswahlGast,
                    ausgegraut: _gastGeht == false,
                    onPressed: () => _gast(context),
                  ),
                ],
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    t.auswahlAlbumTitel,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
              SizedBox(
                height: 100,
                child: FutureBuilder<List<AlbumData>>(
                  future: _alben,
                  builder: (context, snap) => ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _Albumkachel(
                        text: t.auswahlAlbumNeu,
                        onTap: () => _insAlbum(context, null),
                        bild: ColoredBox(
                          color: farben.surfaceContainerHighest,
                          child: Icon(Icons.add, color: farben.primary),
                        ),
                      ),
                      for (final a in snap.data ?? const <AlbumData>[])
                        _Albumkachel(
                          text: a.name,
                          onTap: () => _insAlbum(context, a),
                          bild: FutureBuilder<AssetData?>(
                            future: _titelbilder.putIfAbsent(
                              a.id,
                              () => _db.albumTitelbild(a),
                            ),
                            builder: (context, bild) => Miniatur(
                              paths: sitzung.paths,
                              relativ: bild.data?.thumbnailRelativePath,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

/// Ein Album im Streifen des Auswahlblatts: Titelbild und Name.
class _Albumkachel extends StatelessWidget {
  const _Albumkachel({
    required this.text,
    required this.onTap,
    required this.bild,
  });

  final String text;
  final VoidCallback onTap;
  final Widget bild;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox.square(dimension: 72, child: bild),
            ),
            const SizedBox(height: 4),
            Text(
              text,
              style: Theme.of(context).textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Ein Knopf der Leiste: Symbol über kurzem Text, gleich breit wie die
/// anderen.
/// Die Aktionen nebeneinander; passen sie nicht in die Breite, lässt sich
/// die Reihe zur Seite schieben, statt die Beschriftungen abzuschneiden.
class _Aktionsreihe extends StatelessWidget {
  const _Aktionsreihe({required this.children});

  final List<_Aktion> children;

  static const _mindestens = 72.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final passt = c.maxWidth / children.length >= _mindestens;
      if (passt) return Row(children: children);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final a in children)
              SizedBox(width: _mindestens, child: a.inhalt(context)),
          ],
        ),
      );
    },
  );
}

class _Aktion extends StatelessWidget {
  const _Aktion({
    required this.icon,
    required this.text,
    required this.onPressed,
    this.ausgegraut = false,
  });

  final IconData icon;
  final String text;
  final VoidCallback onPressed;

  /// Grau, aber antippbar – der Tipp sagt dann, warum es nicht geht.
  final bool ausgegraut;

  Widget inhalt(BuildContext context) {
    final grau = ausgegraut ? Theme.of(context).disabledColor : null;
    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: grau),
            const SizedBox(height: 2),
            Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: grau),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Expanded(child: inhalt(context));
}

/// Fragt nach dem Namen eines neuen Albums. Der Controller gehört dem
/// Dialog – freigegeben erst, wenn der Dialog ganz verschwunden ist.
class _AlbumNameDialog extends StatefulWidget {
  const _AlbumNameDialog();

  @override
  State<_AlbumNameDialog> createState() => _AlbumNameDialogState();
}

class _AlbumNameDialogState extends State<_AlbumNameDialog> {
  final _feld = TextEditingController();

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  void _fertig() {
    final name = _feld.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.auswahlAlbumNeu),
      content: TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _feld,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: t.auswahlAlbumName),
        onSubmitted: (_) => _fertig(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.abbrechen),
        ),
        FilledButton(onPressed: _fertig, child: Text(t.auswahlAlbumAnlegen)),
      ],
    );
  }
}

/// Was „Aufs Gerät“ zu einer Aufnahme mitgibt (#706): den Bewegungsteil
/// eines Live Photos, das Datum, unter dem Photo Vault sie zeigt, und
/// ihren Ort.
///
/// **Warum.** Vorher ging nur die Hauptdatei hinüber. Live Photos kamen
/// als Standbild an, und was in Photo Vault gesetzt ist – Aufnahmezeit,
/// Datierung, Ort –, steht nur in der Datenbank: Ein Scan ohne EXIF stand
/// in der Fotos-App beim heutigen Tag und ohne Ort.
@immutable
class Geraeteangaben {
  const Geraeteangaben({this.bewegung, this.aufgenommen, this.ort});

  /// Aus der Zeile [z]: das angezeigte Datum (bei einer Datierung ihr
  /// erster Tag, mittags – dann rutscht es in keiner Zeitzone auf den Tag
  /// davor) und der Ort, sofern einer hinterlegt und die Aufnahme nicht
  /// gesperrt ist.
  factory Geraeteangaben.fuer(Rasterzeile z, {File? bewegung}) {
    final d = z.fileCreatedAt;
    final lat = z.latitude, lon = z.longitude;
    return Geraeteangaben(
      bewegung: bewegung,
      aufgenommen: z.datierung == null
          ? d
          : DateTime(d.year, d.month, d.day, 12),
      ort: !z.isLocked && z.verortet && lat != null && lon != null
          ? (breite: lat, laenge: lon)
          : null,
    );
  }

  /// Das Video eines Live Photos; `null` für alles andere und unter
  /// Android, das keine Live Photos kennt.
  final File? bewegung;

  /// Das Aufnahmedatum für die Fotomediathek.
  final DateTime? aufgenommen;

  final ({double breite, double laenge})? ort;
}

/// Die Fotomediathek des Telefons für „Aufs Gerät“.
class Geraeteablage {
  const Geraeteablage();

  /// Ort und Datum nach dem Ablegen setzen – nur iOS, siehe
  /// `ios/Runner/Geraeteablage.swift`.
  static const _kanal = MethodChannel('de.dasevo.photovault/geraeteablage');

  /// Ob die App dort ablegen darf; fragt, wenn nötig.
  Future<bool> zugriff() async =>
      (await PhotoManager.requestPermissionExtend()).hasAccess;

  /// Ob ein Live Photo samt Bewegungsteil ankommt – nur die Fotomediathek
  /// von iOS kennt sie. Sonst lohnt es nicht, das Video zu laden.
  bool get livePhotos => Platform.isIOS;

  /// Legt [f] als Aufnahme [z] ab, mit den [angaben]; gibt die Kennung
  /// dort und ihren Zeitpunkt der letzten Änderung zurück.
  ///
  /// Scheitert nur das Setzen von Ort oder Datum, liegt die Aufnahme
  /// trotzdem dort und zählt als abgelegt: Ein zweiter Versuch legte sie
  /// sonst doppelt an.
  Future<({String id, DateTime geaendert})?> speichere(
    File f,
    Rasterzeile z,
    Geraeteangaben angaben,
  ) async {
    final video = z.type == 'VIDEO';
    final ort = angaben.ort;
    final datum = angaben.aufgenommen;
    if (!Platform.isIOS) {
      // Android nimmt Ort und Datum (DATE_TAKEN) beim Ablegen an.
      final e = video
          ? await PhotoManager.editor.saveVideo(
              f,
              title: z.originalFileName,
              creationDate: datum,
              latitude: ort?.breite,
              longitude: ort?.laenge,
            )
          : await PhotoManager.editor.saveImageWithPath(
              f.path,
              title: z.originalFileName,
              creationDate: datum,
              latitude: ort?.breite,
              longitude: ort?.laenge,
            );
      return (id: e.id, geaendert: e.modifiedDateTime);
    }
    // Unter iOS nimmt photo_manager keinen Ort an (es bindet CoreLocation
    // nicht mehr ein) und beim Live Photo auch kein Datum: das setzt der
    // Kanal danach.
    AssetEntity? e;
    var datumOffen = false;
    final bewegung = angaben.bewegung;
    if (bewegung != null && !video) {
      try {
        e = await PhotoManager.editor.darwin.saveLivePhoto(
          imageFile: f,
          videoFile: bewegung,
          title: p.basenameWithoutExtension(z.originalFileName),
        );
        datumOffen = true;
      } on Object catch (x) {
        // Bild und Video gehören für iOS nicht zusammen (die Kennung in
        // beiden fehlt oder weicht ab): dann als Standbild.
        debugPrint('Live Photo ${z.id}: $x');
      }
    }
    var abgelegt = e ??= video
        ? await PhotoManager.editor.saveVideo(
            f,
            title: z.originalFileName,
            creationDate: datum,
          )
        : await PhotoManager.editor.saveImageWithPath(
            f.path,
            title: z.originalFileName,
            creationDate: datum,
          );
    if (ort != null || (datumOffen && datum != null)) {
      try {
        await _kanal.invokeMethod<void>('ergaenze', {
          'kennung': abgelegt.id,
          if (datumOffen && datum != null)
            'datum': datum.millisecondsSinceEpoch,
          if (ort != null) 'breite': ort.breite,
          if (ort != null) 'laenge': ort.laenge,
        });
        // Die Änderung zählt in der Fotomediathek als Bearbeitung; mit dem
        // alten Stand hielte die Sicherung das Foto für geändert.
        abgelegt = await AssetEntity.fromId(abgelegt.id) ?? abgelegt;
      } on Object catch (x) {
        debugPrint('Ort und Datum ${z.id}: $x');
      }
    }
    return (id: abgelegt.id, geaendert: abgelegt.modifiedDateTime);
  }
}
