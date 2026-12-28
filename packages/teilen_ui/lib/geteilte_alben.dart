import 'beschriftungen.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/verbindung.dart';
import 'package:path/path.dart' as p;

import 'aktivitaet.dart';
import 'familiengruppen.dart';
import 'l10n/teilen_texte.dart';
import 'neuigkeiten.dart';
import 'regeln.dart';
import 'uebernehmen.dart';

export 'aktivitaet.dart';
export 'collage.dart';
export 'familiengruppen.dart';
export 'nachlass.dart';
export 'neuigkeiten.dart';
export 'regeln.dart';

// Alben zwischen Konten teilen (#105) – wie im Browser (web/app.js,
// zeigeGeteiltesAlbum und oeffneKontenDialog), für Telefon und Rechner
// dieselbe Oberfläche (#289).
//
// Ein Album, das ein anderes Konto teilt, liegt nicht in der Kopie dieses
// Telefons: Es gehört zur Bibliothek des Besitzers. Raster und Betrachter
// holen deshalb alles direkt vom Server. Miniaturen und Ansichten bleiben
// danach unter `geteilt/<Teilung>/` liegen (#291) – im Zwischenspeicher
// der Kopie, mit seiner Grenze; ist ein Album nicht mehr geteilt, geht
// sein Ordner beim nächsten Blick auf die Albenliste.

String _k(String s) => Uri.encodeComponent(s);

/// Was die Oberfläche zu einem Fehler sagt – nie die rohe Antwort des
/// Servers wie `{"fehler":"Gerade erst abgelehnt – später wieder."}` und
/// nie die Ausnahme selbst. Nennt der Server einen Grund, steht der da.
String teilenFehlertext(BuildContext context, Object fehler) {
  final t = teilenTexte(context);
  return switch (fehler) {
    KeineVerbindung() => t.geteiltOffline,
    Serverfehler() => grundAus(fehler) ?? t.fehlerAllgemein,
    _ => t.fehlerAllgemein,
  };
}

/// Die Texte dieses Pakets – ohne dass die App sie anmelden muss: in der
/// Sprache, die gerade gilt.
TeilenTexte teilenTexte(BuildContext context) =>
    Localizations.of<TeilenTexte>(context, TeilenTexte) ??
    lookupTeilenTexte(_sprache(Localizations.localeOf(context)));

Locale _sprache(Locale l) =>
    TeilenTexte.supportedLocales.any((s) => s.languageCode == l.languageCode)
    ? Locale(l.languageCode)
    : const Locale('de');

/// Spielt ein Video aus einem geteilten Album – jede App mit ihrem eigenen
/// Spieler (video_player am Telefon, media_kit am Rechner).
typedef Videobauer = Widget Function(BuildContext context, Fernvideo video);

/// Was ein Spieler für ein Video vom Server braucht.
class Fernvideo {
  const Fernvideo({
    required this.wiedergabe,
    required this.kopf,
    required this.fassung,
  });

  /// Das Video, wie der Betrachter es zeigt (gekürzt, sonst das Original).
  final Uri wiedergabe;

  /// Die Anmeldung für jeden Abruf.
  final Map<String, String> kopf;

  /// Spielt das Gerät [wiedergabe] nicht (HEVC), wartet dies auf die
  /// H.264-Fassung des Servers und gibt ihre Adresse – `null`, wenn sie
  /// sich nicht erzeugen lässt oder [abgebrochen] es sagt.
  final Future<Uri?> Function({bool Function()? abgebrochen}) fassung;
}

/// Was eine App für geteilte Alben mitbringt.
class Teilungszugang {
  const Teilungszugang({
    required this.verbindung,
    this.ablage,
    this.waehle,
    this.video,
    this.zeitleisteMischt = false,
    this.partnerGeaendert,
    this.nachBeitraegen,
  });

  final Serververbindung verbindung;

  /// Ob diese App Fotos eines Partners in ihre Zeitleiste mischt (#299) –
  /// das Telefon ja, der Rechner nicht. Danach heisst der Schalter.
  final bool zeitleisteMischt;

  /// Ein Partner wird in der Zeitleiste gezeigt oder nicht mehr – oder
  /// die Freigabe ist weg.
  final VoidCallback? partnerGeaendert;

  /// Wohin die Bilder kommen (`StoragePaths.geteiltDir`), oder `null`:
  /// dann nur in den Bildspeicher.
  final Directory? ablage;

  /// Wer die Dateien zum Beitragen wählt – die Fotomediathek am Telefon,
  /// der Dateidialog am Rechner. Ohne gibt es keinen Knopf dafür.
  final Future<List<Beitragsdatei>> Function(BuildContext context)? waehle;

  /// Läuft, wenn die gewählten Dateien hochgeladen sind (oder es nicht
  /// mehr versucht wird): Am Telefon räumt es die Kopien weg, die die
  /// Fotomediathek dafür bereitgestellt hat (#437).
  final Future<void> Function()? nachBeitraegen;

  /// Ohne zeigt ein Video nur ein Zeichen.
  final Videobauer? video;
}

/// Ein Bild vom Server über [verbindung], das nicht in der Bibliothek
/// liegt – mit [ablage] einmal geholt und danach von dort.
class FernBild extends ImageProvider<FernBild> {
  const FernBild(this.verbindung, this.pfad, {this.ablage});

  final Serververbindung verbindung;
  final String pfad;
  final File? ablage;

  @override
  Future<FernBild> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<FernBild>(this);

  @override
  ImageStreamCompleter loadImage(FernBild key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: _lade(key, decode),
        scale: 1,
        debugLabel: pfad,
      );

