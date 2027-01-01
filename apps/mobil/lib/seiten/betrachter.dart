import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/gesichtsuebersicht.dart';
import 'package:kern/services/zuletzt.dart' show zuletztAngesehenAb;
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../bilder.dart';
import '../fernseher.dart';
import '../hdr.dart';
import '../formate.dart';
import '../l10n/app_localizations.dart';
import '../lokal/geraetefoto.dart';
import '../app_sperre.dart';
import '../sitzung.dart';
import 'angaben.dart';
import 'als_jpeg.dart';
import 'diashow.dart';
import 'entwickeln.dart';
import 'gesichter.dart';
import 'gesichtsebene.dart';
import 'loeschen.dart';
import 'videospieler.dart';
import 'weitergabe.dart';

/// Der Weg in den Betrachter: durchsichtig, damit beim Wischen nach unten
/// das Raster dahinter erscheint, und mit einer Blende statt eines Schubs
/// von der Seite – wie in Immich.
Route<void> betrachterWeg(Widget seite) => PageRouteBuilder<void>(
  opaque: false,
  barrierColor: Colors.transparent,
  transitionDuration: const Duration(milliseconds: 180),
  reverseTransitionDuration: const Duration(milliseconds: 160),
  pageBuilder: (_, _, _) => seite,
  transitionsBuilder: (_, animation, _, kind) =>
      FadeTransition(opacity: animation, child: kind),
);

/// Eine Aufnahme nach der anderen: wischen, zoomen, abspielen – und das
/// Wenige, was man am Telefon tut: Favorit, Teilen, Angaben, Papierkorb.
///
/// Wie in Immich: nach unten wischen schliesst (das Bild folgt dem Finger,
/// der Hintergrund wird durchsichtig), nach oben wischen zeigt die Angaben.
/// Ist das Bild vergrössert, gehört das Wischen dem Verschieben.
class Betrachter extends StatefulWidget {
  const Betrachter({
    super.key,
    required this.sitzung,
    required this.zeilen,
    required this.start,
    this.imPapierkorb = false,
    this.gast = false,
  });

  final Sitzung sitzung;
  final List<Rasterzeile> zeilen;
  final int start;

  /// Die Gastansicht (#696, `gastansicht.dart`): nur wischen, zoomen und
  /// abspielen – keine Leiste, kein Infoblatt, kein Teilen, Löschen oder
  /// Bearbeiten, und Wischen nach oben oder unten tut nichts. Beendet wird
  /// sie über den Knopf mit dem Schloss; die Gerätesperre fragt der
  /// Rahmen um sie herum ab.
  final bool gast;

  /// Die Aufnahmen liegen im Papierkorb: zurückholen statt Favorit und
  /// Papierkorb.
  final bool imPapierkorb;

  @override
  State<Betrachter> createState() => _BetrachterState();
}

class _BetrachterState extends State<Betrachter> {
  late final _seiten = PageController(initialPage: widget.start);
  late int _index = widget.start;
  final _daten = <String, AssetData>{};
  var _leiste = true;

  // Woher jedes Foto kommt (siehe [_quelle]); fertige stehen in [_quellen],
  // damit eine Seite ihr vorgeladenes Bild schon im ersten Bild zeigt.
  final _quellen = <String, Bildquelle>{};
  final _suchen = <String, Future<Bildquelle?>>{};
  late final _geraet = switch (widget.sitzung.sicherung) {
    final d? => Geraetefotos(d),
    null => null,
  };
  Timer? _nachbarnUhr;

  /// „Zuletzt angesehen“ (#764): erst nach [zuletztAngesehenAb] auf
  /// demselben Foto – wer durchwischt, hat die dazwischen nicht angesehen.
  Timer? _verlaufUhr;

  // Das senkrechte Wischen: wie weit der Finger gezogen hat, ob er gerade
  // zieht (dann folgt das Bild ohne Verzögerung) und ob das Bild
  // vergrössert ist (dann wischt niemand).
  var _zug = 0.0;
  var _zieht = false;
  var _gezoomt = false;

  // Gesichtsrahmen über dem Foto (Issue #190): eingeblendet bleiben sie
  // beim Blättern; beim Aufziehen gehört der Finger dem Rahmen, nicht dem
  // Zoomen und Blättern. [_gesichtsstand] lädt sie nach einer Änderung neu.
  var _gesichter = false;
  var _aufziehen = false;
  var _gesichtsstand = 0;

  // Die Gesichter des gezeigten Fotos – für die Zahlen im Menü (#192).
  List<FaceData> _hier = const [];
  String? _hierVon;

  AppDatabase get _db => widget.sitzung.db;

  Future<void> _zaehle() async {
    final id = _aktuell;
    final f = await _db.facesForAsset(id);
    if (!mounted || id != _aktuell) return;
    setState(() {
      _hier = f;
      _hierVon = id;
    });
  }

  /// Nach einer Änderung an den Gesichtern: Rahmen und Zahlen neu.
  void _gesichterNeu() {
    setState(() => _gesichtsstand++);
    _zaehle();
  }

  @override
  void initState() {
    super.initState();
    _zaehle();
    _planeNachbarn();
    _planeVerlauf();
  }

  /// Nicht in der Gastansicht (#696), nicht im Papierkorb und nie für
  /// ein gesperrtes Foto.
  void _planeVerlauf() {
    _verlaufUhr?.cancel();
    final s = widget.sitzung;
    if (widget.gast || widget.imPapierkorb || s.inGastansicht) return;
    final z = widget.zeilen[_index];
    if (z.isLocked) return;
    _verlaufUhr = Timer(zuletztAngesehenAb, () {
      if (mounted && _aktuell == z.id) unawaited(s.merkeAngesehen(z.id));
    });
  }

