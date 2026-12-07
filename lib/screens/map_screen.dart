import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_earth_globe/flutter_earth_globe.dart';
import 'package:flutter_earth_globe/flutter_earth_globe_controller.dart';
import 'package:flutter_earth_globe/globe_coordinates.dart';
import 'package:flutter_earth_globe/point.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/gelaendeebenen.dart' show luftbildEbene;
import '../services/globuskacheln.dart';
import '../services/bilddekodierung.dart';
import '../services/map_clustering.dart';
import '../services/native_image_converter.dart';
import 'package:kern/services/lebenslauf.dart';
import 'package:kern/services/storage_paths.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import '../widgets/eigene_orte.dart';
import '../widgets/wisch_zoom.dart';
import '../widgets/zoomsteuerung.dart';
import '../widgets/mini_location_map.dart';
import '../widgets/pin_dialogs.dart';
import 'asset_viewer_screen.dart';
import 'lebenslauf_screen.dart';
import '../services/meldungsdienst.dart';
import '../widgets/bibliotheksbild.dart';
import 'karte/kartenfilter.dart';

/// Die vier Darstellungen der Kartenansicht: helle, dunkle oder
/// topografische flache Karte oder ein interaktiver 3D-Globus. Bewusst als
/// eigener, vom Nutzer gewählter Zustand statt am App-Theme (siehe
/// [buildMapTileLayer]) – die App ist permanent dunkel eingefärbt, ohne
/// diesen Umschalter gäbe es also nie helle Kacheln zu sehen.
enum Kartenansicht {
  hell('hell'),
  dunkel('dunkel'),
  topo('topo'),

  /// Die selbst eingetragene Quelle (siehe [Eigenkarte]). Steht nur im
  /// Menü, wenn eine eingerichtet ist – sonst wäre es ein Eintrag, der
  /// eine leere Karte zeigt.
  eigene('eigene'),
  globus('globus');

  const Kartenansicht(this.alsText);

  /// Wie die Wahl in der Datenbank steht.
  ///
  /// Ein eigener Text statt `name` oder des Index: Der Index verschöbe
  /// sich, sobald jemand einen Eintrag dazwischenschiebt, und aus einer
  /// gemerkten Topografiekarte würde stillschweigend eine andere Ansicht.
  final String alsText;

  /// Liest die gemerkte Wahl zurück.
  ///
  /// Unbekanntes fällt auf [dunkel] zurück statt zu werfen – dasselbe
  /// Muster wie bei `themeMode` und `sprache`: Eine Angabe aus einer
  /// neueren Fassung darf den Start nicht verhindern.
  static Kartenansicht ausText(String? text) =>
      values.where((a) => a.alsText == text).followedBy([dunkel]).first;

  /// Die Ansichten, die gerade zur Wahl stehen.
  ///
  /// [eigene] fällt heraus, solange keine Quelle eingerichtet ist. Das
  /// gilt auch für eine **gemerkte** Wahl: Wer die eigene Karte
  /// einstellt und sie später wieder löscht, fände sonst beim nächsten
  /// Start eine leere Karte ohne Hinweis vor.
  static List<Kartenansicht> verfuegbar({required bool mitEigener}) => [
    for (final a in values)
      if (a != eigene || mitEigener) a,
  ];
}

/// Zoomstufe beim Öffnen der flachen Karte ohne bestimmtes Ziel.
const double _standardZoom = 6;

/// Ab dieser Globus-Zoomstufe erscheint der Hinweis, dass weiteres
/// Heranzoomen kein zusätzliches Detail mehr bringt.
///
/// Nicht geraten: Bis Stufe 3 wächst die gemessene Schärfe der 8K-Textur
/// noch mit (596 → 307 → 174 → 200), danach fällt sie ab und bricht zur
/// Höchststufe hin ganz ein (182 → 11). Ab hier vergrössert die Ansicht
/// also nur noch, statt mehr zu zeigen.
const double zoomHinweisAb = 3;

/// Mit Luftbildern (#9) zeigt der Globus beim Heranzoomen mehr; der
/// Hinweis auf die Karte kommt dann erst kurz vor der Höchststufe.
const double luftbildHinweisAb = 5;

/// Scrollbare Kartenansicht (OpenStreetMap) über alle Fotos/Videos mit
/// bekanntem Ort – aus EXIF-GPS-Daten beim Import übernommen oder manuell in
/// der Info-Ansicht eines Assets gesetzt (siehe [AssetInfoSheet]).
class MapScreen extends StatefulWidget {
  final LibraryState library;

  /// Nur ein Suchergebnis, Album, eine Person oder ein Zeitraum (#542).
  final Kartenfilter filter;