  Future<ui.Codec> _lade(FernBild key, ImageDecoderCallback decode) async {
    final a = ablage;
    try {
      if (a != null && await a.exists()) {
        // Die Zeit des Zugriffs entscheidet, was der Zwischenspeicher
        // zuerst räumt (siehe StoragePaths.bereit).
        unawaited(a.setLastModified(DateTime.now()).catchError((_) {}));
        return await decode(await ui.ImmutableBuffer.fromFilePath(a.path));
      }
      final r = await verbindung.anfrage('GET', pfad);
      if (r.statusCode != 200) throw Serverfehler(r.statusCode, '');
      if (a != null) {
        try {
          await a.parent.create(recursive: true);
          final teil = File('${a.path}.teil');
          await teil.writeAsBytes(r.bodyBytes, flush: true);
          await teil.rename(a.path);
        } on FileSystemException {
          // Kein Platz oder gerade geräumt: Das Bild zeigt sich trotzdem.
        }
      }
      return await decode(await ui.ImmutableBuffer.fromUint8List(r.bodyBytes));
    } catch (_) {
      // Offline: nicht im Bildspeicher behalten, der nächste Blick holt es.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FernBild &&
      other.pfad == pfad &&
      identical(other.verbindung, verbindung);

  @override
  int get hashCode => Object.hash(pfad, identityHashCode(verbindung));
}

/// Ein Album, das ein anderes Konto mit diesem teilt.
class GeteiltesAlbum {
  const GeteiltesAlbum({
    required this.id,
    required this.name,
    required this.besitzer,
    required this.beitragen,
    required this.anzahl,
    this.titelbild,
    this.titelstand,
    this.partner,
    this.inZeitleiste = false,
    this.eingeschraenkt = false,
    this.freiAb,
  });

  /// Die ganze Bibliothek eines anderen Kontos (#293) – im Raster und im
  /// Betrachter wie ein Album, nur zum Ansehen.
  factory GeteiltesAlbum.partner(Map<String, Object?> j) => GeteiltesAlbum(
    id: 'partner-${j['konto']}',
    name: '${j['name'] ?? ''}',
    besitzer: '${j['name'] ?? ''}',
    beitragen: false,
    anzahl: (j['anzahl'] as num?)?.toInt() ?? 0,
    titelbild: j['titelbild'] as String?,
    titelstand: j['titelstand'] as String?,
    partner: '${j['konto']}',
    inZeitleiste: j['inZeitleiste'] == true,
    eingeschraenkt: j['eingeschraenkt'] == true,
  );

  factory GeteiltesAlbum.aus(Map<String, Object?> j) => GeteiltesAlbum(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    besitzer: '${j['besitzer'] ?? ''}',
    beitragen: j['beitragen'] == true,
    anzahl: (j['anzahl'] as num?)?.toInt() ?? 0,
    titelbild: j['titelbild'] as String?,
    titelstand: j['titelstand'] as String?,
    freiAb: j['zeitkapsel'] == true
        ? DateTime.tryParse('${j['freiAb']}')?.toLocal()
        : null,
  );

  /// Die Kennung der Teilung, nicht die des Albums.
  final String id;
  final String name;
  final String besitzer;
  final bool beitragen;
  final int anzahl;
  final String? titelbild;
  final String? titelstand;

  /// Bei einer Partnerfreigabe das Konto, dessen Bibliothek es ist.
  final String? partner;

  /// Ob dieses Konto die Bibliothek in seiner Zeitleiste sehen will
  /// (#299), und ob der Besitzer nur einen Teil zeigt.
  final bool inZeitleiste;
  final bool eingeschraenkt;

  /// Eine noch verschlossene Zeitkapsel (#612): Sie geht an diesem Tag
  /// auf; bis dahin ist nichts darin zu sehen. `null`: offen.
  final DateTime? freiAb;

  String get _basis => partner == null
      ? 'api/v1/geteilt/${_k(id)}'
      : 'api/v1/partner/von/${_k(partner!)}';

  /// Wohin „In meine Bibliothek übernehmen“ geht (#700).
  String get uebernehmenPfad => '$_basis/uebernehmen';

  String datei(String aufnahme, String art, [String? stand]) =>
      '$_basis/aufnahmen/${_k(aufnahme)}/$art'
      '${stand == null ? '' : '?v=${_k(stand)}'}';

  /// Das Bild [art] von [aufnahme]; mit [ablage] unter
  /// `<ablage>/<Teilung>/` vorgehalten. [stand] steckt im Dateinamen: Eine
  /// neue Fassung beim Besitzer ist eine neue Datei.
  FernBild bild(
    Serververbindung verbindung,
    Directory? ablage,
    String aufnahme,
    String art, [
    String? stand,
  ]) => FernBild(
    verbindung,
    datei(aufnahme, art, stand),
    ablage: ablage == null
        ? null
        : File(
            p.join(
              ablage.path,
              _sicher(id),
              '${_sicher(aufnahme)}.$art${stand == null ? '' : '.${_sicher(stand)}'}',
            ),
          ),
  );

  static String _sicher(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
}

/// Eine Aufnahme darin – was die Liste des Servers über sie sagt.
class GeteilteAufnahme {
  const GeteilteAufnahme({
    required this.id,
    required this.video,
    required this.name,
    required this.aufgenommen,
    this.dauer,
    this.von,
    this.eigene = false,
    this.stand,
  });

  factory GeteilteAufnahme.aus(Map<String, Object?> j) => GeteilteAufnahme(
    id: '${j['id']}',
    video: j['art'] == 'video',
    name: '${j['name'] ?? ''}',
    aufgenommen:
        DateTime.tryParse('${j['aufgenommen']}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    dauer: (j['dauer'] as num?)?.toDouble(),
    von: j['von'] as String?,
    eigene: j['eigene'] == true,
    stand: j['stand'] as String?,
  );

  final String id;
  final bool video;
  final String name;
  final DateTime aufgenommen;
  final double? dauer;

  /// Wer sie beigetragen hat, wenn nicht der Besitzer.
  final String? von;

  /// Ob dieses Konto sie beigetragen hat – dann darf es sie wieder
  /// entfernen (#290).
  final bool eigene;
  final String? stand;
}

/// „Geteilt mit mir“ in der Albenliste: ein Abschnitt mit Überschrift,
/// oder nichts, solange nichts geteilt ist (oder der Server es nicht
/// kann, oder das Telefon offline ist).
class GeteilteAlben extends StatefulWidget {
  const GeteilteAlben({super.key, required this.zugang, required this.raster});

  /// `null` ohne Server.
  final Teilungszugang? zugang;
  final SliverGridDelegate raster;

  @override
  State<GeteilteAlben> createState() => _GeteilteAlbenState();
}

class _GeteilteAlbenState extends State<GeteilteAlben> {
  List<GeteiltesAlbum> _alben = const [];

  /// Wie viele Fotos je Ort neu sind (#721): `geteilt:<Teilung>` bzw.
  /// `partner:<Konto>`.
  Map<String, int> _neu = const {};

  @override
  void initState() {
    super.initState();
    neuigkeitenStand.addListener(_ladeNeu);
    _lade();
  }

  @override
  void dispose() {
    neuigkeitenStand.removeListener(_ladeNeu);
    super.dispose();
  }

  Future<void> _ladeNeu() async {
    final v = widget.zugang?.verbindung;
    if (v == null) return;
    try {
      final n = await holeNeuigkeiten(v);
      if (mounted) setState(() => _neu = n?.orte ?? const {});
    } on Object {
      // Ohne Marken – beim nächsten Blick.
    }
  }

  Future<void> _lade() async {
    final v = widget.zugang?.verbindung;
    if (v == null) return;
    try {
      final d = await v.hole('api/v1/geteilt');
      // Ganze Bibliotheken zuerst (#293); ein Server vor 3.55 kennt sie
      // nicht (404) – dann eben nur die Alben. Scheitert die Frage sonst
      // (Zeitlimit im Mobilfunk, ein 5xx, das Netz dazwischen weg), bleiben
      // die bekannten stehen (#454): Bis dahin galt das als „keine
      // Partner“, und das Aufräumen unten löschte die Bilder der
      // Partnerbibliothek – am Handy auch die der Partnerfotos in der
      // Zeitleiste, die danach alle neu geladen wurden.
      List<GeteiltesAlbum>? partner;
      try {
        final p = await v.hole('api/v1/partner');
        partner = [
          for (final x in (p['mitMir'] as List? ?? const []))
            GeteiltesAlbum.partner((x as Map).cast<String, Object?>()),
        ];
      } on Serverfehler catch (f) {
        if (f.status == 404) partner = const [];
      } on Object {
        // Unbekannt; siehe oben.
      }
      final liste = [
        ...(partner ??
            [
              for (final a in _alben)
                if (a.partner != null) a,
            ]),
        for (final x in (d['alben'] as List? ?? const []))
          GeteiltesAlbum.aus((x as Map).cast<String, Object?>()),
      ];
      if (mounted) setState(() => _alben = liste);
      unawaited(_ladeNeu());
      // Nur mit vollständiger Antwort: Sonst hiesse fehlend nicht „nicht
      // mehr geteilt“.
      if (partner != null) await _raeumeAuf(liste);
    } on KeineVerbindung {
      // Offline: Was geteilt ist, kommt beim nächsten Öffnen.
    } on Serverfehler {
      // Ein Server vor 3.53 kennt keine geteilten Alben.
    }
  }

  /// Was nicht mehr geteilt ist, hat auf diesem Telefon nichts mehr zu
  /// suchen: Es sind Bilder aus der Bibliothek eines anderen.
  Future<void> _raeumeAuf(List<GeteiltesAlbum> liste) async {
    final a = widget.zugang?.ablage;
    if (a == null || !await a.exists()) return;
    final noch = {for (final x in liste) GeteiltesAlbum._sicher(x.id)};
    await for (final e in a.list(followLinks: false)) {
      if (e is Directory && !noch.contains(p.basename(e.path))) {
        try {
          await e.delete(recursive: true);
        } on FileSystemException {
          // Beim nächsten Mal.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.zugang;
    if (z == null || _alben.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              teilenTexte(context).geteiltMitMir,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid.builder(
            gridDelegate: widget.raster,
            itemCount: _alben.length,
            itemBuilder: (context, i) => _GeteilteKachel(
              zugang: z,
              album: _alben[i],
              geaendert: _lade,
              neu:
                  _neu[_alben[i].partner == null
                      ? 'geteilt:${_alben[i].id}'
                      : 'partner:${_alben[i].partner}'] ??
                  0,
            ),
          ),
        ),
      ],
    );
  }
}

class _GeteilteKachel extends StatelessWidget {
  const _GeteilteKachel({
    required this.zugang,
    required this.album,
    required this.geaendert,
    this.neu = 0,
  });

  final Teilungszugang zugang;
  final GeteiltesAlbum album;
  final VoidCallback geaendert;

  /// Wie viele Fotos seit dem letzten Blick dazukamen (#721).
  final int neu;

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final farben = Theme.of(context).colorScheme;
    final titel = album.titelbild;
    final kapsel = album.freiAb;
    final tag = kapsel == null
        ? null
        : MaterialLocalizations.of(context).formatMediumDate(kapsel);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        if (tag != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(t.zeitkapselOeffnetAm(tag))));
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => album.partner == null
                ? GeteiltesAlbumSeite(zugang: zugang, album: album)
                : PartnerBibliothekSeite(zugang: zugang, bibliothek: album),
          ),
        );
        geaendert();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.expand(
                      child: tag != null
                          ? ColoredBox(
                              color: farben.surfaceContainerHighest,
                              child: Icon(
                                Icons.hourglass_top_outlined,
                                size: 40,
                                color: farben.onSurfaceVariant,
                              ),
                            )
                          : titel == null
                          ? ColoredBox(color: farben.surfaceContainerHighest)
                          : _FernMiniatur(
                              album.bild(
                                zugang.verbindung,
                                zugang.ablage,
                                titel,
                                'miniatur',
                                album.titelstand,
                              ),
                            ),
                    ),
                  ),
                ),
                if (neu > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Badge(
                      label: Text(t.neuesMarke(neu)),
                      backgroundColor: farben.primary,
                      textColor: farben.onPrimary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            album.partner == null
                ? album.name
                : t.partnerBibliothekVon(album.besitzer),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            tag != null
                ? t.zeitkapselVon(album.besitzer, tag)
                : album.partner == null
                ? t.geteiltVon(album.besitzer)
                : album.eingeschraenkt
                ? t.partnerEingeschraenkt
                : t.partnerGanzeBibliothek,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Eine Miniatur vom Server, auf ihre Grösse dekodiert.
class _FernMiniatur extends StatelessWidget {
  const _FernMiniatur(this.bild);

  final ImageProvider bild;

  @override
  Widget build(BuildContext context) {
    final flaeche = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final breite = (c.maxWidth * MediaQuery.devicePixelRatioOf(context))
            .ceil()
            .clamp(64, 1024);
        return Image(
          image: ResizeImage(bild, width: breite),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => flaeche,
          frameBuilder: (context, kind, frame, sofort) =>
              frame == null && !sofort ? flaeche : kind,
        );
      },
    );
  }
}

/// Ein Album, das ein anderes Konto teilt: Raster, Betrachter und – mit
/// Recht zum Beitragen – eigene Fotos hinein.
class GeteiltesAlbumSeite extends StatefulWidget {
  const GeteiltesAlbumSeite({
    super.key,
    required this.zugang,
    required this.album,
  });