  Future<AssetData?> _lade(String id) async {
    final schon = _daten[id];
    if (schon != null) return schon;
    final a = await _db.assetById(id);
    if (a != null) _daten[id] = a;
    return a;
  }

  /// Nach dem Entwickeln (oder Zurücksetzen): die Angaben und die
  /// Bildquelle von [id] neu holen. Nur die Angaben zu vergessen genügte
  /// nicht – die Quelle stand weiter in [_suchen] und [_quellen] und zeigte
  /// die alte Fassung, bis der Betrachter neu geöffnet wurde.
  void _vergiss(String id) {
    _daten.remove(id);
    _quellen.remove(id);
    _suchen.remove(id);
  }

  /// Woher das Foto [id] kommt: vom Telefon, wenn es dort liegt (#330),
  /// sonst vom Server.
  Future<Bildquelle?> _quelle(String id) => _suchen[id] ??= _suche(id);

  Future<Bildquelle?> _suche(String id) async {
    final a = await _lade(id);
    if (a == null || !mounted) return null;
    final seite = MediaQuery.sizeOf(context);
    final dichte = MediaQuery.devicePixelRatioOf(context);
    final kante = (seite.longestSide * dichte).ceil();
    final lokal = await _geraet?.quelle(a, kante);
    final q = lokal ?? bildquelleVomServer(widget.sitzung.paths, a);
    _quellen[id] = q;
    return q;
  }

  /// Die Nachbarn vorladen (#331), sobald die Seite einen Moment steht –
  /// wer durchwischt, soll nicht jedes Foto laden, an dem er vorbeikommt.
  void _planeNachbarn() {
    _nachbarnUhr?.cancel();
    _nachbarnUhr = Timer(const Duration(milliseconds: 250), _ladeNachbarn);
  }

  Future<void> _ladeNachbarn() async {
    final von = _index;
    for (final i in [von + 1, von - 1]) {
      if (i < 0 || i >= widget.zeilen.length) continue;
      final z = widget.zeilen[i];
      if (z.type != 'IMAGE') continue;
      final q = await _quelle(z.id);
      if (!mounted || von != _index) return;
      if (q == null) continue;
      // Fehlt das Netz, zeigt die Seite es selbst an.
      unawaited(precacheImage(q.ansicht, context, onError: (_, _) {}));
    }
  }

  @override
  void dispose() {
    _nachbarnUhr?.cancel();
    _verlaufUhr?.cancel();
    _seiten.dispose();
    super.dispose();
  }

  String get _aktuell => widget.zeilen[_index].id;