  const MapScreen({
    super.key,
    required this.library,
    this.filter = Kartenfilter.keiner,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  /// Alle verorteten Aufnahmen, nur Kennung, Ort und Zeitpunkt (#536).
  /// Volle Zeilen holt die Karte erst für das, was sie öffnet oder als
  /// Vorschaubild zeigt.
  List<Kartenort>? _alle;

  /// Was davon [_filter] durchlässt – das, was die Karte zeigt.
  List<Kartenort>? _located;

  late Kartenfilter _filter = widget.filter;

  /// Vorschaubilder der Marker, je Kennung des Fotos, das eine Gruppe
  /// vertritt. Nachgeladen, sobald eine Gruppe ein neues erstes Foto hat.
  final Map<String, Rasterzeile> _vorschau = {};
  final Set<String> _vorschauAngefragt = {};

  /// Die Gruppen der flachen Karte zur letzten Zoomstufe und Punktliste –
  /// nicht bei jedem Neuaufbau neu gerechnet, sondern nur, wenn sich eins
  /// von beidem ändert.
  ({List<Kartenort> von, double zoom, Map<String, List<Kartenort>> gruppen})?
  _gruppen;

  /// Verortete Lebensereignisse aus dem Stammbaum.
  ///
  /// Sie liegen auf derselben Karte wie die Fotos, weil sie dieselbe
  /// Frage beantworten: wo jemand war. Bei einer Bibliothek ohne
  /// Stammbaum bleibt die Liste leer, und dann ist auch nichts
  /// umzuschalten — der Schalter erscheint erst, wenn es etwas zu
  /// schalten gibt.
  List<({LebensereignisseData ereignis, String personName})> _ereignisse =
      const [];
  bool _ereignisseZeigen = true;

  /// Bei einer gefilterten Karte geht es um die gewählten Fotos; die
  /// Ereignisse des Stammbaums gehörten dann nicht dazu und sähen aus, als
  /// ob (#542).
  bool get _ereignisseSichtbar =>
      _ereignisseZeigen && _ereignisse.isNotEmpty && !_filter.aktiv;

  Kartenansicht _mode = Kartenansicht.dunkel;

  // Lazy angelegt (GPU-Shader-Ressourcen) und nur befüllt, solange der
  // Globus-Modus tatsächlich schon einmal aktiv war – wer nie in den
  // Globus-Modus wechselt, zahlt dafür auch keine Rendering-Kosten.
  FlutterEarthGlobeController? _globeController;

  /// Lädt beim Heranzoomen Luftbildkacheln für den Globus (#9).
  Globuskacheln? _globuskacheln;

  /// Grösse und Pixeldichte der Globusansicht – für die Wahl der
  /// Kachelstufe. Gesetzt beim Aufbau der Ansicht.
  ({double breite, double hoehe, double pixeldichte}) _globusAnsicht = (
    breite: 800,
    hoehe: 600,
    pixeldichte: 1,
  );
  bool _globePointsSynced = false;
  double? _lastGroupedZoomBucket;

  /// Aktuelle Globus-Zoomstufe – für den Hinweis oben und die Knöpfe.
  double _globusZoom = 0;

  /// Steuert die flache Karte von aussen (Zoomknöpfe, Standortsprung).
  final MapController _flacheKarte = MapController();

  /// Läuft gerade eine Standortabfrage? Der Knopf zeigt dann einen
  /// Kreisel und nimmt keinen zweiten Auftrag an.
  bool _standortLaeuft = false;

  // Zuletzt genutzte flache Kartenansicht (Hell/Dunkel) – Ziel, wenn man
  // vom Globus über einen Pin "auf die Karte springt" (siehe
  // [_jumpToFlatMap]), statt dafür immer Dunkel zu erzwingen.
  Kartenansicht _lastFlatMode = Kartenansicht.dunkel;

  // Von [_jumpToFlatMap] gesetzt, um die nächste flache Karte auf einen
  // bestimmten Ort statt auf den Durchschnitt aller Fotos zu zentrieren –
  // der Globus zeigt selbst bei starkem Reinzoomen keine Straßendetails
  // (siehe _ensureGlobeController), ein Pin-Tap springt deshalb direkt in
  // die kachelbasierte OSM-Karte an genau dieser Stelle.
  ll.LatLng? _pendingFlatFocus;
  double? _pendingFlatZoom;

  // Der Zoom, mit dem die flache Karte gerade gruppiert ist – gerundet auf
  // ganze Stufen, damit nicht jede Pixelbewegung einer laufenden Zoomgeste
  // die komplette Markerliste neu aufbaut (dasselbe Vorgehen wie
  // [_onGlobeZoomChanged]).
  double _flacherZoom = _standardZoom;

  /// Ob neben der flachen Karte die Fotos des Ausschnitts stehen – und
  /// welcher Ausschnitt das ist. Nachgezogen wird erst, wenn die Karte
  /// eine Viertelsekunde stillsteht: Beim Wischen kommen Dutzende
  /// Positionen je Sekunde, und jede filterte die ganze Liste neu.
  bool _ausschnittListe = false;
  LatLngBounds? _ausschnitt;
  Timer? _ausschnittTakt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ausschnittTakt?.cancel();
    _globuskacheln?.dispose();
    // Kein `_globeController?.dispose()` hier: `RotatingGlobeState.dispose()`
    // (im FlutterEarthGlobe-Widget selbst) räumt dessen internen
    // rotationController bereits auf, sobald das Widget beim Tab-Wechsel
    // aus dem Baum entfernt wird. Ein zusätzlicher Aufruf hier würde genau
    // diesen AnimationController ein zweites Mal disposen ("disposed more
    // than once") – reproduzierbar beim Verlassen der Kartenansicht, nachdem
    // der Globus-Modus einmal genutzt wurde.
    super.dispose();
  }

  Future<void> _load() async {
    // Erst die gemerkte Ansicht, dann die Orte: Sonst baute der Bildschirm
    // kurz die dunkle Karte auf und schaltete sichtbar um.
    var gemerkt = Kartenansicht.ausText(
      await widget.library.db.kartenansicht(),
    );
    // Eine gemerkte eigene Karte, die es nicht mehr gibt, führte sonst in
    // eine leere Ansicht ohne jeden Hinweis – siehe
    // [Kartenansicht.verfuegbar].
    if (!Kartenansicht.verfuegbar(
      mitEigener: eigeneKarte != null,
    ).contains(gemerkt)) {
      gemerkt = Kartenansicht.dunkel;
    }
    final orte = await widget.library.db.orteKurz();
    final ereignisse = await widget.library.db.ereignisseMitKoordinateUndName();
    if (!mounted) return;
    setState(() {
      _mode = gemerkt;
      if (gemerkt != Kartenansicht.globus) _lastFlatMode = gemerkt;
      _alle = orte;
      _located = _filter.anwenden(orte);
      _ereignisse = ereignisse;
    });
    _globePointsSynced = false;
    if (_mode == Kartenansicht.globus) _syncGlobePoints(focus: true);
  }

  /// Setzt einen neuen Filter und rückt die Karte auf das, was er zeigt.
  void _setzeFilter(Kartenfilter neu) {
    final alle = _alle;
    setState(() {
      _filter = neu;
      if (alle != null) _located = neu.anwenden(alle);
    });
    _globePointsSynced = false;
    if (_mode == Kartenansicht.globus) {
      _syncGlobePoints(zoom: _globusZoom, focus: true);
    } else {
      _flacheKarteAufAuswahl();
    }
  }

  Future<void> _zeitraumWaehlen() async {
    final alle = _alle;
    if (alle == null || alle.isEmpty) return;
    final gewaehlt = await waehleKartenzeitraum(
      context,
      orte: _filter.mitZeitraum(null).anwenden(alle),
      bisher: _filter.zeitraum,
    );
    if (gewaehlt == null || !mounted) return;
    _setzeFilter(_filter.mitZeitraum(gewaehlt));
  }

  /// Bringt alle gezeigten Punkte ins Bild, sobald die flache Karte steht.
  void _flacheKarteAufAuswahl() {
    final punkte = _located;
    if (punkte == null || punkte.isEmpty) return;
    final passung = _passungFuer(punkte);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _flacheKamera == null || _mode == Kartenansicht.globus) {
        return;
      }
      _flacheKarte.fitCamera(passung);
      setState(() => _flacherZoom = _flacheKarte.camera.zoom.roundToDouble());
    });
  }

  CameraFit _passungFuer(List<Kartenort> punkte) => CameraFit.coordinates(
    coordinates: [for (final o in punkte) ll.LatLng(o.breite, o.laenge)],
    padding: const EdgeInsets.all(64),
    // Ein einzelnes Foto nicht bis auf die Hausnummer: Wer eine Auswahl
    // auf die Karte holt, will sehen, wo sie liegt.
    maxZoom: math.min(15, _stilgrenze(_lastFlatMode)),
  );

  /// Öffnet die Vollansicht mit den Fotos zu [ids], bei [id].
  Future<void> _openAsset(List<String> ids, String id) async {
    final assets = await widget.library.db.assetsByIds(ids);
    if (!mounted || assets.isEmpty) return;
    final start = assets.indexWhere((a) => a.id == id);
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AssetViewerScreen(
          assets: assets,
          initialIndex: start < 0 ? 0 : start,
          paths: widget.library.paths,
          db: widget.library.db,
          library: widget.library,
          onToggleFavorite: (a) =>
              widget.library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
          onDelete: (a) => widget.library.db.fuehreAus(InDenPapierkorb([a.id])),
          onLock: (a) async {
            if (await ensureVaultUnlocked(context, widget.library)) {
              await widget.library.lockAsset(a);
            }
          },
        ),
      ),
    );
    await _nachDerVollansicht(ids);
  }

  /// Sieht nach der Vollansicht nur die Fotos nach, die dort offen waren
  /// (#536): Ihr Ort kann geändert, entfernt, das Foto gelöscht oder
  /// gesperrt worden sein. Bisher lud die Karte danach die ganze
  /// Bibliothek neu und baute alle Marker neu auf, auch nach einem Blick
  /// auf ein einziges Foto.
  Future<void> _nachDerVollansicht(List<String> ids) async {
    final db = widget.library.db;
    final neu = await db.orteKurz(nur: ids);
    final vorschau = await db.rasterzeilenFuer([
      for (final id in ids)
        if (_vorschau.containsKey(id)) id,
    ]);
    if (!mounted) return;
    final alle = _alle;
    final ersetzt = alle == null ? null : kartenorteErsetzt(alle, ids, neu);
    final bildNeu = vorschau.any(
      (r) => _vorschau[r.id]?.thumbnailRelativePath != r.thumbnailRelativePath,
    );
    if (ersetzt == null && !bildNeu) return;
    setState(() {
      for (final r in vorschau) {
        _vorschau[r.id] = r;
      }
      if (ersetzt != null) {
        _alle = ersetzt;
        _located = _filter.anwenden(ersetzt);
      }
    });
    if (ersetzt != null && _mode == Kartenansicht.globus) {
      _syncGlobePoints(zoom: _globusZoom);
    }
  }

  /// Die Gruppen der flachen Karte, siehe [_gruppen].
  Map<String, List<Kartenort>> _gruppenFuer(
    List<Kartenort> punkte,
    double zoom,
  ) {
    final alt = _gruppen;
    if (alt != null && identical(alt.von, punkte) && alt.zoom == zoom) {
      return alt.gruppen;
    }
    final gruppen = gruppiereFuerKarte(punkte, zoom, _koordinateVon);
    _gruppen = (von: punkte, zoom: zoom, gruppen: gruppen);
    _ladeVorschauen([for (final g in gruppen.values) g.first.id]);
    return gruppen;
  }

  /// Holt die Vorschaubilder der Marker nach, die noch keines haben.
  Future<void> _ladeVorschauen(List<String> ids) async {
    final fehlend = [
      for (final id in ids)
        if (_vorschauAngefragt.add(id)) id,
    ];
    if (fehlend.isEmpty) return;
    final zeilen = await widget.library.db.rasterzeilenFuer(fehlend);
    if (!mounted || zeilen.isEmpty) return;
    setState(() {
      for (final z in zeilen) {
        _vorschau[z.id] = z;
      }
    });
  }

  ll.LatLng _averageCenter(List<Kartenort> orte) {
    final s = schwerpunktVon(orte, _koordinateVon);
    return ll.LatLng(s.breite, s.laenge);
  }

  static ({double breite, double laenge}) _koordinateVon(Kartenort o) =>
      (breite: o.breite, laenge: o.laenge);

  /// Rastergröße (in Grad) für die Gruppierung auf dem Globus – abhängig
  /// vom aktuellen Zoom, damit dicht beieinanderliegende Fotos beim Reinzoomen sichtbar
  /// auseinanderrücken statt für immer an einem Punkt zu kleben. Grob
  /// 33km beim Herausgezoomten Überblick (verhindert hunderte überlappende
  /// Punkte auf der kleinen Kugelfläche), bis knapp über GPS-Genauigkeit
  /// (~55m) beim tiefsten unterstützten Zoom.
  double _gridDegreesForZoom(double zoom) {
    // Nicht feiner rastern, als der Globus zeigen kann. Ab
    // [zoomHinweisAb] kommt kein zusätzliches Detail mehr dazu (siehe
    // dort) – ein feineres Raster erzeugt dann nur noch mehr Pins, und
    // jeder Pin ist ein eigenes Flutter-Widget mit Gestenerkennung.
    //
    // Gemessen an 1092 verorteten Fotos, wie sie eine echte Bibliothek
    // hat: ohne diese Deckelung wuchs die Pinzahl beim Hereinzoomen von
    // 222 auf 910, und das Einzelbild brauchte am Ende 262 ms. Bei vier
    // Bildern je Sekunde wirkt der Globus nicht langsam, sondern kaputt –
    // Zoomgesten scheinen dann gar nichts zu tun.
    final wirksam = math.min(zoom, zoomHinweisAb);
    final scale = math.pow(2.0, wirksam).toDouble();
    return (0.3 / scale).clamp(0.0005, 0.3);
  }

  Map<String, List<Kartenort>> _gruppiereNachRaster(
    List<Kartenort> assets,
    double gridDegrees,
  ) {
    final groups = <String, List<Kartenort>>{};
    for (final a in assets) {
      final latKey = (a.breite / gridDegrees).round();
      final lngKey = (a.laenge / gridDegrees).round();
      final key = '$latKey,$lngKey';
      groups.putIfAbsent(key, () => []).add(a);
    }
    return groups;
  }

  FlutterEarthGlobeController _ensureGlobeController() {
    final vorhanden = _globeController;
    if (vorhanden != null) return vorhanden;
    final regler = FlutterEarthGlobeController(
      surface: const AssetImage('assets/globe/8k_earth_daymap.jpg'),
      background: const AssetImage('assets/globe/2k_stars_milky_way.jpg'),
      isRotating: false,
      // 0 statt des Standards 1 – der gerenderte Radius ist
      // `radius * 2^zoom` (siehe RotatingGlobe.convertedRadius), Zoom 1
      // würde den Globus also schon beim Öffnen auf die doppelte Größe
      // vergrößern und nur einen Ausschnitt statt der ganzen Erde zeigen.
      zoom: 0,
      // Deutlich höher als der Bibliotheks-Standard (2.5): einzelne Fotos
      // innerhalb einer Stadt lassen sich erst bei starkem Reinzoomen
      // auseinanderhalten (siehe _gridDegreesForZoom). Beim Heranzoomen
      // legt der Globus seit #9 Luftbildkacheln über die Textur
      // (Globuskacheln); Straßen und Ortsnamen zeigt er trotzdem nicht,
      // dafür bleibt die Hell/Dunkel-Kartenansicht die richtige Wahl.
      //
      // Die Textur ist 8192×4096 statt vormals 2048×1024. Gemessen auf
      // echter GPU (Laplace-Schärfe der Bildmitte über den Alpen, weil
      // 0°/0° auf offenen Atlantik zeigt und dort jede Auflösung gleich
      // strukturlos ist):
      //
      //   Zoom      0      1      2      3      4      6
      //   2K      316    186     94     84     72    4,6
      //   8K      596    307    174    200    182   11,0
      //
      // Also rund doppelt so scharf auf jeder Stufe. Ab [zoomHinweisAb]
      // bringt weiteres Heranzoomen trotzdem nichts mehr an Detail –
      // darauf weist die Ansicht dann hin, statt es den Nutzer selbst
      // herausfinden zu lassen.
      maxZoom: 6,
    );
    // Beim Heranzoomen Luftbildkacheln über die Textur (#9).
    // Verbunden geht das Luftbild nicht direkt an Esri (#468).
    _globuskacheln =
        Globuskacheln(
            regler,
            ansicht: () => _globusAnsicht,
            nurUeberServer: () => kartenVerbunden.value,
          )
          ..beiWechsel = () {
            if (mounted) setState(() {});
          };
    return _globeController = regler;
  }

  /// [focus] zentriert den Globus einmalig auf den Fotos (beim ersten
  /// Aktivieren des Globus-Modus bzw. nach einem Reload) – beim erneuten
  /// Gruppieren wegen eines Zoom-Wechsels (siehe [_onGlobeZoomChanged])
  /// bewusst false, sonst würde jede Neugruppierung die eigene
  /// Zoom-/Dreh-Position des Nutzers wieder zurücksetzen.
  void _syncGlobePoints({double zoom = 0, bool focus = false}) {
    final located = _located;
    if (located == null) return;
    final controller = _ensureGlobeController();
    controller.points.clear();
    final groups = _gruppiereNachRaster(located, _gridDegreesForZoom(zoom));
    for (final entry in groups.entries) {
      final group = entry.value;
      // Der Schwerpunkt und nicht das erste Foto der Gruppe: Bei 0,3 Grad
      // Rasterweite lag der Pin sonst bis zu zwanzig Kilometer daneben und
      // sprang beim Zoomen auf ein anderes Foto, weil sich mit dem Raster
      // auch die Gruppen ändern. Dieselbe Rechnung wie auf der flachen
      // Karte, die den Schwerpunkt seit jeher benutzt.
      final mitte = schwerpunktVon(group, _koordinateVon);
      controller.addPoint(
        Point(
          id: entry.key,
          coordinates: GlobeCoordinates(mitte.breite, mitte.laenge),
          // Der GPU-gezeichnete Punkt selbst bleibt unsichtbar (Alpha 0) –
          // die eigentliche Pin-Nadel ist unten ein normales Flutter-Widget
          // (siehe labelBuilder), das sich exakt an dieselbe Position
          // ankert, aber gestochen scharf bleibt statt als Kugel-Ellipse
          // verzerrt zu werden.
          style: const PointStyle(color: Colors.transparent, size: 0.1),
          // Die Bibliothek rechnet `oben = Ort − labelOffset.dy − Höhe`,
          // setzt also die Unterkante auf den Ort. Ein negativer Wert
          // schiebt das Widget genau um diesen Betrag wieder nach unten,
          // bis die Spitze auf dem Ort steht.
          labelOffset: const Offset(0, -pinSpitzeUeberKante),
          labelBuilder: (context, point, isHovering, isVisible) =>
              GestureDetector(
                // Der Globus selbst zeigt keine Straßendetails (siehe
                // _ensureGlobeController) – ein Pin-Tap springt deshalb zur
                // flachen Karte an dieser Stelle statt direkt das Foto zu
                // öffnen; von dort öffnet der bekannte Foto-Marker das Bild.
                onTap: () => _jumpToFlatMap(group),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: _GlobePin(count: group.length),
                ),
              ),
        ),
      );
    }
    if (_ereignisseSichtbar) {
      for (final e in _ereignisse) {
        controller.addPoint(
          Point(
            // Eigener Namensraum für die Kennung: Die Fotogruppen oben
            // nummerieren nach Rasterzelle, und zwei Punkte mit derselben
            // Kennung überschrieben einander.
            id: 'ereignis-${e.ereignis.id}',
            coordinates: GlobeCoordinates(
              e.ereignis.ortBreite!,
              e.ereignis.ortLaenge!,
            ),
            style: const PointStyle(color: Colors.transparent, size: 0.1),
            // Die Raute soll mit ihrer Mitte auf dem Ereignis sitzen, nicht
            // mit ihrer Unterkante — siehe [rauteHalb].
            labelOffset: const Offset(0, -rauteHalb),
            labelBuilder: (context, point, isHovering, isVisible) => Tooltip(
              message: [
                e.personName,
                if (e.ereignis.ort != null && e.ereignis.ort!.isNotEmpty)
                  e.ereignis.ort!,
              ].join(' · '),
              child: _GlobusEreignis(
                symbol: LebenslaufScreen.symbol(
                  Lebenszeile(
                    ereignisId: e.ereignis.id,
                    art: ereignisartAusText(e.ereignis.art),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    if (focus && groups.isNotEmpty) {
      final center = _averageCenter(located);
      controller.focusOnCoordinates(
        GlobeCoordinates(center.latitude, center.longitude),
      );
    }
    _globePointsSynced = true;
  }

  void _onGlobeZoomChanged(double zoom) {
    // Nur bei ganzen Zoom-Schritten neu gruppieren statt bei jedem Frame
    // einer laufenden Zoomgeste – sonst würde bei jedem Pixel Scroll-Delta
    // die komplette Punktliste neu aufgebaut.
    final bucket = zoom.roundToDouble();
    if (bucket == _lastGroupedZoomBucket) {
      // Der Hinweis hängt an derselben gerundeten Stufe: Ohne diese
      // Rückkehr bliebe er beim Feinzoom innerhalb einer Stufe stehen,
      // mit einem setState je Einzelbild.
      return;
    }
    _lastGroupedZoomBucket = bucket;
    // Neu gebaut wird, wenn sich etwas Sichtbares ändert: der Hinweis
    // oben – oder einer der Zoomknöpfe, weil die Stufe an eine Grenze
    // kommt oder sie verlässt. Vorher nur beim Hinweis; „Weiter weg“ und
    // „Näher heran“ blieben an den Grenzen bedienbar, ohne etwas zu tun.
    final c = _globeController;
    bool amRand(double z) => c != null && (z >= c.maxZoom || z <= c.minZoom);
    if ((bucket >= zoomHinweisAb) != (_globusZoom >= zoomHinweisAb) ||
        amRand(bucket) != amRand(_globusZoom)) {
      setState(() => _globusZoom = bucket);
    } else {
      _globusZoom = bucket;
    }
    _syncGlobePoints(zoom: bucket);
  }

  void _setMode(Kartenansicht mode) {
    // Absichtlich ohne `await`: Das Umschalten soll sofort geschehen, das
    // Merken darf hinterherlaufen.
    unawaited(widget.library.db.setzeKartenansicht(mode.alsText));
    setState(() {
      _mode = mode;
      if (mode != Kartenansicht.globus) {
        _lastFlatMode = mode;
        // Explizite Auswahl über das Menü statt eines Pin-Sprungs (siehe
        // [_jumpToFlatMap]) -> kein noch aus einem früheren Sprung übrig
        // gebliebener Zielort.
        _pendingFlatFocus = null;
        _pendingFlatZoom = null;
        // Gruppiert wird nach der Kamera, die die Karte wirklich hat:
        // Der Steuerer behält sie über den Wechsel hinweg (siehe
        // [_flacheKamera]). Mit fest 6 standen bei Zoom 21 drei Fotos als
        // ein Sammelmarker da.
        _flacherZoom = (_flacheKamera?.zoom ?? _standardZoom).roundToDouble();
        // Sonst stünde der Zoomhinweis beim nächsten Öffnen des Globus
        // sofort da, obwohl der wieder bei Stufe 0 beginnt.
        _globusZoom = 0;
        _lastGroupedZoomBucket = null;
        // Den Globus-Regler loslassen, sobald die Ansicht verlassen wird.
        //
        // Die Erdtextur ist 8192×4096 und damit dekodiert 134 MB. Flutters
        // Bildspeicher fasst 105 MB, sie passt also nicht hinein –
        // gemessen: „0 Bilder gehalten". Behalten wird sie trotzdem,
        // nämlich von diesem Regler, und der lag bisher bis zum
        // Programmende herum. Dazu legt die Bibliothek in `loadSurface`
        // unbedingt eine zweite Kopie als Uint32List an (für ihren
        // CPU-Zeichenweg, den der Desktop gar nicht nimmt) – zusammen rund
        // 268 MB, dauerhaft, nach einem einzigen Blick auf den Globus.
        //
        //
        // Die Pixelkopie für den CPU-Weg entsteht seit #9 nur noch, wenn
        // der Shader ausfällt (third_party/flutter_earth_globe,
        // ANPASSUNGEN.md); es bleiben die 134 MB der Textur.
        _globuskacheln?.dispose();
        _globuskacheln = null;
        //
        // Kein `dispose()`: Den internen AnimationController räumt
        // `RotatingGlobeState.dispose()` bereits ab, ein zweiter Aufruf
        // führte reproduzierbar zu „disposed more than once". Die Referenz
        // fallen zu lassen genügt.
        //
        // Preis: Beim nächsten Öffnen wird die Textur neu dekodiert.
        _globeController = null;
        _globePointsSynced = false;
      }
    });
    _zoomAufStilGrenzeZiehen(mode);
    if (mode == Kartenansicht.globus && !_globePointsSynced) {
      _syncGlobePoints(focus: true);
    }
  }

  /// Die Kamera der flachen Karte – oder `null`, solange sie noch nie
  /// gezeigt wurde.
  ///
  /// **Der Steuerer behält sie.** flutter_map übernimmt bei einem schon
  /// benutzten [MapController] die alte Kamera und liest `initialCenter`
  /// und `initialZoom` nicht mehr (MapControllerImpl.options:
  /// `value.camera?.withOptions(…)`). Auch eine niedrigere `maxZoom`
  /// zieht den Zoom nicht zurück. Wohin die Karte soll, muss deshalb
  /// über [_flacheKarteBewegen] gehen.
  MapCamera? get _flacheKamera {
    try {
      return _flacheKarte.camera;
    } catch (_) {
      return null;
    }
  }

  /// Bewegt die flache Karte, sobald sie (wieder) im Baum steht.
  ///
  /// Nach dem Bild, weil sie beim Wechsel vom Globus erst noch aufgebaut
  /// wird; ohne Kamera gelten `initialCenter`/`initialZoom` ohnehin.
  void _flacheKarteBewegen(ll.LatLng? ziel, double zoom) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final kamera = _flacheKamera;
      if (!mounted || kamera == null || _mode == Kartenansicht.globus) return;
      _flacheKarte.move(ziel ?? kamera.center, zoom);
      setState(() => _flacherZoom = zoom.roundToDouble());
    });
  }

  /// Springt von einem Globus-Pin direkt in die flache, kachelbasierte
  /// Karte an dieser Stelle (siehe Doku bei [_pendingFlatFocus]) – der
  /// Globus selbst kann Straßenebene nicht darstellen.
  void _jumpToFlatMap(List<Kartenort> group) {
    final ziel = _averageCenter(group);
    final zoom = math.min(16.0, _stilgrenze(_lastFlatMode));
    setState(() {
      _pendingFlatFocus = ziel;
      _pendingFlatZoom = zoom;
      _flacherZoom = zoom;
      _mode = _lastFlatMode;
    });
    // War die flache Karte schon einmal offen, blieb sie sonst auf ihrem
    // alten Ausschnitt stehen – siehe [_flacheKamera].
    _flacheKarteBewegen(ziel, zoom);
  }

  @override
  Widget build(BuildContext context) {
    final located = _located;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTexte.of(context).karteTitel),
        actions: [
          EigeneOrteKnopf(
            library: widget.library,
            karte: _mode == Kartenansicht.globus ? null : _flacheKarte,
          ),
          if (_alle?.isNotEmpty ?? false)
            IconButton(
              tooltip: AppTexte.of(context).karteZeitraum,
              isSelected: _filter.zeitraum != null,
              icon: const Icon(Icons.date_range_outlined),
              selectedIcon: const Icon(Icons.date_range),
              onPressed: _zeitraumWaehlen,
            ),
          if (_mode != Kartenansicht.globus && (located?.isNotEmpty ?? false))
            IconButton(
              tooltip: AppTexte.of(context).karteAusschnittListe,
              isSelected: _ausschnittListe,
              icon: const Icon(Icons.view_sidebar_outlined),
              selectedIcon: const Icon(Icons.view_sidebar),
              onPressed: () {
                setState(() {
                  _ausschnittListe = !_ausschnittListe;
                  if (_ausschnittListe) {
                    _ausschnitt = _flacheKarte.camera.visibleBounds;
                  }
                });
                // Die Liste nimmt der Karte Platz weg; der Ausschnitt ist
                // danach ein anderer, auch ohne dass jemand wischt.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted || !_ausschnittListe) return;
                  setState(
                    () => _ausschnitt = _flacheKarte.camera.visibleBounds,
                  );
                });
              },
            ),
          PopupMenuButton<Kartenansicht>(
            tooltip: AppTexte.of(context).karteAnsicht,
            icon: Icon(switch (_mode) {
              Kartenansicht.hell => Icons.light_mode_outlined,
              Kartenansicht.dunkel => Icons.dark_mode_outlined,
              Kartenansicht.topo => Icons.terrain_outlined,
              Kartenansicht.eigene => Icons.travel_explore_outlined,
              Kartenansicht.globus => Icons.public,
            }),
            onSelected: _setMode,
            itemBuilder: (context) => [
              _modeMenuItem(
                Kartenansicht.hell,
                Icons.light_mode_outlined,
                AppTexte.of(context).karteHell,
              ),
              _modeMenuItem(
                Kartenansicht.dunkel,
                Icons.dark_mode_outlined,
                AppTexte.of(context).karteDunkel,
              ),
              _modeMenuItem(
                Kartenansicht.topo,
                Icons.terrain_outlined,
                AppTexte.of(context).karteTopografie,
              ),
              if (eigeneKarte case final k?)
                _modeMenuItem(
                  Kartenansicht.eigene,
                  Icons.travel_explore_outlined,
                  k.name,
                ),
              _modeMenuItem(
                Kartenansicht.globus,
                Icons.public,
                AppTexte.of(context).karteGlobus,
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_filter.aktiv)
            Kartenfilterleiste(
              filter: _filter,
              anzahl: located?.length ?? 0,
              beiAuswahlWeg: () => _setzeFilter(_filter.ohneAuswahl),
              beiZeitraumWaehlen: _zeitraumWaehlen,
              beiZeitraumWeg: () => _setzeFilter(_filter.mitZeitraum(null)),
              beiAllesWeg: () => _setzeFilter(Kartenfilter.keiner),
            ),
          Expanded(child: _buildBody(located)),
        ],
      ),
    );
  }

  PopupMenuItem<Kartenansicht> _modeMenuItem(
    Kartenansicht mode,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem(
      value: mode,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Text(label),
          if (mode == _mode) ...[
            const Spacer(),
            const Icon(Icons.check, size: 18),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(List<Kartenort>? located) {
    if (located == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (located.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Text(
            _filter.aktiv
                ? AppTexte.of(context).karteFilterLeer
                : AppTexte.of(context).karteKeineOrteLang,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_mode == Kartenansicht.globus) {
      return Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final radius =
                    math.min(constraints.maxWidth, constraints.maxHeight) / 2 -
                    16;
                _globusAnsicht = (
                  breite: constraints.maxWidth,
                  hoehe: constraints.maxHeight,
                  pixeldichte: MediaQuery.devicePixelRatioOf(context),
                );
                return Center(
                  child: FlutterEarthGlobe(
                    controller: _ensureGlobeController(),
                    radius: radius.clamp(60.0, 400.0),
                    onZoomChanged: _onGlobeZoomChanged,
                  ),
                );
              },
            ),
          ),
          // Der Hinweis steht oben und nicht unten: Unten sitzt schon der
          // Texturnachweis, und beim Zoomen schaut man auf die Mitte.
          //
          // Mit Luftbildern stimmt „keine zusätzlichen Details" nicht mehr;
          // dann steht der Hinweis erst kurz vor der Höchststufe und sagt,
          // was der Globus trotzdem nicht zeigt. Ohne Netz bleibt es beim
          // alten.
          if (_globuskacheln?.aktiv ?? false
              ? _globusZoom >= luftbildHinweisAb
              : _globusZoom >= zoomHinweisAb)
            Positioned(
              left: 8,
              right: 8,
              top: 8,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _globuskacheln?.aktiv ?? false
                              ? AppTexte.of(context).karteGlobusLuftbildHinweis
                              : AppTexte.of(context).karteGlobusZoomHinweis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Zoomsteuerung(
              beiNaeher: _globusZoom >= (_globeController?.maxZoom ?? 6)
                  ? null
                  : () => _globusZoomen(1),
              beiWeiter: _globusZoom <= (_globeController?.minZoom ?? -1)
                  ? null
                  : () => _globusZoomen(-1),
              beiStandort: NativeImageConverter.standortMoeglich
                  ? _zumStandort
                  : null,
              standortLaeuft: _standortLaeuft,
              beiEreignisse: _ereignisse.isEmpty || _filter.aktiv
                  ? null
                  : _ereignisseUmschalten,
              ereignisseAn: _ereignisseZeigen,
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Text(
              _globuskacheln?.aktiv ?? false
                  ? '${AppTexte.of(context).karteTexturNachweis}\n'
                        '${AppTexte.of(context).karteLuftbildNachweis(luftbildEbene.nennung)}'
                  : AppTexte.of(context).karteTexturNachweis,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }

    // Der Kartenstil folgt der Nutzerwahl, nicht dem App-Theme: Die App
    // ist permanent dunkel, das Theme lieferte also nie helle Kacheln.
    final stil = switch (_mode) {
      Kartenansicht.hell => Kartenstil.hell,
      Kartenansicht.topo => Kartenstil.topo,
      Kartenansicht.eigene => Kartenstil.eigene,
      // Der Globus zeichnet keine Kacheln; der Wert wird dann nicht
      // benutzt, muss aber existieren.
      Kartenansicht.dunkel || Kartenansicht.globus => Kartenstil.dunkel,
    };
    // Ein Marker je Gruppe statt je Foto. Vorher stand für jedes verortete
    // Foto ein eigener Marker auf der Karte, jeder mit seiner vollen
    // 400×300-Vorschau: Bei 1140 Fotos waren das 498 MB dekodierte Bitmaps
    // für 40 Punkte große Kreise – weit über Flutters Bildspeicher von
    // 100 MB. Sichtbar wurde das als graues Platzhalter-Symbol statt eines
    // Vorschaubilds, und zwar auf den meisten Markern.
    final gruppen = _gruppenFuer(located, _flacherZoom);
    // Die flache Karte bekommt dieselbe Leiste – deshalb ein Stack um
    // sie herum. FlutterMap selbst kann keine festen Aufsätze.
    final karte = Stack(
      children: [
        Positioned.fill(child: _flacheKarteBauen(located, gruppen, stil)),
        Positioned(
          right: 8,
          bottom: 24,
          child: Zoomsteuerung(
            beiNaeher: () => _flachZoomen(1),
            beiWeiter: () => _flachZoomen(-1),
            beiStandort: NativeImageConverter.standortMoeglich
                ? _zumStandort
                : null,
            standortLaeuft: _standortLaeuft,
            beiEreignisse: _ereignisse.isEmpty || _filter.aktiv
                ? null
                : _ereignisseUmschalten,
            ereignisseAn: _ereignisseZeigen,
          ),
        ),
      ],
    );
    final ausschnitt = _ausschnitt;
    if (!_ausschnittListe || ausschnitt == null) return karte;
    final liste = _Ausschnittliste(
      ids: [
        for (final o in imAusschnitt(
          located,
          sued: ausschnitt.south,
          nord: ausschnitt.north,
          west: ausschnitt.west,
          ost: ausschnitt.east,
          lage: _koordinateVon,
          wann: (o) => o.zeit,
        ))
          o.id,
      ],
      library: widget.library,
      onOeffnen: _openAsset,
    );
    return LayoutBuilder(
      builder: (context, platz) => platz.maxWidth > 900
          ? Row(
              children: [
                Expanded(child: karte),
                SizedBox(width: 340, child: liste),
              ],
            )
          : Column(
              children: [
                Expanded(flex: 3, child: karte),
                Expanded(flex: 2, child: liste),
              ],
            ),
    );
  }

  Widget _flacheKarteBauen(
    List<Kartenort> located,
    Map<String, List<Kartenort>> gruppen,
    Kartenstil stil,
  ) {
    // Der Wisch-Zoom sitzt aussen herum, damit eine Maus ohne Rad
    // (Magic Mouse) und ein Trackpad ueberhaupt zoomen koennen – die
    // Kartenbibliothek verschiebt bei solchen Gesten nur. Siehe
    // [WischZoom], dort steht auch, warum die Reihenfolge stimmt.
    final hoechsteStufe = stil.hoechsteAnzeigeStufe.toDouble();
    return WischZoom(
      steuerung: _flacheKarte,
      groesserZoom: hoechsteStufe,
      child: FlutterMap(
        mapController: _flacheKarte,
        options: MapOptions(
          initialCenter: _pendingFlatFocus ?? _averageCenter(located),
          initialZoom: _pendingFlatZoom ?? _standardZoom,
          // Eine gefilterte Karte öffnet auf ihrer Auswahl statt auf dem
          // Schwerpunkt bei Stufe 6 (#542). Gilt nur, solange die Karte
          // noch keine Kamera hat – siehe [_flacheKamera].
          initialCameraFit: _filter.aktiv && _pendingFlatFocus == null
              ? _passungFuer(located)
              : null,
          onMapReady: () {
            final stufe = _flacheKarte.camera.zoom.roundToDouble();
            if (mounted && stufe != _flacherZoom) {
              setState(() => _flacherZoom = stufe);
            }
          },
          // Ohne diese Grenze zoomt die Karte ins Nichts – siehe
          // [Kartenstil.hoechsteAnzeigeStufe]. Sie gilt für ALLE Wege
          // hinein: Rad, Kneifen, Doppelklick-Ziehen und Wischen.
          maxZoom: hoechsteStufe,
          onPositionChanged: _onFlatPositionChanged,
          // Eigene Orte (#542): Rechtsklick oder langes Drücken legt einen an.
          onLongPress: (_, p) =>
              eigenenOrtAnlegen(context, widget.library.db, p),
          onSecondaryTap: (_, p) =>
              eigenenOrtAnlegen(context, widget.library.db, p),
        ),
        children: [
          Kachelschicht(stil: stil),
          EigeneOrteEbene(db: widget.library.db),
          // **Der Massstab.** Bis hierher liess sich ueber Kartentiefe nur
          // in Zoomstufen reden, und „Stufe 17" sagt niemandem etwas. Mit
          // der Leiste steht die Antwort auf „wie nah komme ich heran"
          // unmittelbar im Bild – und ein Bericht darueber, wo es klemmt,
          // hat eine gemeinsame Sprache.
          Scalebar(
            alignment: Alignment.bottomLeft,
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              bottom: AppSpacing.xxl,
            ),
            lineColor: Theme.of(context).colorScheme.onSurface,
            textStyle: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurface,
              shadows: [
                Shadow(
                  blurRadius: 3,
                  color: Theme.of(context).colorScheme.surface,
                ),
              ],
            ),
          ),
          buildMapAttribution(context, stil: stil),
          // Unter den Fotomarken: Wo beides am selben Ort liegt, gehört
          // das Foto obenauf – es lässt sich öffnen, das Ereignis nicht.
          if (_ereignisseSichtbar)
            MarkerLayer(
              markers: [
                for (final e in _ereignisse)
                  Marker(
                    point: ll.LatLng(
                      e.ereignis.ortBreite!,
                      e.ereignis.ortLaenge!,
                    ),
                    width: markerGroesse,
                    height: markerGroesse,
                    alignment: Alignment.center,
                    child: Tooltip(
                      message: [
                        e.personName,
                        if (e.ereignis.ort != null &&
                            e.ereignis.ort!.isNotEmpty)
                          e.ereignis.ort!,
                      ].join(' · '),
                      child: _GlobusEreignis(
                        symbol: LebenslaufScreen.symbol(
                          Lebenszeile(
                            ereignisId: e.ereignis.id,
                            art: ereignisartAusText(e.ereignis.art),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          MarkerLayer(
            markers: [
              for (final gruppe in gruppen.values)
                Marker(
                  point: _averageCenter(gruppe),
                  width: markerGroesse,
                  height: markerGroesse,
                  alignment: Alignment.center,
                  child: GestureDetector(
                    onTap: () => _openAsset([
                      for (final o in gruppe) o.id,
                    ], gruppe.first.id),
                    child: _MapThumbMarker(
                      vorschau: _vorschau[gruppe.first.id],
                      anzahl: gruppe.length,
                      paths: widget.library.paths,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Knöpfe ----------------------------------------------------------

  /// Ein Zoomschritt auf dem Globus.
  ///
  /// Selbst geklemmt und nicht `setZoom` überlassen: Dessen Klemmung ist
  /// wirkungslos – liegt der Wert ausserhalb, setzt die Bibliothek eine
  /// lokale Variable und lässt `zoom` unverändert. Ausserdem greift im
  /// Debug-Bau vorher eine Zusicherung.
  void _globusZoomen(double schritt) {
    final c = _ensureGlobeController();
    final neu = (c.zoom + schritt).clamp(c.minZoom, c.maxZoom);
    if (neu == c.zoom) return;
    c.setZoom(neu);
    _onGlobeZoomChanged(neu);
  }

  /// Holt den Zoom zurück, wenn der neue Stil weniger weit reicht.
  ///
  /// Die Stile hören unterschiedlich früh auf – CARTO trägt bis 20,
  /// OpenTopoMap nur bis 17. Wer in der dunklen Karte weit hineingezoomt
  /// hat und dann auf Topografie umschaltet, stünde sonst oberhalb der
  /// neuen Grenze: Die Kartenoptionen lassen dort zwar nichts Neues mehr
  /// zu, holen den bestehenden Stand aber nicht von selbst zurück.
  void _zoomAufStilGrenzeZiehen(Kartenansicht neueAnsicht) {
    if (neueAnsicht == Kartenansicht.globus) return;
    final grenze = _stilgrenze(neueAnsicht);
    if (_flacherZoom > grenze) _flacherZoom = grenze;
    if (_pendingFlatZoom != null && _pendingFlatZoom! > grenze) {
      _pendingFlatZoom = grenze;
    }
    // Die Kamera selbst: Die neue `maxZoom` holt sie nicht zurück.
    final kamera = _flacheKamera;
    if (kamera != null && kamera.zoom > grenze) {
      _flacheKarteBewegen(null, grenze);
    }
  }

  /// Die höchste Stufe, die der Stil dieser Ansicht anzeigt.
  double _stilgrenze(Kartenansicht ansicht) => switch (ansicht) {
    Kartenansicht.hell => Kartenstil.hell,
    Kartenansicht.topo => Kartenstil.topo,
    Kartenansicht.eigene => Kartenstil.eigene,
    Kartenansicht.dunkel || Kartenansicht.globus => Kartenstil.dunkel,
  }.hoechsteAnzeigeStufe.toDouble();

  void _ereignisseUmschalten() {
    setState(() => _ereignisseZeigen = !_ereignisseZeigen);
    // Der Globus hält seine Punkte im Steuergerät, nicht im Widgetbaum –
    // ein `setState` allein bewegt dort nichts.
    if (_mode == Kartenansicht.globus) _syncGlobePoints(zoom: _globusZoom);
  }

  void _flachZoomen(double schritt) {
    final kamera = _flacheKarte.camera;
    // Die Obergrenze kommt aus den Kartenoptionen und damit vom
    // gewählten Stil. Vorher stand hier fest 18 – das passte zu keiner
    // der drei Quellen und war zugleich die EINZIGE Grenze in der
    // Karte: Rad, Kneifen und Wischen kannten gar keine.
    final neu = (kamera.zoom + schritt).clamp(
      kamera.minZoom ?? 1.0,
      kamera.maxZoom ?? 19.0,
    );
    if (neu == kamera.zoom) return;
    _flacheKarte.move(kamera.center, neu);
  }

  /// Springt auf den eigenen Standort – auf beiden Kartenarten.
  ///
  /// Nur auf Plattformen mit Ortungsanbindung überhaupt aufrufbar (siehe
  /// [NativeImageConverter.standortMoeglich]); der Knopf fehlt sonst.
  Future<void> _zumStandort() async {
    setState(() => _standortLaeuft = true);
    final ort = await NativeImageConverter.aktuellerStandort();
    if (!mounted) return;
    setState(() => _standortLaeuft = false);
    if (ort == null) {
      melde.warnung(AppTexte.of(context).karteStandortNichtErmittelbar);
      return;
    }
    if (_mode == Kartenansicht.globus) {
      final c = _ensureGlobeController();
      c.focusOnCoordinates(
        GlobeCoordinates(ort.breite, ort.laenge),
        animate: true,
      );
      // Nah genug, um die Gegend zu erkennen, aber nicht so nah, dass nur
      // noch verwaschene Textur zu sehen ist (siehe [zoomHinweisAb]).
      final ziel = math.min(zoomHinweisAb, c.maxZoom);
      if (c.zoom < ziel) {
        c.setZoom(ziel);
        _onGlobeZoomChanged(ziel);
      }
    } else {
      _flacheKarte.move(ll.LatLng(ort.breite, ort.laenge), 14);
      setState(() => _flacherZoom = 14);
    }
  }

  /// Gruppiert neu, sobald sich die Zoomstufe um einen ganzen Schritt
  /// geändert hat.
  ///
  /// Auf ganze Stufen gerundet, weil `onPositionChanged` bei einer
  /// laufenden Zoomgeste in jedem Frame feuert – ohne diese Rundung würde
  /// die komplette Markerliste dutzendfach pro Sekunde neu aufgebaut.
  void _onFlatPositionChanged(MapCamera camera, bool hasGesture) {
    if (_ausschnittListe) {
      _ausschnittTakt?.cancel();
      _ausschnittTakt = Timer(const Duration(milliseconds: 250), () {
        if (mounted) setState(() => _ausschnitt = camera.visibleBounds);
      });
    }
    final stufe = camera.zoom.roundToDouble();
    if (stufe == _flacherZoom) return;
    setState(() => _flacherZoom = stufe);
  }
}

/// Die Fotos im sichtbaren Ausschnitt der Karte, jüngstes zuerst – wie
/// Immichs Zeitleiste zum Kartenausschnitt. Ein Foto öffnet sich in der
/// Vollansicht mit genau dieser Liste zum Blättern.
class _Ausschnittliste extends StatefulWidget {
  const _Ausschnittliste({
    required this.ids,
    required this.library,
    required this.onOeffnen,
  });

  /// Die Fotos im Ausschnitt, jüngstes zuerst.
  final List<String> ids;
  final LibraryState library;
  final void Function(List<String> ids, String id) onOeffnen;

  @override
  State<_Ausschnittliste> createState() => _AusschnittlisteState();
}

class _AusschnittlisteState extends State<_Ausschnittliste> {
  /// Die Kacheln zu [_Ausschnittliste.ids] – schlanke Zeilen, geholt erst,
  /// wenn die Liste offen ist (#536). Bis dahin trug die Karte dafür die
  /// vollen Zeilen aller verorteten Fotos mit sich.
  List<Rasterzeile> _kacheln = const [];

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void didUpdateWidget(_Ausschnittliste alt) {
    super.didUpdateWidget(alt);
    if (!listEquals(alt.ids, widget.ids)) _lade();
  }

  Future<void> _lade() async {
    final ids = widget.ids;
    final kacheln = await widget.library.db.rasterzeilenFuer(ids);
    if (mounted && identical(ids, widget.ids)) {
      setState(() => _kacheln = kacheln);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final aufnahmen = _kacheln;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              t.karteImAusschnitt(widget.ids.length),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Expanded(
            child: widget.ids.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        t.karteAusschnittLeer,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 110,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                    itemCount: aufnahmen.length,
                    itemBuilder: (context, i) => AssetThumbnailTile(
                      asset: aufnahmen[i],
                      paths: widget.library.paths,
                      onTap: () => widget.onOeffnen([
                        for (final a in aufnahmen) a.id,
                      ], aufnahmen[i].id),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Die Knopfleiste, die auf beiden Kartenarten rechts unten sitzt.
///
/// Bewusst ein gemeinsames Widget für Globus und flache Karte: Zwei
/// Leisten, die gleich aussehen sollen, laufen sonst früher oder später
/// auseinander. Was sie tun, unterscheidet sich – wie sie aussehen und
/// wo sie sitzen, nicht.
/// Ein Marker auf der flachen Karte: das Vorschaubild des jüngsten Fotos
/// seiner Gruppe, bei mehreren zusätzlich deren Anzahl.
class _MapThumbMarker extends StatelessWidget {
  /// Das Foto, das die Gruppe vertritt; `null`, solange es nachgeladen
  /// wird.
  final Rasterzeile? vorschau;

  /// Wie viele Fotos an diesem Punkt zusammengefasst sind.
  final int anzahl;
  final StoragePaths paths;
  const _MapThumbMarker({
    required this.vorschau,
    required this.anzahl,
    required this.paths,
  });

  @override
  Widget build(BuildContext context) {
    final thumbPath = vorschau?.thumbnailRelativePath;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final masse = deckendeDekodiermasse(
      kachelBreite: 40,
      kachelHoehe: 40,
      bildBreite: vorschau?.widthPx,
      bildHoehe: vorschau?.heightPx,
      pixelverhaeltnis: dpr,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
          ),
          child: ClipOval(
            child: thumbPath != null
                ? bibliotheksbild(
                    paths,
                    thumbPath,
                    fit: BoxFit.cover,
                    // Auf Markergröße dekodieren statt auf die volle
                    // Vorschaugröße – derselbe Grund wie bei
                    // [AssetThumbnailTile]: Der Kreis ist 40 Punkte groß,
                    // die Datei auf der Platte 400 Pixel breit. Und aus
                    // demselben Grund nur eine Kante: Beide zusammen
                    // stauchten das Bild, siehe [deckendeDekodiermasse].
                    cacheWidth: masse.breite,
                    cacheHeight: masse.hoehe,
                    errorBuilder: (_, _, _) => _fallbackIcon(),
                  )
                : _fallbackIcon(),
          ),
        ),
        if (anzahl > 1)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 1,
              ),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: Text(
                '$anzahl',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _fallbackIcon() => Container(
    color: Colors.grey.shade800,
    alignment: Alignment.center,
    child: Icon(
      vorschau?.type == 'VIDEO' ? Icons.videocam : Icons.image,
      color: Colors.white70,
      size: 18,
    ),
  );
}

/// Pin-Nadel für den Globus-Modus (statt einer vom Bibliotheks-eigenen
/// Kugel-Renderer gezeichneten, bei Zoom leicht überdimensionierten
/// Ellipse) – ein normales, gestochen scharfes Flutter-Icon, das über
/// [Point.labelBuilder] exakt an der Foto-Koordinate verankert wird
/// (Spitze der Nadel = Position). Bei mehreren Fotos am selben
/// Raster-Punkt zeigt ein kleines Badge die Anzahl.
/// Wie weit die Spitze von [Icons.location_pin] über der Unterkante ihres
/// Kastens sitzt, bei [pinGroesse] Punkt Schriftgröße.
///
/// **Gemessen und nicht geschätzt** (siehe `globus_pin_test.dart`): Die
/// Glyphe füllt ihren Kasten nicht aus, ihre Tinte endet bei 25,75 von 34
/// Punkten. Die Bibliothek setzt aber die **Unterkante** des Widgets auf
/// den Ort — die Spitze zeigte damit 8,25 Punkte zu weit nach Norden. Auf
/// dem herausgezoomten Globus (Radius 400 Punkte) sind das 1,18 Grad oder
/// rund 130 Kilometer: Flensburg landete im Kattegat.
const double pinSpitzeUeberKante = 8.25;

/// Die Kantenlänge des Pins. Muss mit der Schriftgröße übereinstimmen —
/// ein schmalerer Kasten quetscht die Glyphe aus der Mitte, und dann
/// stimmt auch die Ost-West-Lage nicht mehr. Gemessen: im 30 Punkte
/// breiten Kasten saß die Tinte 1,9 Punkte rechts der Mitte, im 34 Punkte
/// breiten nur noch 0,1.
const double pinGroesse = 34;

/// Die halbe Höhe der Ereignisraute.
///
/// Bei einer Raute ist die **Mitte** die Aussage und nicht die Unterkante:
/// Sie zeigt auf einen Ort, sie steht nicht auf ihm. Ohne diese
/// Verschiebung säße die ganze Raute nördlich des Ereignisses.
const double rauteHalb = 8;

class _GlobePin extends StatelessWidget {
  final int count;
  const _GlobePin({required this.count});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: pinGroesse,
      height: pinGroesse,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(
            Icons.location_pin,
            color: Colors.redAccent,
            size: pinGroesse,
            shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
          ),
          if (count > 1)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: Colors.white, width: 1),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ein Lebensereignis auf dem Globus.
///
/// Dieselbe Raute wie auf der Familienkarte, nur kleiner: Der Globus
/// zeigt die halbe Welt auf einmal, und eine Marke in Kartengrösse deckte
/// dort ganze Länder zu.
class _GlobusEreignis extends StatelessWidget {
  final IconData symbol;
  const _GlobusEreignis({required this.symbol});

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: rauteHalb * 2,
        height: rauteHalb * 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: farben.primaryContainer,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Transform.rotate(
          angle: -math.pi / 4,
          child: Icon(symbol, size: 9, color: farben.onPrimaryContainer),
        ),
      ),
    );
  }
}