  final Teilungszugang zugang;
  final GeteiltesAlbum album;

  @override
  State<GeteiltesAlbumSeite> createState() => _GeteiltesAlbumSeiteState();
}

class _GeteiltesAlbumSeiteState extends State<GeteiltesAlbumSeite> {
  late GeteiltesAlbum _album = widget.album;
  List<GeteilteAufnahme>? _aufnahmen;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    try {
      final d = await widget.zugang.verbindung.hole(
        'api/v1/geteilt/${_k(widget.album.id)}',
      );
      final a = (d['album'] as Map? ?? const {}).cast<String, Object?>();
      final liste = [
        for (final x in (d['aufnahmen'] as List? ?? const []))
          GeteilteAufnahme.aus((x as Map).cast<String, Object?>()),
      ];
      if (!mounted) return;
      // Geöffnet heisst gesehen (#721).
      unawaited(
        neuigkeitenGesehen(widget.zugang.verbindung, [
          'geteilt:${widget.album.id}',
        ]),
      );
      setState(() {
        _album = GeteiltesAlbum(
          id: widget.album.id,
          name: '${a['name'] ?? widget.album.name}',
          besitzer: '${a['besitzer'] ?? widget.album.besitzer}',
          beitragen: a['beitragen'] == true,
          anzahl: liste.length,
        );
        _aufnahmen = liste;
        _fehler = null;
      });
    } on Serverfehler catch (e) {
      if (!mounted) return;
      if (e.status == 404) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(teilenTexte(context).geteiltNichtMehr)),
        );
        Navigator.of(context).pop();
        return;
      }
      setState(() => _fehler = e);
    } on KeineVerbindung catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  Future<void> _verlassen() async {
    final t = teilenTexte(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.geteiltVerlassenFrage(_album.name, _album.besitzer)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.abbrechen),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.geteiltVerlassen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    final weg = Navigator.of(context);
    try {
      await widget.zugang.verbindung.anfrage(
        'DELETE',
        'api/v1/geteilt/${_k(_album.id)}',
      );
      // Die Bilder gehören jemand anderem.
      final a = widget.zugang.ablage;
      final hier = a == null
          ? null
          : Directory(p.join(a.path, GeteiltesAlbum._sicher(_album.id)));
      if (hier != null && await hier.exists()) {
        await hier.delete(recursive: true).catchError((_) => hier);
      }
      weg.pop();
    } on KeineVerbindung {
      bote.showSnackBar(SnackBar(content: Text(t.geteiltOffline)));
    }
  }

  Future<void> _hinzufuegen() async {
    final t = teilenTexte(context);
    final bote = ScaffoldMessenger.of(context);
    final waehle = widget.zugang.waehle;
    if (waehle == null) return;
    final dateien = await waehle(context);
    if (dateien.isEmpty || !mounted) return;
    final stand = ValueNotifier<(int, double)>((0, 0));
    // Auch die Zurück-Taste unter Android schliesst das Fenster nicht
    // (#454): barrierDismissible sperrt nur das Tippen daneben. Ging es
    // zu, lief das Hochladen unsichtbar weiter, und das pop am Ende traf
    // die Seite darunter – das Album, einen inzwischen geöffneten
    // Betrachter oder die Startseite.
    var offen = true;
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: ValueListenableBuilder<(int, double)>(
            valueListenable: stand,
            builder: (c, s, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.geteiltLaedtHoch(s.$1 + 1, dateien.length)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: s.$2),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() => offen = false);
    final weg = Navigator.of(context, rootNavigator: true);
    var gut = 0;
    String? meldung;
    for (var i = 0; i < dateien.length; i++) {
      stand.value = (i, 0);
      final d = dateien[i];
      try {
        final datei = await d.datei();
        if (datei == null) {
          meldung = t.geteiltFehler(d.name);
          continue;
        }
        await widget.zugang.verbindung.schickeDatei(
          'api/v1/geteilt/${_k(_album.id)}/beitrag',
          datei,
          parameter: {
            'name': d.name,
            'geaendert': '${d.geaendert.millisecondsSinceEpoch}',
          },
          fortschritt: (n, g) => stand.value = (i, g == 0 ? 0 : n / g),
        );
        gut++;
      } on Serverfehler catch (e) {
        if (e.status == 403 || e.status == 404) {
          meldung = t.geteiltNurAnsehen;
          break;
        }
        if (e.status == 507) {
          meldung = t.geteiltSpeicherVoll;
          break;
        }
        meldung = t.geteiltFehler(d.name);
      } on KeineVerbindung {
        meldung = t.geteiltOffline;
        break;
      } catch (_) {
        // Alles andere – eine Datei, die sich nicht lesen lässt, eine
        // Antwort, mit der niemand rechnete: Diese Datei ist nicht
        // angekommen. Vorher lief der Fehler hier hinaus, und das Fenster
        // „Lade 1 von 1 hoch …“ blieb für immer stehen (SIC-196).
        meldung = t.geteiltFehler(d.name);
      }
    }
    try {
      await widget.zugang.nachBeitraegen?.call();
    } on Object {
      // Aufräumen ist Beiwerk; das Ergebnis zählt.
    }
    if (offen) weg.pop();
    await dialog;
    stand.dispose();
    bote.showSnackBar(
      SnackBar(content: Text(meldung ?? t.geteiltHinzugefuegt(gut))),
    );
    if (gut > 0) await _lade();
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final a = _aufnahmen;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_album.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              t.geteiltAlbumVon(_album.besitzer),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          // Kommentare zum Album (#297).
          Kommentarknopf(
            ort: Aktivitaetsort.geteilt(widget.zugang.verbindung, _album),
          ),
          if (_album.beitragen && widget.zugang.waehle != null)
            IconButton(
              tooltip: t.geteiltHinzufuegen,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              onPressed: _hinzufuegen,
            ),
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              // Das ganze Album in die eigene Bibliothek (#700).
              if (a != null && a.isNotEmpty)
                PopupMenuItem<void>(
                  onTap: () => uebernimmMitMeldung(
                    context,
                    widget.zugang.verbindung,
                    _album,
                    [for (final x in a) x.id],
                  ),
                  child: Text(t.uebernehmenAlle),
                ),
              PopupMenuItem<void>(
                onTap: _verlassen,
                child: Text(t.geteiltVerlassen),
              ),
            ],
          ),
        ],
      ),
      body: a == null
          ? Center(
              child: _fehler == null
                  ? const CircularProgressIndicator()
                  : Text(t.geteiltOffline),
            )
          : RefreshIndicator(
              onRefresh: _lade,
              child: a.isEmpty
                  ? ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(child: Text(t.geteiltLeer)),
                        ),
                      ],
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(2),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 2,
                            crossAxisSpacing: 2,
                          ),
                      itemCount: a.length,
                      itemBuilder: (context, i) => GestureDetector(
                        onTap: () async {
                          final geaendert = await Navigator.of(context)
                              .push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => GeteilterBetrachter(
                                    zugang: widget.zugang,
                                    album: _album,
                                    aufnahmen: a,
                                    start: i,
                                  ),
                                ),
                              );
                          if (geaendert == true) await _lade();
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _FernMiniatur(
                              _album.bild(
                                widget.zugang.verbindung,
                                widget.zugang.ablage,
                                a[i].id,
                                'miniatur',
                                a[i].stand,
                              ),
                            ),
                            if (a[i].video)
                              const Positioned(
                                right: 4,
                                bottom: 4,
                                child: Icon(
                                  Icons.play_circle_outline,
                                  color: Colors.white,
                                  size: 20,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
    );
  }
}