  Future<void> _favorit() async {
    final a = await _lade(_aktuell);
    if (a == null) return;
    await _db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite));
    _daten.remove(a.id);
    await _lade(a.id);
    if (mounted) setState(() {});
  }

  Future<void> _teile() async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final a = await _lade(_aktuell);
    if (a == null) return;
    // Aus einer Privatzone ohne Ort (#542, siehe [Weitergabe]); ein Video
    // von dort bleibt hier.
    final weitergabe = Weitergabe(widget.sitzung);
    final privat = await weitergabe.inPrivatzone(a);
    if (privat && a.type != 'IMAGE') {
      bote.showSnackBar(SnackBar(content: Text(t.teilenPrivatzoneVideo)));
      return;
    }
    // Ein Foto: Original oder als JPEG – wie „Herunterladen“ im Browser
    // (#210). Ein Video geht gleich als Original.
    if (a.type != 'VIDEO') {
      if (!mounted) return;
      final art = await frageTeilart(
        context,
        mitFotos: true,
        mitVideos: false,
        privatzone: privat,
      );
      if (art == null) return;
      if (!art.original) {
        bote.showSnackBar(SnackBar(content: Text(t.teilenWandelt)));
        try {
          await teileAlsJpeg(widget.sitzung, [
            (id: a.id, name: a.originalFileName, video: false),
          ], art.kante);
          bote.hideCurrentSnackBar();
          unawaited(widget.sitzung.merkeGeteilt([a.id]));
        } catch (_) {
          bote
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(t.betrachterNichtGeladen)));
        }
        return;
      }
    }
    bote.showSnackBar(SnackBar(content: Text(t.betrachterLaedtOriginal)));
    try {
      final w = await weitergabe.datei(a);
      bote.hideCurrentSnackBar();
      await teileDateien([XFile(w.datei.path)], [w.name]);
      unawaited(widget.sitzung.merkeGeteilt([a.id]));
    } on OrtNichtEntfernbar {
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.teilenPrivatzoneVideo)));
    } catch (_) {
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.betrachterNichtGeladen)));
    }
  }

  Future<void> _papierkorb() async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final id = _aktuell;
    // Liegt das Foto auch in Apple Fotos / der Galerie, darf es dort mit
    // gehen (#205).
    final telefon = await aufDemTelefon(widget.sitzung, [id]);
    if (!mounted) return;
    final auchTelefon = await fragePapierkorb(
      context,
      sitzung: widget.sitzung,
      titel: t.betrachterPapierkorbTitel,
      text: t.betrachterPapierkorbText,
      knopf: t.betrachterPapierkorb,
      telefon: telefon,
    );
    if (auchTelefon == null) return;
    await _db.fuehreAus(InDenPapierkorb([id]));
    if (telefon != null && auchTelefon) {
      await loescheVomTelefon(bote, t, widget.sitzung, telefon);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _zurueckholen() async {
    await _db.fuehreAus(AusDemPapierkorb([_aktuell]));
    if (mounted) Navigator.of(context).pop();
  }

  /// In den Angaben lassen sich Gesichter benennen: danach Rahmen und
  /// Zahlen im Menü neu (#454).
  Future<void> _angaben() async {
    await zeigeAngaben(context, widget.sitzung, _aktuell);
    if (mounted) _gesichterNeu();
  }

  /// Die unbenannten Gesichter von [id], wie sie **jetzt** in der Kopie
  /// stehen – nicht wie beim letzten Zählen (#454): Inzwischen kann eines
  /// benannt sein (in den Angaben, auf einem anderen Gerät), und die
  /// Aktionen unten träfen sonst ein benanntes Gesicht.
  Future<List<FaceData>> _unbenannteVon(String id) async => [
    for (final f in await _db.facesForAsset(id))
      if (f.personId == null) f,
  ];

  /// Die unbenannten Gesichter dieses Fotos auf einmal ignorieren – wie
  /// im Menü der Gesichtsansicht am Rechner (#192).
  Future<void> _unbenannteIgnorieren() async {
    final ids = [
      for (final f in await _unbenannteVon(_aktuell))
        if (!f.isIgnored) f.id,
    ];
    if (ids.isNotEmpty) await _db.fuehreAus(GesichterBeiseitelegen(ids, true));
    if (mounted) _gesichterNeu();
  }

  /// … oder löschen, auch die beiseitegelegten – für ein Bild, auf dem die
  /// Erkennung lauter Fehlgriffe gefunden hat.
  Future<void> _unbenannteLoeschen() async {
    final t = AppTexte.of(context);
    final id = _aktuell;
    final vorher = await _unbenannteVon(id);
    if (!mounted) return;
    if (vorher.isEmpty) {
      _gesichterNeu();
      return;
    }
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(t.betrachterUnbenannteLoeschenFrage(vorher.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.gesichterLoeschen),
          ),
        ],
      ),
    );
    if (ja != true) return;
    // Während die Frage stand, kann eines benannt worden sein.
    final gefragt = {for (final f in vorher) f.id};
    final ids = [
      for (final f in await _unbenannteVon(id))
        if (gefragt.contains(f.id)) f.id,
    ];
    if (ids.isNotEmpty) await _db.fuehreAus(GesichterLoeschen(ids));
    if (mounted) _gesichterNeu();
  }

  /// Ein Foto, auf dem jeder Durchlauf neue „Gesichter" findet – eine
  /// Gemäldewand, ein Plakat –, von der Suche ausnehmen oder zurückholen
  /// (wie am Rechner und im Browser). Was schon erkannt ist, bleibt; die
  /// Ausnahme gilt dem Suchen.
  Future<void> _gesichtssucheUmschalten() async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final a = await _lade(_aktuell);
    if (a == null) return;
    final aus = !a.faceScanExcluded;
    await _db.fuehreAus(GesichtssucheAusnehmen(a.id, aus));
    _daten.remove(a.id);
    await _lade(a.id);
    if (!mounted) return;
    setState(() {});
    bote
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            aus
                ? t.betrachterNichtMehrDurchsuchtHinweis
                : t.betrachterWiederDurchsuchtHinweis,
          ),
        ),
      );
  }

  Future<void> _gesichtGetippt(GesichtAufAufnahme g) async {
    final t = AppTexte.of(context);
    await benenneGesichter(
      context,
      widget.sitzung,
      titel: g.person?.name ?? t.gesichterWerIstDas,
      gesichter: [g.gesicht],
      person: g.person,
    );
    if (mounted) _gesichterNeu();
  }

  /// Bestätigt eine automatische Zuordnung (PER-074): dieselbe Person
  /// noch einmal zugeordnet, das nimmt die Kennzeichnung weg.
  Future<void> _gesichtBestaetigen(GesichtAufAufnahme g) async {
    final person = g.person;
    if (person == null) return;
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    await widget.sitzung.db.fuehreAus(
      GesichterZuordnen([g.gesicht.id], person.id),
    );
    bote
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t.gesichtAutomatischBestaetigt)));
    if (mounted) _gesichterNeu();
  }

  Future<void> _rahmenGezogen(Rect kasten) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    // Eine stehende Meldung gleich ersetzen, nicht dahinter einreihen.
    bote.hideCurrentSnackBar();
    if (kasten.width < 0.01 || kasten.height < 0.01) {
      bote.showSnackBar(SnackBar(content: Text(t.betrachterRahmenZuKlein)));
      return;
    }
    setState(() => _aufziehen = false);
    FaceData? neu;
    try {
      neu = await gesichtAmServerAnlegen(widget.sitzung, _aktuell, kasten);
    } catch (_) {
      neu = null;
    }
    if (!mounted) return;
    _gesichterNeu();
    if (neu == null) {
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.betrachterGesichtFehler)));
      return;
    }
    // Gleich benennen – wie am Rechner, wo die Person zuerst gefragt wird.
    await benenneGesichter(
      context,
      widget.sitzung,
      titel: t.gesichterWerIstDas,
      gesichter: [neu],
    );
    if (mounted) _gesichterNeu();
  }

  void _zugWeiter(DragUpdateDetails d) => setState(() {
    _zieht = true;
    _zug += d.delta.dy;
  });

  void _zugEnde(DragEndDetails d) {
    final tempo = d.primaryVelocity ?? 0;
    final runter = _zug > 110 || tempo > 900;
    final hoch = _zug < -50 || tempo < -700;
    setState(() {
      _zieht = false;
      if (!runter) _zug = 0;
    });
    if (runter) {
      Navigator.of(context).pop();
    } else if (hoch) {
      _angaben();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final zeile = widget.zeilen[_index];
    final favorit = _daten[zeile.id]?.isFavorite ?? zeile.isFavorite;
    final hier = _hierVon == zeile.id ? _hier : const <FaceData>[];
    final offene = hier.where((f) => f.personId == null && !f.isIgnored).length;
    final unbenannte = hier.where((f) => f.personId == null).length;
    // Nach unten folgt das Bild dem Finger und wird kleiner; nach oben nur
    // ein Stück, als Andeutung, dass dort etwas kommt.
    final verschiebung = _zug > 0 ? _zug : _zug * 0.25;
    final anteil = (_zug / 400).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 1 - anteil * 0.85),
      extendBodyBehindAppBar: true,
      // Zum Beenden nur ein Schloss – es fragt über den Rahmen nach der
      // Gerätesperre (#696).
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: widget.gast && _leiste
          ? FloatingActionButton.small(
              tooltip: t.gastBeenden,
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              elevation: 0,
              onPressed: () => Navigator.maybePop(context),
              child: const Icon(Icons.lock_outline),
            )
          : null,
      appBar: _leiste && _zug == 0 && !widget.gast
          ? AppBar(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              // Vier Knöpfe rechts lassen wenig Platz: Datum in kleinerer
              // Schrift, damit es nicht abgeschnitten wird.
              titleTextStyle: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: Colors.white),
              titleSpacing: 0,
              // Kurz wie im Browser („12.09.2026“) – rechts stehen fünf
              // Knöpfe.
              title: Text(
                zeile.datierung != null
                    ? datierungstext(
                        zeile.datierung!,
                        Localizations.localeOf(context).toLanguageTag(),
                      )
                    : datumMittel(
                        Localizations.localeOf(context).toLanguageTag(),
                      ).format(zeile.fileCreatedAt.toLocal()),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              actions: [
                if (!widget.imPapierkorb)
                  IconButton(
                    tooltip: t.betrachterFavorit,
                    icon: Icon(
                      favorit ? Icons.favorite : Icons.favorite_border,
                    ),
                    onPressed: _favorit,
                  ),
                IconButton(
                  tooltip: t.betrachterTeilen,
                  icon: const Icon(Icons.share_outlined),
                  onPressed: _teile,
                ),
                IconButton(
                  tooltip: t.betrachterAngaben,
                  icon: const Icon(Icons.info_outline),
                  onPressed: _angaben,
                ),
                // Weniger Häufiges im Menü – oben ist kein Platz mehr,
                // ohne das Datum abzuschneiden (wie Immich).
                PopupMenuButton<String>(
                  tooltip: t.betrachterMehr,
                  onSelected: (w) async {
                    switch (w) {
                      case 'entwickeln':
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => Entwickeln(
                              sitzung: widget.sitzung,
                              id: zeile.id,
                            ),
                          ),
                        );
                        // Sonst zeigte der Betrachter weiter die alte Fassung.
                        _vergiss(zeile.id);
                        if (mounted) setState(() {});
                      case 'gesichter':
                        setState(() {
                          _gesichter = !_gesichter;
                          if (!_gesichter) _aufziehen = false;
                        });
                        if (_gesichter) _zaehle();
                      case 'aufziehen':
                        setState(() {
                          _gesichter = true;
                          _aufziehen = true;
                          _leiste = true;
                        });
                      case 'ausnehmen':
                        await _gesichtssucheUmschalten();
                      case 'unbenannteIgnorieren':
                        await _unbenannteIgnorieren();
                      case 'unbenannteLoeschen':
                        await _unbenannteLoeschen();
                      case 'diashow':
                        final i = await zeigeDiashow(
                          context,
                          widget.sitzung,
                          widget.zeilen,
                          ab: _index,
                        );
                        if (i != null && i >= 0 && mounted) {
                          _seiten.jumpToPage(i);
                        }
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'diashow',
                      child: ListTile(
                        leading: const Icon(Icons.slideshow_outlined),
                        title: Text(t.diashowAbHier),
                      ),
                    ),
                    if (zeile.type != 'VIDEO') ...[
                      PopupMenuItem(
                        value: 'gesichter',
                        child: ListTile(
                          leading: Icon(
                            _gesichter
                                ? Icons.face_retouching_off_outlined
                                : Icons.face_outlined,
                          ),
                          title: Text(
                            _gesichter
                                ? t.betrachterGesichterAus
                                : t.betrachterGesichterZeigen,
                          ),
                        ),
                      ),
                      if (!widget.imPapierkorb)
                        PopupMenuItem(
                          value: 'aufziehen',
                          child: ListTile(
                            leading: const Icon(Icons.crop_free_rounded),
                            title: Text(t.betrachterGesichtAufziehen),
                          ),
                        ),
                      // Wie im Browser nur bei eingeblendeten Rahmen: Dort
                      // sieht man, was die Erkennung gefunden hat.
                      if (_gesichter && !widget.imPapierkorb) ...[
                        PopupMenuItem(
                          value: 'unbenannteIgnorieren',
                          enabled: offene > 0,
                          child: ListTile(
                            leading: const Icon(Icons.visibility_off_outlined),
                            title: Text(
                              t.betrachterUnbenannteIgnorieren(offene),
                            ),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'unbenannteLoeschen',
                          enabled: unbenannte > 0,
                          child: ListTile(
                            leading: const Icon(Icons.delete_sweep_outlined),
                            title: Text(
                              t.betrachterUnbenannteLoeschen(unbenannte),
                            ),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'ausnehmen',
                          child: ListTile(
                            leading: Icon(
                              (_daten[zeile.id]?.faceScanExcluded ?? false)
                                  ? Icons.person_search_outlined
                                  : Icons.search_off_outlined,
                            ),
                            title: Text(
                              (_daten[zeile.id]?.faceScanExcluded ?? false)
                                  ? t.betrachterWiederDurchsuchen
                                  : t.betrachterNichtMehrDurchsuchen,
                            ),
                          ),
                        ),
                      ],
                    ],
                    if (!widget.imPapierkorb && zeile.type != 'VIDEO')
                      PopupMenuItem(
                        value: 'entwickeln',
                        child: ListTile(
                          leading: const Icon(Icons.tune),
                          title: Text(t.entwTitel),
                        ),
                      ),
                  ],
                ),
                if (widget.imPapierkorb)
                  IconButton(
                    tooltip: t.auswahlZurueckholen,
                    icon: const Icon(Icons.restore_from_trash_outlined),
                    onPressed: _zurueckholen,
                  )
                else
                  IconButton(
                    tooltip: t.betrachterPapierkorb,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _papierkorb,
                  ),
              ],
            )
          : null,
      bottomNavigationBar: _aufziehen
          ? Material(
              color: Colors.black87,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.betrachterAufziehenHinweis,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _aufziehen = false),
                        child: Text(t.abbrechen),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
      body: GestureDetector(
        onTap: _aufziehen ? null : () => setState(() => _leiste = !_leiste),
        onVerticalDragUpdate: _gezoomt || _aufziehen || widget.gast
            ? null
            : _zugWeiter,
        onVerticalDragEnd: _gezoomt || _aufziehen || widget.gast
            ? null
            : _zugEnde,
        child: AnimatedContainer(
          duration: _zieht ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transformAlignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(0, verschiebung, 0, 1)
            ..scaleByDouble(1 - anteil * 0.3, 1 - anteil * 0.3, 1, 1),
          child: PhotoViewGallery.builder(
            pageController: _seiten,
            scrollPhysics: _aufziehen
                ? const NeverScrollableScrollPhysics()
                : null,
            itemCount: widget.zeilen.length,
            backgroundDecoration: const BoxDecoration(
              color: Colors.transparent,
            ),
            scaleStateChangedCallback: (zustand) => setState(
              () => _gezoomt = zustand != PhotoViewScaleState.initial,
            ),
            onPageChanged: (i) {
              setState(() {
                _index = i;
                _gezoomt = false;
              });
              _zaehle();
              _planeNachbarn();
              _planeVerlauf();
            },
            loadingBuilder: (_, _) => const Center(
              child: CircularProgressIndicator(color: Colors.white54),
            ),
            builder: (context, i) {
              final z = widget.zeilen[i];
              if (z.type == 'VIDEO') {
                return PhotoViewGalleryPageOptions.customChild(
                  disableGestures: true,
                  child: _VideoSeite(
                    sitzung: widget.sitzung,
                    id: z.id,
                    lade: _lade,
                  ),
                );
              }
              return PhotoViewGalleryPageOptions.customChild(
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 4,
                disableGestures: _aufziehen,
                child: _BildSeite(
                  sitzung: widget.sitzung,
                  zeile: z,
                  lade: _lade,
                  quelle: _quelle,
                  fertig: _quellen[z.id],
                  gezoomt: _gezoomt && i == _index,
                  aktuell: i == _index,
                  ebene: _gesichter
                      ? Gesichtsebene(
                          sitzung: widget.sitzung,
                          zeile: z,
                          stand: _gesichtsstand,
                          aufziehen: _aufziehen && i == _index,
                          beiTipp: _gesichtGetippt,
                          beiRahmen: _rahmenGezogen,
                          beiBestaetigen: _gesichtBestaetigen,
                        )
                      : null,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Ein Foto: zuerst die Miniatur, dann das Bild, das der Desktop zeigt
/// (restauriert, entwickelt, Vorschau oder Original), und darüber die volle
/// Auflösung, sobald sie da ist (#256).
///
/// Ein Live Photo trägt unten links „LIVE“: Halten auf dem Bild (oder ein
/// Tipp auf die Marke) spielt den Bewegungsteil an seiner Stelle, wie im
/// Browser und in der Schwebevorschau des Rechners.
class _BildSeite extends StatefulWidget {
  const _BildSeite({
    required this.sitzung,
    required this.zeile,
    required this.lade,
    required this.quelle,
    this.fertig,
    this.gezoomt = false,
    this.aktuell = false,
    this.ebene,
  });

  final Sitzung sitzung;
  final Rasterzeile zeile;
  final Future<AssetData?> Function(String id) lade;

  /// Woher das Foto kommt – schon bekannt in [fertig].
  final Future<Bildquelle?> Function(String id) quelle;
  final Bildquelle? fertig;

  /// Ob das Foto gerade vergrössert ist – dann wird es bis [zoomKante] dekodiert,
  /// sonst auf höchstens [betrachterKante] Punkte.
  final bool gezoomt;

  /// Ob es die Seite ist, die man gerade sieht – nur dort kommt die
  /// HDR-Ansicht darüber (#669).
  final bool aktuell;

  /// Über dem Bild, mit ihm gezoomt – die Gesichtsrahmen (Issue #190).
  final Widget? ebene;

  @override
  State<_BildSeite> createState() => _BildSeiteState();
}

class _BildSeiteState extends State<_BildSeite> {
  VideoPlayerController? _live;
  var _laedt = false;
  var _lauf = 0;

  /// Ob die volle Auflösung kommt, ohne dass jemand zoomt: nur, wenn die
  /// Vorschau für diesen Bildschirm zu klein ist (#332) – bei Vorschauen
  /// von vor 3.60, solange der Server sie nicht erneuert hat. Und erst,
  /// wenn das Foto einen Moment steht: Wer durchwischt, soll den Server
  /// nicht jedes Foto wandeln lassen, an dem er vorbeikommt.
  var _vollAn = false;
  Timer? _vollUhr;

  /// Das Original für die HDR-Ansicht (#669); `null` heisst: nur Flutter,
  /// wie bisher.
  String? _hdrPfad;
  var _hdrLauf = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_hdrPruefen());
  }

  @override
  void didUpdateWidget(covariant _BildSeite alt) {
    super.didUpdateWidget(alt);
    if (widget.aktuell != alt.aktuell || widget.zeile.id != alt.zeile.id) {
      unawaited(_hdrPruefen());
    }
  }

  /// Ob die native HDR-Ansicht über dieses Foto kommt: mit „HDR anzeigen“
  /// auf einem HDR-Bildschirm, auf der sichtbaren Seite, für ein Foto,
  /// dessen Original eine Gain Map trägt und das weder entwickelt noch
  /// restauriert ist (`hdrFassung`). Erst, wenn das Foto einen Moment
  /// steht: Wer durchwischt, lädt nicht jedes Original.
  Future<void> _hdrPruefen() async {
    final lauf = ++_hdrLauf;
    String? pfad;
    if (Hdr.moeglich &&
        widget.aktuell &&
        widget.zeile.hdr &&
        widget.sitzung.hdrAnzeigen) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted || lauf != _hdrLauf) return;
      try {
        final a = await widget.lade(widget.zeile.id);
        if (a != null &&
            hdrFassung(a) &&
            !a.isLocked &&
            await Hdr.bildschirmKann()) {
          pfad = (await widget.sitzung.paths.bereit(a.relativePath)).path;
        }
      } catch (_) {
        // Ohne Original (offline) bleibt es beim Bild von Flutter.
      }
    }
    if (!mounted || lauf != _hdrLauf || pfad == _hdrPfad) return;
    setState(() => _hdrPfad = pfad);
  }

  ImageStream? _strom;
  ImageStreamListener? _hoerer;

  /// Hört einmal zu, wie gross [q] tatsächlich ankommt.
  void _pruefeGroesse(Bildquelle q) {
    if (q.voll == null || _strom != null) return;
    final strom = q.ansicht.resolve(createLocalImageConfiguration(context));
    final hoerer = ImageStreamListener((info, _) {
      if (!mounted) return;
      final m = MediaQuery.of(context);
      final schirm = m.size * m.devicePixelRatio;
      if (reichtFuer(info.image.width, info.image.height, schirm)) return;
      _vollUhr ??= Timer(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _vollAn = true);
      });
    });
    _strom = strom;
    _hoerer = hoerer;
    strom.addListener(hoerer);
  }

  Future<void> _liveAn() async {
    final partner = widget.zeile.linkedAssetId;
    if (partner == null || _laedt || _live != null) return;
    final lauf = ++_lauf;
    setState(() => _laedt = true);
    try {
      final a = await widget.lade(partner);
      if (a == null) return;
      final c = await videospieler(
        widget.sitzung,
        a,
        abgebrochen: () => !mounted || lauf != _lauf,
      );
      if (!mounted || lauf != _lauf) {
        await c.dispose();
        return;
      }
      c.addListener(() {
        if (c.value.isCompleted && identical(_live, c)) _liveAus();
      });
      await c.play();
      // Während play() losgelassen oder die Seite verlassen (#595): Sonst
      // lief das Video bis zum Ende weiter, oder der Spieler wurde nie
      // freigegeben – setState warf, und das catch schluckte es.
      if (!mounted || lauf != _lauf) {
        await c.dispose();
        return;
      }
      setState(() => _live = c);
    } catch (_) {
      // Ohne Bewegungsteil bleibt das Foto stehen.
    } finally {
      if (mounted && lauf == _lauf) setState(() => _laedt = false);
    }
  }

  void _liveAus() {
    _lauf++;
    final c = _live;
    _live = null;
    _laedt = false;
    if (mounted) setState(() {});
    c?.dispose();
  }

  @override
  void dispose() {
    _vollUhr?.cancel();
    if (_hoerer case final h?) _strom?.removeListener(h);
    _lauf++;
    _live?.dispose();
    super.dispose();
  }

  ImageProvider _bemessen(ImageProvider bild) => ResizeImage(
    bild,
    width: betrachterKante,
    height: betrachterKante,
    policy: ResizeImagePolicy.fit,
    allowUpscaling: false,
  );

  @override
  Widget build(BuildContext context) {
    final zeile = widget.zeile;
    final miniatur = zeile.thumbnailRelativePath == null
        ? const SizedBox.shrink()
        : Image(
            image: BibliotheksBild(
              widget.sitzung.paths,
              zeile.thumbnailRelativePath!,
            ),
            fit: BoxFit.contain,
          );
    final bild = FutureBuilder<Bildquelle?>(
      future: widget.quelle(zeile.id),
      initialData: widget.fertig,
      builder: (context, snap) {
        final q = snap.data;
        if (q == null) return Center(child: miniatur);
        _pruefeGroesse(q);
        // Darüber die volle Auflösung, beim Zoomen bis [zoomKante].
        // Bis sie da ist – und ohne Netz – bleibt die Ansicht darunter
        // stehen; ein Stapel statt eines Wechsels, damit dabei nichts
        // aufblitzt.
        final oben = widget.gezoomt ? q.zoom : (_vollAn ? q.voll : null);
        return Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: q.ansicht,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              frameBuilder: (context, kind, frame, sofort) =>
                  frame == null && !sofort ? Center(child: miniatur) : kind,
              errorBuilder: (_, _, _) => Center(child: miniatur),
            ),
            if (oben != null)
              Image(
                image: widget.gezoomt
                    ? begrenzt(oben, zoomKante)
                    : _bemessen(oben),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            // HDR (#669): ungezoomt dasselbe Foto als EDR darüber – nicht
            // unter Gesichtsrahmen, die am Bild von Flutter ausgerichtet
            // sind.
            if (_hdrPfad case final pfad?
                when !widget.gezoomt && widget.ebene == null)
              HdrBild(key: ValueKey(pfad), pfad: pfad),
          ],
        );
      },
    );
    final ebene = widget.ebene;
    if (zeile.linkedAssetId == null) {
      return ebene == null
          ? bild
          : Stack(fit: StackFit.expand, children: [bild, ebene]);
    }
    final live = _live;
    final aktiv = live != null || _laedt;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onLongPressStart: (_) => _liveAn(),
          onLongPressEnd: (_) => _liveAus(),
          child: bild,
        ),
        if (live != null)
          IgnorePointer(
            child: Center(
              child: AspectRatio(
                aspectRatio: live.value.aspectRatio,
                child: VideoPlayer(live),
              ),
            ),
          ),
        ?ebene,
        Positioned(
          left: 16,
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
          child: Semantics(
            button: true,
            label: AppTexte.of(context).betrachterLiveAbspielen,
            child: GestureDetector(
              onTap: aktiv ? _liveAus : _liveAn,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: aktiv ? Colors.white : Colors.black38,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white70, width: 1.5),
                ),
                child: Text(
                  'LIVE',
                  style: TextStyle(
                    color: aktiv ? Colors.black : Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ein Video: spielt vom Server mit Teilabruf, ohne es erst ganz zu laden;
/// liegt es schon hier, von hier.
///
/// Läuft das Original nicht an, stockt es oder scheitert der Spieler, kommt
/// die leichte Fassung des Servers (#393, #395). Bis 0.19.4 blieb die Seite
/// dann schwarz: Der Spieler hatte sich bereit gemeldet, und auf das, was
/// danach geschah, achtete niemand.
class _VideoSeite extends StatefulWidget {
  const _VideoSeite({
    required this.sitzung,
    required this.id,
    required this.lade,
  });

  final Sitzung sitzung;
  final String id;
  final Future<AssetData?> Function(String id) lade;

  @override
  State<_VideoSeite> createState() => _VideoSeiteState();
}

class _VideoSeiteState extends State<_VideoSeite> {
  VideoPlayerController? _spieler;
  AssetData? _aufnahme;
  var _fehler = false;
  var _wandelt = false;

  /// Ob der Nutzer angehalten hat. Nicht aus [VideoPlayerValue.isPlaying]:
  /// Das ist unter Android auch beim Puffern falsch (#395).
  var _angehalten = false;

  /// Die leichte Fassung wird gerade geholt, oder es gibt keine.
  var _holtLeichte = false;
  var _ohneLeichte = false;

  /// Ob das Video vom Server über eine Fernsehadresse kommt, damit ein
  /// Apple TV es abholen kann (AirPlay, #542).
  var _fuerFernseher = false;
  final _stillstand = Stillstand();
  Timer? _wache;
  late final VoidCallback _sperreAus;

  @override
  void initState() {
    super.initState();
    // Hinter der Sperre kein Ton (#385); weiter geht es mit einem Tipp.
    _sperreAus = beimVerdecken(widget.sitzung.appSperre, () {
      if (!mounted) return;
      setState(() => _angehalten = true);
      _spieler?.pause();
    });
    _starte();
  }

  Future<void> _starte() async {
    final a = await widget.lade(widget.id);
    if (!mounted) return;
    if (a == null) {
      setState(() => _fehler = true);
      return;
    }
    _aufnahme = a;
    // Läuft AirPlay schon, gibt iOS dem Apple TV gleich dieses Video.
    _fuerFernseher = await Fernseher.verbunden();
    if (!mounted) return;
    try {
      final spieler = await videospieler(
        widget.sitzung,
        a,
        fuerFernseher: _fuerFernseher,
        wandelt: () {
          if (mounted) setState(() => _wandelt = true);
        },
        abgebrochen: () => !mounted,
      );
      await _zeige(spieler);
    } catch (_) {
      if (mounted) setState(() => _fehler = true);
    }
  }

  /// Zeigt [s] statt des bisherigen Spielers, ab [ab]; hatte der Nutzer
  /// angehalten, bleibt es angehalten.
  Future<void> _zeige(
    VideoPlayerController s, {
    Duration ab = Duration.zero,
  }) async {
    try {
      if (!mounted) throw StateError('weg');
      if (ab > Duration.zero) await s.seekTo(ab);
      if (!_angehalten) await s.play();
      if (!mounted) throw StateError('weg');
    } catch (_) {
      await s.dispose();
      if (mounted) rethrow;
      return;
    }
    final alt = _spieler;
    alt?.removeListener(_hoere);
    setState(() {
      _spieler = s;
      _wandelt = false;
    });
    s.addListener(_hoere);
    _wache ??= Timer.periodic(const Duration(seconds: 1), (_) => _pruefe());
    // Ein Fehler, der schon vor dem Zuhören kam, meldet sich nicht mehr.
    _hoere();
    if (alt != null) {
      // Erst wenn das Bild den neuen Spieler zeigt.
      await WidgetsBinding.instance.endOfFrame;
      await alt.dispose();
    }
  }

  void _hoere() {
    final s = _spieler;
    if (s == null || !s.value.hasError) return;
    s.removeListener(_hoere);
    unawaited(_weiche(s, kaputt: true));
  }

  /// Jede Sekunde: Steht das Original länger als [Stillstand.grenze], ohne
  /// dass jemand angehalten hat – beim Anlaufen oder mittendrin –, kommt
  /// die leichte Fassung.
  void _pruefe() {
    final s = _spieler;
    if (s == null) return;
    final steht = _stillstand.steht(
      s.value,
      angehalten: _angehalten,
      jetzt: DateTime.now(),
    );
    if (steht && !_holtLeichte && !_ohneLeichte && !spieltLeichteFassung(s)) {
      unawaited(_weiche(s));
    }
  }

  /// Vom Original [alt] zur leichten Fassung. Ist es [kaputt], geht es
  /// gleich; sonst läuft es weiter, bis die leichte Fassung bereitliegt,
  /// und sie übernimmt an derselben Stelle. Kommt keine, bleibt das
  /// Original (#395): Bis 0.19.5 wich ein langsames, aber heiles Original
  /// nach sechs Sekunden einer Umwandlung, die auch scheitern konnte, und
  /// zurück ging es nicht.
  Future<void> _weiche(VideoPlayerController alt, {bool kaputt = false}) async {
    // Nicht mitten aus der Benachrichtigung des Spielers heraus entsorgen.
    await Future<void>.delayed(Duration.zero);
    final a = _aufnahme;
    if (!mounted || _spieler != alt || _holtLeichte || a == null) return;
    if (spieltLeichteFassung(alt) || _ohneLeichte) {
      // Auch die leichte Fassung geht nicht – oder es gibt keine.
      setState(() {
        _spieler = null;
        _fehler = true;
      });
      await alt.dispose();
      return;
    }
    _holtLeichte = true;
    setState(() {
      _wandelt = true;
      if (kaputt) _spieler = null;
    });
    if (kaputt) await alt.dispose();
    try {
      final leicht = await videospieler(
        widget.sitzung,
        a,
        leicht: true,
        fuerFernseher: _fuerFernseher,
        abgebrochen: () => !mounted,
      );
      await _zeige(leicht, ab: kaputt ? Duration.zero : alt.value.position);
    } catch (_) {
      _ohneLeichte = true;
      if (mounted) {
        setState(() {
          _wandelt = false;
          if (kaputt) _fehler = true;
        });
      }
    } finally {
      _holtLeichte = false;
    }
  }

  /// Die Liste der AirPlay-Geräte geht auf: Kommt das Video mit dem Token
  /// der App vom Server, wechselt es an derselben Stelle auf eine
  /// Fernsehadresse – das Apple TV holt es selbst (#542). Gibt es keine
  /// (älterer Server), spielt es weiter wie bisher.
  Future<void> _vorDemFernseher() async {
    final s = _spieler, a = _aufnahme;
    if (s == null || a == null || _fuerFernseher) return;
    if (!brauchtFernsehadresse(s) || _holtLeichte) return;
    _fuerFernseher = true;
    try {
      final neu = await videospieler(
        widget.sitzung,
        a,
        leicht: spieltLeichteFassung(s),
        fuerFernseher: true,
        abgebrochen: () => !mounted,
      );
      if (!mounted || _spieler != s) {
        await neu.dispose();
        return;
      }
      await _zeige(neu, ab: s.value.position);
    } catch (_) {
      // Dann bleibt der bisherige Spieler.
    }
  }

  void _tippe(VideoPlayerController s) {
    final v = s.value;
    final amEnde = v.duration > Duration.zero && v.position >= v.duration;
    setState(() => _angehalten = !_angehalten && !amEnde);
    _angehalten ? s.pause() : s.play();
  }

  @override
  void dispose() {
    _sperreAus();
    _wache?.cancel();
    _spieler?.removeListener(_hoere);
    _spieler?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _spieler;
    final t = AppTexte.of(context);
    if (_fehler) {
      return Center(
        child: Text(
          t.betrachterNichtGeladen,
          style: const TextStyle(color: Colors.white70),
        ),
      );
    }
    final hinweis = _wandelt
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              t.betrachterWirdUmgewandelt,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          )
        : null;
    if (s == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.white54),
            ?hinweis,
          ],
        ),
      );
    }
    return GestureDetector(
      onTap: () => _tippe(s),
      child: Center(
        child: AspectRatio(
          aspectRatio: s.value.aspectRatio,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              VideoPlayer(s),
              // Puffern zeigt der Kreis, nicht ein stehendes Bild.
              ValueListenableBuilder(
                valueListenable: s,
                builder: (_, v, _) => v.isBuffering
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white54),
                      )
                    : const SizedBox.shrink(),
              ),
              if (hinweis != null)
                Align(alignment: Alignment.topCenter, child: hinweis),
              VideoProgressIndicator(s, allowScrubbing: true),
              // AirPlay (#542): unten rechts, über dem Fortschritt – oben
              // liegt die Leiste des Betrachters.
              Positioned(
                right: 4,
                bottom: 8,
                child: AirPlayKnopf(beimWaehlen: _vorDemFernseher),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