/// Die Aufnahmen eines geteilten Albums, eine nach der anderen.
class GeteilterBetrachter extends StatefulWidget {
  const GeteilterBetrachter({
    super.key,
    required this.zugang,
    required this.album,
    required this.aufnahmen,
    required this.start,
  });

  final Teilungszugang zugang;
  final GeteiltesAlbum album;
  final List<GeteilteAufnahme> aufnahmen;
  final int start;

  @override
  State<GeteilterBetrachter> createState() => _GeteilterBetrachterState();
}

class _GeteilterBetrachterState extends State<GeteilterBetrachter> {
  late final _seiten = PageController(initialPage: widget.start);
  late int _index = widget.start;

  /// Kommentare und „Gefällt mir“ (#297) – nur in einem geteilten Album,
  /// nicht in der Bibliothek eines Partners.
  late final Aktivitaetsort? _ort = widget.album.partner == null
      ? Aktivitaetsort.geteilt(widget.zugang.verbindung, widget.album)
      : null;
  Albumaktivitaet? _aktivitaet;

  @override
  void initState() {
    super.initState();
    _ladeAktivitaet();
  }

  Future<void> _ladeAktivitaet() async {
    final o = _ort;
    if (o == null) return;
    try {
      final a = await o.lade();
      if (mounted) setState(() => _aktivitaet = a);
    } on Object {
      // Älterer Server oder kein Netz: ohne Kommentare.
    }
  }

  Future<void> _gefaellt(GeteilteAufnahme a) async {
    final o = _ort;
    final stand = _aktivitaet;
    if (o == null || stand == null) return;
    try {
      await o.gefaellt(a.id, an: !stand.gefallenVon(a.id).ich);
      await _ladeAktivitaet();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(teilenTexte(context).kommentarFehler)),
      );
    }
  }

  @override
  void dispose() {
    _seiten.dispose();
    super.dispose();
  }

  Fernvideo _video(GeteilteAufnahme x) {
    final v = widget.zugang.verbindung;
    final pfad = widget.album.datei(x.id, 'abspielbar');
    return Fernvideo(
      wiedergabe: v.adresse(widget.album.datei(x.id, 'wiedergabe')),
      kopf: {'authorization': 'Bearer ${v.token}'},
      fassung: ({abgebrochen}) async {
        // Die Fassung entsteht beim ersten Abruf; der Server sagt 202,
        // solange er umwandelt.
        for (var i = 0; i < 900; i++) {
          if (abgebrochen?.call() ?? false) return null;
          final r = await v.anfrage('GET', '$pfad?pruefen=1');
          if (r.statusCode == 200) return v.adresse(pfad);
          if (r.statusCode != 202) return null;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        return null;
      },
    );
  }

  /// Den eigenen Beitrag wieder aus dem Album nehmen (#290). Beim
  /// Besitzer kommt er in den Papierkorb, solange er in keinem anderen
  /// seiner Alben liegt.
  Future<void> _entferne(GeteilteAufnahme a) async {
    final t = teilenTexte(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.geteiltEntfernenFrage(a.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.abbrechen),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.geteiltEntfernen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    final weg = Navigator.of(context);
    try {
      final r = await widget.zugang.verbindung.anfrage(
        'DELETE',
        'api/v1/geteilt/${_k(widget.album.id)}/aufnahmen/${_k(a.id)}',
      );
      if (r.statusCode != 200) throw Serverfehler(r.statusCode, r.body);
      bote.showSnackBar(SnackBar(content: Text(t.geteiltEntfernt)));
      weg.pop(true);
    } on Serverfehler {
      bote.showSnackBar(SnackBar(content: Text(t.geteiltFehler(a.name))));
    } on KeineVerbindung {
      bote.showSnackBar(SnackBar(content: Text(t.geteiltOffline)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final a = widget.aufnahmen[_index];
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final klein = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: Colors.white70);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat.yMMMd(
                sprache,
              ).add_Hm().format(a.aufgenommen.toLocal()),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
            Text(
              a.von == null ? a.name : t.geteiltBeigetragenVon(a.von!),
              style: klein,
            ),
          ],
        ),
        actions: [
          if (_ort case final o? when _aktivitaet != null) ...[
            Beschriftungsknopf(ort: o, aufnahme: a.id),
            Builder(
              builder: (context) {
                final g = _aktivitaet!.gefallenVon(a.id);
                return TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: Icon(
                    g.ich ? Icons.thumb_up : Icons.thumb_up_outlined,
                    semanticLabel: t.gefaelltMir,
                  ),
                  label: Text(g.anzahl > 0 ? '${g.anzahl}' : ''),
                  onPressed: () => _gefaellt(a),
                  onLongPress: g.namen.isEmpty
                      ? null
                      : () => ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(t.gefaelltNamen(g.namen.join(', '))),
                          ),
                        ),
                );
              },
            ),
            IconButton(
              tooltip: t.kommentare,
              icon: Badge(
                isLabelVisible: _aktivitaet!.zu(a.id).isNotEmpty,
                label: Text('${_aktivitaet!.zu(a.id).length}'),
                child: const Icon(Icons.chat_bubble_outline),
              ),
              onPressed: () => zeigeKommentare(
                context,
                o,
                aufnahme: a.id,
                geaendert: _ladeAktivitaet,
              ),
            ),
          ],
          // Eine eigene Kopie, die bleibt, wenn die Freigabe endet (#700).
          IconButton(
            tooltip: t.uebernehmen,
            icon: const Icon(Icons.library_add_outlined),
            onPressed: () => uebernimmMitMeldung(
              context,
              widget.zugang.verbindung,
              widget.album,
              [a.id],
            ),
          ),
          if (a.eigene)
            IconButton(
              tooltip: t.geteiltEntfernen,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _entferne(a),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _seiten,
        itemCount: widget.aufnahmen.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) {
          final x = widget.aufnahmen[i];
          if (x.video) {
            return widget.zugang.video?.call(context, _video(x)) ??
                const Center(
                  child: Icon(
                    Icons.videocam_off_outlined,
                    color: Colors.white54,
                  ),
                );
          }
          return InteractiveViewer(
            maxScale: 6,
            child: Center(
              child: Image(
                image: widget.album.bild(
                  widget.zugang.verbindung,
                  widget.zugang.ablage,
                  x.id,
                  'ansicht',
                  x.stand,
                ),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                loadingBuilder: (context, kind, fortschritt) =>
                    fortschritt == null
                    ? kind
                    : Image(
                        image: widget.album.bild(
                          widget.zugang.verbindung,
                          widget.zugang.ablage,
                          x.id,
                          'miniatur',
                          x.stand,
                        ),
                        fit: BoxFit.contain,
                      ),
                errorBuilder: (_, _, _) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- Beiträge --------------------------------------------------------------

/// Eine Datei, die in ein geteiltes Album soll. [datei] holt sie erst beim
/// Hochladen – aus der Fotomediathek kann das ein Download aus iCloud sein.
class Beitragsdatei {
  const Beitragsdatei({
    required this.name,
    required this.geaendert,
    required this.datei,
  });

  final String name;
  final DateTime geaendert;
  final Future<File?> Function() datei;
}

// --- Für den Besitzer ------------------------------------------------------

/// „Mit Konten teilen“ für das eigene Album [albumId].
Future<void> mitKontenTeilen(
  BuildContext context,
  Serververbindung? verbindung, {
  required String albumId,
  required String titel,
}) async {
  if (verbindung == null) return;
  final blatt = _KontenBlatt(
    verbindung: verbindung,
    albumId: albumId,
    titel: titel,
  );
  // Am Rechner ein Dialog, am Telefon ein Blatt von unten.
  if (MediaQuery.sizeOf(context).width >= 600) {
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Flexibel, damit das Blatt scrollt, wenn das Fenster
                // niedrig ist – statt unten überzulaufen.
                Flexible(child: blatt),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 12, 12),
                  child: TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(teilenTexte(c).schliessen),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => blatt,
  );
}

class _Empfaenger {
  const _Empfaenger(
    this.konto,
    this.name,
    this.beitragen,
    this.mitOrt, [
    this.freiAb,
    this.gruppe,
  ]);

  final String konto;
  final String name;
  final bool beitragen;

  /// Ob das Konto den Ort bekommt (#463): die Originale unverändert.
  final bool mitOrt;

  /// Eine Zeitkapsel (#612): erst ab diesem Tag sichtbar.
  final DateTime? freiAb;

  /// Hat das Konto das Album über eine Familiengruppe (#724), ihr Name –
  /// ändern lässt es sich dann nur bei der Gruppe.
  final String? gruppe;
}

/// Ein Album, das der Besitzer mit einer Familiengruppe teilt (#724).
class _Gruppenfreigabe {
  const _Gruppenfreigabe(
    this.id,
    this.name,
    this.beitragen,
    this.mitOrt,
    this.mitglieder, [
    this.freiAb,
  ]);

  final String id;
  final String name;
  final bool beitragen;
  final bool mitOrt;
  final int mitglieder;
  final DateTime? freiAb;
}

/// Für [_KontenBlattState._teile]: den Öffnungstag lassen, wie er ist.
const _unveraendert = Object();

/// „Ohne Ort“ oder „Mit Ort“ für ein anderes Konto (#463) – wie im
/// Browser (web/app.js, ortWahl). Mit Ort lädt es die Originale unverändert,
/// sonst kommen alle Bilder ohne Ortsangaben.
Widget _ortWahl(BuildContext context, bool wert, ValueChanged<bool> neu) {
  final t = teilenTexte(context);
  // Breit wie der Platz, den es bekommt: schmal wird der Text gekürzt,
  // statt die Zeile zu sprengen.
  return DropdownButton<bool>(
    value: wert,
    isExpanded: true,
    underline: const SizedBox.shrink(),
    items: [
      DropdownMenuItem(value: false, child: Text(t.kontenOhneOrt)),
      DropdownMenuItem(value: true, child: Text(t.kontenMitOrt)),
    ],
    onChanged: (w) => w == null ? null : neu(w),
  );
}

class _KontenBlatt extends StatefulWidget {
  const _KontenBlatt({
    required this.verbindung,
    required this.albumId,
    required this.titel,
  });

  final Serververbindung verbindung;
  final String albumId;
  final String titel;

  @override
  State<_KontenBlatt> createState() => _KontenBlattState();
}

class _KontenBlattState extends State<_KontenBlatt> {
  List<_Empfaenger>? _geteilt;
  List<(String, String)> _andere = const [];
  String? _neu;
  var _neuBeitragen = false;
  var _neuMitOrt = false;
  DateTime? _neuFreiAb;
  String? _fehler;

  /// Mit welchen Familiengruppen das Album geteilt ist, und welche es
  /// gibt (#724).
  List<_Gruppenfreigabe> _gruppenGeteilt = const [];
  List<Familiengruppe> _gruppen = const [];
  String? _neueGruppe;
  var _neueGruppeBeitragen = false;
  var _neueGruppeMitOrt = false;

  String get _pfad => 'api/v1/alben/${_k(widget.albumId)}/teilungen';

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    try {
      final (d, k, gruppen) = await (
        widget.verbindung.hole(_pfad),
        widget.verbindung.hole('api/v1/konten/andere'),
        holeFamiliengruppen(widget.verbindung),
      ).wait;
      if (!mounted) return;
      final geteilt = [
        for (final x in (d['teilungen'] as List? ?? const []))
          if (x case {'konto': final konto, 'name': final name})
            _Empfaenger(
              '$konto',
              '$name',
              x['beitragen'] == true,
              x['mitOrt'] == true,
              DateTime.tryParse('${x['freiAb']}')?.toLocal(),
              switch (x['gruppe']) {
                {'name': final String n} => n,
                _ => null,
              },
            ),
      ];
      final mitGruppen = [
        for (final x in (d['gruppen'] as List? ?? const []))
          if (x case {'id': final id, 'name': final name})
            _Gruppenfreigabe(
              '$id',
              '$name',
              x['beitragen'] == true,
              x['mitOrt'] == true,
              (x['mitglieder'] as num?)?.toInt() ?? 0,
              DateTime.tryParse('${x['freiAb']}')?.toLocal(),
            ),
      ];
      final schon = {for (final g in geteilt) g.konto};
      final schonGruppen = {for (final g in mitGruppen) g.id};
      setState(() {
        _geteilt = geteilt;
        _gruppenGeteilt = mitGruppen;
        _gruppen = gruppen;
        final freieGruppen = [
          for (final g in gruppen)
            if (!schonGruppen.contains(g.id)) g.id,
        ];
        if (!freieGruppen.contains(_neueGruppe)) {
          _neueGruppe = freieGruppen.firstOrNull;
        }
        _andere = [
          for (final x in (k['konten'] as List? ?? const []))
            if (x case {'id': final id, 'name': final name})
              if (!schon.contains('$id')) ('$id', '$name'),
        ];
        _neu = _andere.isEmpty ? null : _andere.first.$1;
        _fehler = null;
      });
    } on ParallelWaitError<dynamic, dynamic> {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
    }
  }

  Future<void> _aendere(Future<void> Function() schritt) async {
    try {
      await schritt();
    } on Serverfehler catch (e) {
      if (mounted) setState(() => _fehler = teilenFehlertext(context, e));
      return;
    } on KeineVerbindung {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
      return;
    }
    await _lade();
  }

  Future<void> _teile(
    String konto,
    bool beitragen,
    bool mitOrt, {
    Object? freiAb = _unveraendert,
  }) => _aendere(() async {
    final r = await widget.verbindung.anfrage(
      'PUT',
      '$_pfad/${_k(konto)}',
      kopf: {'content-type': 'application/json'},
      inhalt: utf8.encode(
        jsonEncode({
          'beitragen': beitragen,
          'mitOrt': mitOrt,
          if (!identical(freiAb, _unveraendert))
            'freiAb': (freiAb as DateTime?)?.toUtc().toIso8601String(),
        }),
      ),
    );
    if (r.statusCode != 200) throw Serverfehler(r.statusCode, r.body);
  });

  /// Fragt den Tag, an dem eine Zeitkapsel aufgeht (#612); `null` heisst
  /// abgebrochen.
  Future<Object?> _frageTag(DateTime? bisher) async {
    final heute = DateTime.now();
    final t = teilenTexte(context);
    final wahl = await showDatePicker(
      context: context,
      helpText: t.zeitkapselWann,
      initialDate: bisher ?? DateTime(heute.year + 1, heute.month, heute.day),
      firstDate: DateTime(heute.year, heute.month, heute.day + 1),
      lastDate: DateTime(heute.year + 100),
    );
    return wahl;
  }

  Future<void> _entferne(String konto) => _aendere(() async {
    final r = await widget.verbindung.anfrage('DELETE', '$_pfad/${_k(konto)}');
    if (r.statusCode != 204) throw Serverfehler(r.statusCode, r.body);
  });

  String get _gruppenpfad => 'api/v1/alben/${_k(widget.albumId)}/gruppen';

  /// Teilt das Album mit der Gruppe [gruppe] (#724) oder ändert ihre
  /// Rechte – wie [_teile] für ein Konto.
  Future<void> _teileGruppe(
    String gruppe,
    bool beitragen,
    bool mitOrt, {
    Object? freiAb = _unveraendert,
  }) => _aendere(
    () => sendeAnGruppen(
      widget.verbindung,
      'PUT',
      '$_gruppenpfad/${_k(gruppe)}',
      {
        'beitragen': beitragen,
        'mitOrt': mitOrt,
        if (!identical(freiAb, _unveraendert))
          'freiAb': (freiAb as DateTime?)?.toUtc().toIso8601String(),
      },
    ),
  );

  Future<void> _entferneGruppe(String gruppe) => _aendere(
    () => sendeAnGruppen(
      widget.verbindung,
      'DELETE',
      '$_gruppenpfad/${_k(gruppe)}',
    ),
  );

  /// Die Zeitkapsel einer Zeile: einen Tag wählen oder sofort.
  Widget _kapselKnopf(
    DateTime? freiAb,
    Future<void> Function(DateTime? tag) setze,
  ) {
    final t = teilenTexte(context);
    return PopupMenuButton<String>(
      tooltip: t.zeitkapselTitel,
      icon: Icon(
        freiAb == null
            ? Icons.hourglass_empty_outlined
            : Icons.hourglass_top_outlined,
      ),
      onSelected: (w) async {
        if (w == 'sofort') {
          await setze(null);
          return;
        }
        final tag = await _frageTag(freiAb);
        if (tag is DateTime) await setze(tag);
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'tag', child: Text(t.zeitkapselTagWaehlen)),
        if (freiAb != null)
          PopupMenuItem(value: 'sofort', child: Text(t.zeitkapselSofort)),
      ],
    );
  }

  /// Die Familiengruppen im Blatt (#724): mit welchen das Album geteilt
  /// ist, eine weitere wählen, und der Weg zum Verwalten.
  List<Widget> _gruppenteil(
    BuildContext context,
    DropdownButton<bool> Function(bool, ValueChanged<bool>) recht,
  ) {
    final t = teilenTexte(context);
    final klein = Theme.of(context).textTheme.bodySmall;
    final schon = {for (final g in _gruppenGeteilt) g.id};
    final frei = [
      for (final g in _gruppen)
        if (!schon.contains(g.id)) g,
    ];
    return [
      const SizedBox(height: 16),
      Text(t.familiengruppen, style: Theme.of(context).textTheme.titleSmall),
      for (final g in _gruppenGeteilt)
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name),
                  Text(t.familiengruppeMitglieder(g.mitglieder), style: klein),
                  _ortWahl(
                    context,
                    g.mitOrt,
                    (w) => _teileGruppe(g.id, g.beitragen, w),
                  ),
                  if (g.freiAb case final ab?)
                    Text(
                      t.zeitkapselBis(
                        MaterialLocalizations.of(context).formatMediumDate(ab),
                      ),
                      style: klein,
                    ),
                ],
              ),
            ),
            recht(g.beitragen, (w) => _teileGruppe(g.id, w, g.mitOrt)),
            _kapselKnopf(
              g.freiAb,
              (tag) => _teileGruppe(g.id, g.beitragen, g.mitOrt, freiAb: tag),
            ),
            IconButton(
              tooltip: t.entfernen,
              icon: const Icon(Icons.close),
              onPressed: () => _entferneGruppe(g.id),
            ),
          ],
        ),
      if (frei.isNotEmpty) ...[
        Row(
          children: [
            Expanded(
              child: DropdownButton<String>(
                isExpanded: true,
                value: _neueGruppe,
                items: [
                  for (final g in frei)
                    DropdownMenuItem(value: g.id, child: Text(g.name)),
                ],
                onChanged: (w) => setState(() => _neueGruppe = w),
              ),
            ),
            const SizedBox(width: 8),
            recht(
              _neueGruppeBeitragen,
              (w) => setState(() => _neueGruppeBeitragen = w),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _ortWahl(
                context,
                _neueGruppeMitOrt,
                (w) => setState(() => _neueGruppeMitOrt = w),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _neueGruppe == null
                  ? null
                  : () => _teileGruppe(
                      _neueGruppe!,
                      _neueGruppeBeitragen,
                      _neueGruppeMitOrt,
                    ),
              child: Text(t.familiengruppeTeilen),
            ),
          ],
        ),
      ],
      Text(t.familiengruppeTeilenHinweis, style: klein),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          icon: const Icon(Icons.groups_outlined),
          label: Text(t.familiengruppenVerwalten),
          onPressed: () async {
            await familiengruppenVerwalten(context, widget.verbindung);
            if (mounted) await _lade();
          },
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final geteilt = _geteilt;
    DropdownButton<bool> recht(bool wert, ValueChanged<bool> neu) =>
        DropdownButton<bool>(
          value: wert,
          underline: const SizedBox.shrink(),
          items: [
            DropdownMenuItem(value: false, child: Text(t.kontenAnsehen)),
            DropdownMenuItem(value: true, child: Text(t.kontenBeitragen)),
          ],
          onChanged: (w) => w == null ? null : neu(w),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.kontenTeilenTitel(widget.titel),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(t.kontenTeilenHinweis),
            const SizedBox(height: 12),
            if (geteilt == null && _fehler == null)
              const Center(child: CircularProgressIndicator())
            else if (geteilt != null) ...[
              if (geteilt.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(t.kontenNiemand),
                ),
              for (final g in geteilt)
                if (g.gruppe case final gruppe?)
                  // Über eine Familiengruppe (#724): ändern nur dort.
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(g.name)),
                        Text(
                          t.familiengruppeUeber(gruppe),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(g.name),
                            _ortWahl(
                              context,
                              g.mitOrt,
                              (w) => _teile(g.konto, g.beitragen, w),
                            ),
                            if (g.freiAb case final ab?)
                              Text(
                                t.zeitkapselBis(
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(ab),
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      recht(g.beitragen, (w) => _teile(g.konto, w, g.mitOrt)),
                      PopupMenuButton<String>(
                        tooltip: t.zeitkapselTitel,
                        icon: Icon(
                          g.freiAb == null
                              ? Icons.hourglass_empty_outlined
                              : Icons.hourglass_top_outlined,
                        ),
                        onSelected: (w) async {
                          if (w == 'sofort') {
                            await _teile(
                              g.konto,
                              g.beitragen,
                              g.mitOrt,
                              freiAb: null,
                            );
                            return;
                          }
                          final tag = await _frageTag(g.freiAb);
                          if (tag is DateTime) {
                            await _teile(
                              g.konto,
                              g.beitragen,
                              g.mitOrt,
                              freiAb: tag,
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'tag',
                            child: Text(t.zeitkapselTagWaehlen),
                          ),
                          if (g.freiAb != null)
                            PopupMenuItem(
                              value: 'sofort',
                              child: Text(t.zeitkapselSofort),
                            ),
                        ],
                      ),
                      IconButton(
                        tooltip: t.entfernen,
                        icon: const Icon(Icons.close),
                        onPressed: () => _entferne(g.konto),
                      ),
                    ],
                  ),
              if (_andere.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _neu,
                        items: [
                          for (final (id, name) in _andere)
                            DropdownMenuItem(value: id, child: Text(name)),
                        ],
                        onChanged: (w) => setState(() => _neu = w),
                      ),
                    ),
                    const SizedBox(width: 8),
                    recht(
                      _neuBeitragen,
                      (w) => setState(() => _neuBeitragen = w),
                    ),
                  ],
                ),
                // Schmal passt nicht alles in eine Zeile: der Ort darunter.
                Row(
                  children: [
                    Expanded(
                      child: _ortWahl(
                        context,
                        _neuMitOrt,
                        (w) => setState(() => _neuMitOrt = w),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _neu == null
                          ? null
                          : () => _teile(
                              _neu!,
                              _neuBeitragen,
                              _neuMitOrt,
                              freiAb: _neuFreiAb ?? _unveraendert,
                            ),
                      child: Text(t.kontenTeilenKnopf),
                    ),
                  ],
                ),
                // Eine Zeitkapsel (#612): erst ab einem Tag sichtbar.
                // Umbrechend: Schmal passt es nicht in eine Zeile.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _neuFreiAb == null
                            ? t.zeitkapselSofort
                            : t.zeitkapselBis(
                                MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(_neuFreiAb!),
                              ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.hourglass_top_outlined, size: 18),
                      label: Text(t.zeitkapselTagWaehlen),
                      onPressed: () async {
                        final tag = await _frageTag(_neuFreiAb);
                        if (tag is DateTime) setState(() => _neuFreiAb = tag);
                      },
                    ),
                    if (_neuFreiAb != null)
                      IconButton(
                        tooltip: t.zeitkapselSofort,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _neuFreiAb = null),
                      ),
                  ],
                ),
              ] else if (geteilt.isEmpty)
                Text(t.kontenKeineAnderen),
              ..._gruppenteil(context, recht),
            ],
            if (_fehler case final f?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  f,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              t.kontenBeitragenHinweis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              t.kontenOrtHinweis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              t.zeitkapselHinweis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

// --- Neue Beiträge für den Besitzer (#295) ---------------------------------

/// Der Besitzer hat [albumId] geöffnet: Was andere Konten hineingelegt
/// haben, gilt als gesehen. Offline bleibt es neu – beim nächsten Mal.
Future<void> beitraegeGesehen(
  Serververbindung? verbindung,
  String albumId,
) async {
  if (verbindung == null) return;
  try {
    await verbindung.anfrage(
      'POST',
      'api/v1/alben/${_k(albumId)}/kontobeitraege/gesehen',
    );
  } on KeineVerbindung {
    // Beim nächsten Öffnen.
  }
}

/// Über den Alben: wo andere Konten seit dem letzten Blick etwas
/// beigetragen haben – oder nichts, solange es nichts Neues gibt.
/// [oeffne] führt in das eigene Album (die Apps zeigen es selbst).
class NeueBeitraege extends StatefulWidget {
  const NeueBeitraege({
    super.key,
    required this.verbindung,
    required this.oeffne,
  });

  final Serververbindung? verbindung;
  final Future<void> Function(String albumId, String name) oeffne;

  @override
  State<NeueBeitraege> createState() => _NeueBeitraegeState();
}

class _NeueBeitraegeState extends State<NeueBeitraege> {
  List<({String id, String name, int anzahl, List<String> von})> _neu =
      const [];

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    final v = widget.verbindung;
    if (v == null) return;
    try {
      final d = await v.hole('api/v1/kontobeitraege');
      final liste = [
        for (final x in (d['alben'] as List? ?? const []))
          if (x case {'id': final String id, 'name': final String name})
            (
              id: id,
              name: name,
              anzahl: (x['anzahl'] as num?)?.toInt() ?? 0,
              von: [for (final n in (x['von'] as List? ?? const [])) '$n'],
            ),
      ];
      if (mounted) setState(() => _neu = liste);
    } on KeineVerbindung {
      // Offline: beim nächsten Öffnen.
    } on Serverfehler {
      // Ein Server vor 3.55 kennt das nicht.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_neu.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    final t = teilenTexte(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  t.neueBeitraegeTitel,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final n in _neu)
                ListTile(
                  leading: const Icon(Icons.group_outlined),
                  title: Text(t.neueBeitraegeAlbum(n.name, n.anzahl)),
                  subtitle: Text(t.neueBeitraegeVon(n.von.join(', '))),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await beitraegeGesehen(widget.verbindung, n.id);
                    await widget.oeffne(n.id, n.name);
                    await _lade();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Partnerfreigabe (#293) ------------------------------------------------

/// Die ganze Bibliothek eines anderen Kontos, seitenweise vom Server – wie
/// im Browser (web/app.js, zeigePartnerbibliothek).
class PartnerBibliothekSeite extends StatefulWidget {
  const PartnerBibliothekSeite({
    super.key,
    required this.zugang,
    required this.bibliothek,
  });

  final Teilungszugang zugang;

  /// Aus [GeteiltesAlbum.partner].
  final GeteiltesAlbum bibliothek;

  @override
  State<PartnerBibliothekSeite> createState() => _PartnerBibliothekSeiteState();
}

class _PartnerBibliothekSeiteState extends State<PartnerBibliothekSeite> {
  late var _inZeitleiste = widget.bibliothek.inZeitleiste;

  /// In der eigenen Zeitleiste zeigen oder nicht mehr (#299).
  Future<void> _zeitleiste(bool an) async {
    final bote = ScaffoldMessenger.of(context);
    final t = teilenTexte(context);
    setState(() => _inZeitleiste = an);
    try {
      final r = await widget.zugang.verbindung.anfrage(
        'PUT',
        'api/v1/partner/von/${_k(_konto)}/zeitleiste',
        kopf: const {'content-type': 'application/json'},
        inhalt: utf8.encode(jsonEncode({'an': an})),
      );
      if (r.statusCode != 204) throw Serverfehler(r.statusCode, r.body);
      widget.zugang.partnerGeaendert?.call();
    } on Object {
      if (mounted) setState(() => _inZeitleiste = !an);
      bote.showSnackBar(SnackBar(content: Text(t.geteiltOffline)));
    }
  }

  final _aufnahmen = <GeteilteAufnahme>[];
  String? _weiter;
  var _ende = false;
  var _laedt = false;
  Object? _fehler;

  String get _konto => widget.bibliothek.partner!;

  @override
  void initState() {
    super.initState();
    _naechste();
  }

  Future<void> _naechste() async {
    if (_laedt || _ende) return;
    _laedt = true;
    try {
      final d = await widget.zugang.verbindung.hole(
        'api/v1/partner/von/${_k(_konto)}/aufnahmen',
        parameter: {'anzahl': '300', 'nach': ?_weiter},
      );
      if (!mounted) return;
      // Die erste Seite ist da: geöffnet heisst gesehen (#721).
      if (_weiter == null) {
        unawaited(
          neuigkeitenGesehen(widget.zugang.verbindung, ['partner:$_konto']),
        );
      }
      setState(() {
        _aufnahmen.addAll([
          for (final x in (d['aufnahmen'] as List? ?? const []))
            GeteilteAufnahme.aus((x as Map).cast<String, Object?>()),
        ]);
        _weiter = d['weiter'] as String?;
        _ende = _weiter == null;
        _fehler = null;
      });
    } on Serverfehler catch (e) {
      if (!mounted) return;
      if (e.status == 404) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(teilenTexte(context).partnerNichtMehr)),
        );
        Navigator.of(context).pop();
        return;
      }
      setState(() => _fehler = e);
    } on KeineVerbindung catch (e) {
      if (mounted) setState(() => _fehler = e);
    } finally {
      _laedt = false;
    }
  }

  Future<void> _verlassen() async {
    final t = teilenTexte(context);
    final name = widget.bibliothek.besitzer;
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.partnerVerlassenFrage(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.abbrechen),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.geteiltVerlassen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    final weg = Navigator.of(context);
    try {
      await widget.zugang.verbindung.anfrage(
        'DELETE',
        'api/v1/partner/von/${_k(_konto)}',
      );
      final a = widget.zugang.ablage;
      final hier = a == null
          ? null
          : Directory(
              p.join(a.path, GeteiltesAlbum._sicher(widget.bibliothek.id)),
            );
      if (hier != null && await hier.exists()) {
        await hier.delete(recursive: true).catchError((_) => hier);
      }
      widget.zugang.partnerGeaendert?.call();
      weg.pop();
    } on KeineVerbindung {
      bote.showSnackBar(SnackBar(content: Text(t.geteiltOffline)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final b = widget.bibliothek;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.partnerBibliothekVon(b.besitzer)),
        actions: [
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              CheckedPopupMenuItem<void>(
                checked: _inZeitleiste,
                onTap: () => _zeitleiste(!_inZeitleiste),
                child: Text(
                  widget.zugang.zeitleisteMischt
                      ? t.partnerInZeitleiste
                      : t.partnerInZeitleisteFern,
                ),
              ),
              PopupMenuItem<void>(
                onTap: _verlassen,
                child: Text(t.geteiltVerlassen),
              ),
            ],
          ),
        ],
      ),
      body: _aufnahmen.isEmpty
          ? Center(
              child: _fehler != null
                  ? Text(t.geteiltOffline)
                  : _ende
                  ? Text(t.geteiltLeer)
                  : const CircularProgressIndicator(),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(2),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: _aufnahmen.length,
              itemBuilder: (context, i) {
                if (i >= _aufnahmen.length - 60) _naechste();
                final a = _aufnahmen[i];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GeteilterBetrachter(
                        zugang: widget.zugang,
                        album: b,
                        aufnahmen: List.of(_aufnahmen),
                        start: i,
                      ),
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _FernMiniatur(
                        b.bild(
                          widget.zugang.verbindung,
                          widget.zugang.ablage,
                          a.id,
                          'miniatur',
                          a.stand,
                        ),
                      ),
                      if (a.video)
                        const Positioned(
                          right: 4,
                          bottom: 4,
                          child: Icon(
                            Icons.play_circle_outline,
                            color: Colors.white,
                            size: 20,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 4),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// „Bibliothek teilen“: Wen dieses Konto seine ganze Bibliothek sehen lässt
/// (#293) – am Rechner als Dialog, am Telefon als Blatt von unten.
Future<void> bibliothekTeilen(
  BuildContext context,
  Serververbindung? verbindung,
) async {
  if (verbindung == null) return;
  final blatt = _PartnerBlatt(verbindung: verbindung);
  if (MediaQuery.sizeOf(context).width >= 600) {
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Flexibel, damit das Blatt scrollt, wenn das Fenster
                // niedrig ist – mit den Gruppen (#724) wurde es länger.
                Flexible(child: blatt),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 12, 12),
                  child: TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(teilenTexte(c).schliessen),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => blatt,
  );
}

class _PartnerBlatt extends StatefulWidget {
  const _PartnerBlatt({required this.verbindung});

  final Serververbindung verbindung;

  @override
  State<_PartnerBlatt> createState() => _PartnerBlattState();
}

class _PartnerBlattState extends State<_PartnerBlatt> {
  List<(String, String, Regel, bool, String?)>? _meine;
  List<(String, String)> _andere = const [];
  String? _neu;
  var _neuMitOrt = false;
  String? _fehler;

  /// Die Familiengruppen, die die Bibliothek sehen (#724): Kennung, Name,
  /// mit Ort – und alle eigenen Gruppen zur Wahl.
  List<(String, String, bool)> _gruppenMit = const [];
  List<Familiengruppe> _gruppen = const [];
  String? _neueGruppe;
  var _neueGruppeMitOrt = false;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    try {
      final (d, k, gruppen) = await (
        widget.verbindung.hole('api/v1/partner'),
        widget.verbindung.hole('api/v1/konten/andere'),
        holeFamiliengruppen(widget.verbindung),
      ).wait;
      if (!mounted) return;
      final meine = [
        for (final x in (d['meine'] as List? ?? const []))
          if (x case {'konto': final konto, 'name': final name})
            (
              '$konto',
              '$name',
              Regel.aus(x.cast<String, Object?>()),
              x['mitOrt'] == true,
              switch (x['gruppe']) {
                {'name': final String n} => n,
                _ => null,
              },
            ),
      ];
      final mit = [
        for (final x in (d['gruppen'] as List? ?? const []))
          if (x case {'id': final id, 'name': final name})
            ('$id', '$name', x['mitOrt'] == true),
      ];
      final schon = {for (final m in meine) m.$1};
      final schonGruppen = {for (final g in mit) g.$1};
      setState(() {
        _meine = meine;
        _gruppenMit = mit;
        _gruppen = gruppen;
        final frei = [
          for (final g in gruppen)
            if (!schonGruppen.contains(g.id)) g.id,
        ];
        if (!frei.contains(_neueGruppe)) _neueGruppe = frei.firstOrNull;
        _andere = [
          for (final x in (k['konten'] as List? ?? const []))
            if (x case {'id': final id, 'name': final name})
              if (!schon.contains('$id')) ('$id', '$name'),
        ];
        _neu = _andere.isEmpty ? null : _andere.first.$1;
        _fehler = null;
      });
    } on ParallelWaitError<dynamic, dynamic> {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
    }
  }

  /// Freigeben (`PUT`), mit [mitOrt] auch den Ort (#463) – allein
  /// geschickt, lässt es die Einschränkung, wie sie ist –, oder aufheben.
  Future<void> _aendere(String methode, String konto, {bool? mitOrt}) async {
    try {
      final r = await widget.verbindung.anfrage(
        methode,
        'api/v1/partner/${_k(konto)}',
        kopf: mitOrt == null ? const {} : {'content-type': 'application/json'},
        inhalt: mitOrt == null
            ? null
            : utf8.encode(jsonEncode({'mitOrt': mitOrt})),
      );
      if (r.statusCode != 204) throw Serverfehler(r.statusCode, r.body);
    } on Serverfehler catch (e) {
      if (mounted) setState(() => _fehler = teilenFehlertext(context, e));
      return;
    } on KeineVerbindung {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
      return;
    }
    await _lade();
  }

  /// Die Gruppe [gruppe] sieht die Bibliothek (`PUT`, mit [mitOrt]) oder
  /// nicht mehr (`DELETE`).
  Future<void> _gruppe(String methode, String gruppe, {bool? mitOrt}) async {
    try {
      await sendeAnGruppen(
        widget.verbindung,
        methode,
        'api/v1/partner/gruppen/${_k(gruppe)}',
        mitOrt == null ? null : {'mitOrt': mitOrt},
      );
    } on Serverfehler catch (e) {
      if (mounted) setState(() => _fehler = teilenFehlertext(context, e));
      return;
    } on KeineVerbindung {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
      return;
    }
    await _lade();
  }

  List<Widget> _gruppenteil(BuildContext context) {
    final t = teilenTexte(context);
    final schon = {for (final g in _gruppenMit) g.$1};
    final frei = [
      for (final g in _gruppen)
        if (!schon.contains(g.id)) g,
    ];
    return [
      const SizedBox(height: 16),
      Text(t.familiengruppen, style: Theme.of(context).textTheme.titleSmall),
      for (final (id, name, mitOrt) in _gruppenMit)
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.familiengruppeTitel(name)),
                  _ortWahl(
                    context,
                    mitOrt,
                    (w) => _gruppe('PUT', id, mitOrt: w),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: t.entfernen,
              icon: const Icon(Icons.close),
              onPressed: () => _gruppe('DELETE', id),
            ),
          ],
        ),
      if (frei.isNotEmpty) ...[
        DropdownButton<String>(
          isExpanded: true,
          value: _neueGruppe,
          items: [
            for (final g in frei)
              DropdownMenuItem(value: g.id, child: Text(g.name)),
          ],
          onChanged: (w) => setState(() => _neueGruppe = w),
        ),
        Row(
          children: [
            Expanded(
              child: _ortWahl(
                context,
                _neueGruppeMitOrt,
                (w) => setState(() => _neueGruppeMitOrt = w),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _neueGruppe == null
                  ? null
                  : () =>
                        _gruppe('PUT', _neueGruppe!, mitOrt: _neueGruppeMitOrt),
              child: Text(t.familiengruppeTeilen),
            ),
          ],
        ),
      ],
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          icon: const Icon(Icons.groups_outlined),
          label: Text(t.familiengruppenVerwalten),
          onPressed: () async {
            await familiengruppenVerwalten(context, widget.verbindung);
            if (mounted) await _lade();
          },
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final meine = _meine;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.bibliothekTeilenTitel,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(t.bibliothekTeilenHinweis),
            const SizedBox(height: 12),
            if (meine == null && _fehler == null)
              const Center(child: CircularProgressIndicator())
            else if (meine != null) ...[
              if (meine.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(t.kontenNiemand),
                ),
              for (final (konto, name, regel, mitOrt, gruppe) in meine)
                if (gruppe != null)
                  // Über eine Familiengruppe (#724): ändern nur dort.
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(name)),
                        Text(
                          t.familiengruppeUeber(gruppe),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name),
                            Text(
                              regel.leer
                                  ? t.partnerGanz
                                  : regelText(context, regel),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            _ortWahl(
                              context,
                              mitOrt,
                              (w) => _aendere('PUT', konto, mitOrt: w),
                            ),
                          ],
                        ),
                      ),
                      // Nur ab einem Tag, nur mit bestimmten Personen (#299).
                      IconButton(
                        tooltip: t.partnerEinschraenken,
                        icon: const Icon(Icons.tune),
                        onPressed: () async {
                          if (await partnerEinschraenken(
                            context,
                            widget.verbindung,
                            konto: konto,
                            name: name,
                            vorher: regel.leer ? null : regel,
                          )) {
                            await _lade();
                          }
                        },
                      ),
                      IconButton(
                        tooltip: t.entfernen,
                        icon: const Icon(Icons.close),
                        onPressed: () => _aendere('DELETE', konto),
                      ),
                    ],
                  ),
              if (_andere.isNotEmpty) ...[
                DropdownButton<String>(
                  isExpanded: true,
                  value: _neu,
                  items: [
                    for (final (id, name) in _andere)
                      DropdownMenuItem(value: id, child: Text(name)),
                  ],
                  onChanged: (w) => setState(() => _neu = w),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _ortWahl(
                        context,
                        _neuMitOrt,
                        (w) => setState(() => _neuMitOrt = w),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _neu == null
                          ? null
                          : () => _aendere('PUT', _neu!, mitOrt: _neuMitOrt),
                      child: Text(t.kontenTeilenKnopf),
                    ),
                  ],
                ),
              ] else if (meine.isEmpty)
                Text(t.kontenKeineAnderen),
              ..._gruppenteil(context),
              const SizedBox(height: 12),
              Text(
                t.kontenOrtHinweis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_fehler case final f?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  f,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
