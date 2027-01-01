import '../services/datierungstext.dart';
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:photo_view/photo_view.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:kern/abgleich/verbindung.dart' show KeineVerbindung;
import 'package:kern/db/database.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/asset_format.dart';
import '../services/bilddekodierung.dart';
import 'package:kern/services/blur_detection.dart';
import '../services/export_service.dart';
import '../services/rasterauswahl.dart';
import '../services/sichtungsmerker.dart';
import 'package:kern/services/fokuspunkt.dart';
import 'package:kern/services/textstellen.dart';
import 'package:kern/services/storage_paths.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/tastenkuerzel.dart' show schreibtGerade;
import '../widgets/bild_zoom_gesten.dart';
import '../widgets/hdr_bild.dart';
import '../services/hdr_anzeige.dart';
import 'package:kern/db/rasterzeile.dart' show hdrFassung;
import '../widgets/asset_info_sheet.dart';
import '../widgets/automatisch_zugeordnet_marke.dart';
import '../widgets/gesichtsmenue.dart';
import '../widgets/gesichtsrahmen.dart';
import '../widgets/tippfaenger.dart';
import '../widgets/freistellen_start.dart';
import '../widgets/hochskalieren_dialog.dart';
import '../widgets/live_effekt_start.dart';
import '../services/hochskalieren_ablegen.dart' show Hochskalierablage;
import '../services/live_effekte_dienst.dart' show LiveEffekt;
import '../services/gesicht_von_hand.dart';
import '../widgets/fokusrahmen.dart';
import '../widgets/textrahmen.dart';
import '../widgets/live_photo_view.dart';
import '../widgets/metadata_editor_dialog.dart';
import '../widgets/panorama_360_view.dart';
import '../widgets/person_picker_dialog.dart';
import '../widgets/video_playback.dart';
import '../widgets/selection_action_bar.dart'
    show
        angabenKopieren,
        confirmDialog,
        runAngabenUebertragen,
        runBatchPasteDevelop;
import 'develop_screen.dart';
import 'person_detail_screen.dart';
import 'image_editor_screen.dart';
import 'similar_photos_screen.dart';
import 'video_trim_screen.dart';
import '../services/bearbeitung_zuruecknehmen.dart';
import '../services/bearbeitungsbruecke.dart';
import '../services/bearbeitungsprogramme.dart';
import '../services/darktable_bruecke.dart';
import '../services/fremdprogramme.dart';
import '../services/xmp_writer.dart';
import '../services/meldungsdienst.dart';
import '../services/zweitfenster.dart';
import '../services/zuletzt_verlauf.dart';
import 'package:kern/services/zuletzt.dart' show zuletztAngesehenAb;
import '../widgets/bibliotheksbild.dart';
import '../widgets/heikel_hinweis.dart';

enum _ContextMenuAction {
  showInTimeline,
  showSimilar,
  editMetadata,
  entwicklungEinfuegen,
  originalHerstellen,
  hochskalieren,
  schaerfen,
  freistellen,
  liveLangzeitbelichtung,
  liveAbpraller,
  angabenKopieren,
  angabenEinfuegen,
}

/// Obergrenze für die Dekodierauflösung (längste Kante) in der
/// Vollbildansicht. Ohne diese Grenze dekodiert `Image`/`PhotoView` ein Foto
/// in seiner vollen Originalauflösung (z.B. 48 MP ≈ 195 MB als RGBA-Bitmap)
/// direkt in Flutters Bild-Cache, dessen Standardgröße nur 100 MB beträgt –
/// schon ein einzelnes solches Foto sprengt den Cache, schnelles Durchwischen
/// führt dann zu ständigem Neu-Dekodieren statt Caching. 4096px liegt über
/// der längsten Kante praktisch aller Consumer-Kamera-/Smartphone-Fotos
/// (meist ≤ 4032-6000px), sodass normale Fotos unangetastet bleiben, während
/// Ausreißer (Panoramen, große Screenshots, 48-MP-Fotos) sinnvoll begrenzt
/// werden – bei aktiviertem Zoom in [PhotoView] bleibt trotzdem genug
/// Auflösung für deutliches Hineinzoomen übrig.
///
/// Die Zahl selbst steht seit der 17. Prüfrunde in
/// [maxDekodierKante]: Drei weitere Stellen zeigten dieselben Dateien
/// ohne Deckel, weil sie hier stand und sonst nirgends.

class AssetViewerScreen extends StatefulWidget {
  final List<AssetData> assets;
  final int initialIndex;
  final StoragePaths paths;
  final AppDatabase db;

  /// Nur nötig, wenn in [assets] gesperrte (verschlüsselte) Fotos vorkommen
  /// können (aktuell nur [LockedFolderScreen]) – wird für [onLock] und zum
  /// On-demand-Entschlüsseln beim Anzeigen gebraucht. Bei unverschlüsselten
  /// Listen kann der Parameter entfallen.
  final LibraryState? library;
  final Future<void> Function(AssetData asset)? onToggleFavorite;

  /// Was „In den Papierkorb“ hier heisst – für den Knopf **und** die
  /// Taste ⌫. Im Album zum Beispiel auch: aus dem Album nehmen. Ohne
  /// Angabe legt die Sichtung nur in den Papierkorb.
  final Future<void> Function(AssetData asset)? onDelete;

  /// Macht [onDelete] für „Rückgängig“ wieder gut. Ohne Angabe kommt die
  /// Aufnahme nur aus dem Papierkorb zurück – richtig, solange [onDelete]
  /// nichts anderes tut.
  final Future<void> Function(AssetData asset)? onRestore;
  final Future<void> Function(AssetData asset)? onLock;

  /// Sichtungs-Modus (Culling): zeigt eine kompakte Hinweisleiste statt des
  /// Filmstreifens und schaltet ein Tastenkürzel zum Ablehnen (⌫ → Papierkorb
  /// + automatisch zum nächsten Foto) frei, ohne dabei den ganzen Screen zu
  /// schließen (anders als der reguläre Löschen-Knopf/[onDelete]). Für den
  /// schnellen Durchlauf frisch importierter oder noch unbewerteter Fotos.
  final bool cullingMode;

  /// Wo die Arbeitskopien für darktable liegen. Ohne Angabe der Ordner
  /// aus [programme]; ein Test gibt einen eigenen.
  final DarktableBruecke? darktable;

  /// Die Programme unter „Bearbeiten in“ (#499). Ohne Angabe die eine
  /// Liste der App ([Bearbeitungsprogramme.standard]); ein Test gibt eine
  /// mit nachgestellter Erkennung und einem Start, der nichts startet.
  final Bearbeitungsprogramme? programme;

  const AssetViewerScreen({
    super.key,
    required this.assets,
    required this.initialIndex,
    required this.paths,
    required this.db,
    this.library,
    this.onToggleFavorite,
    this.onDelete,
    this.onRestore,
    this.onLock,
    this.cullingMode = false,
    this.darktable,
    this.programme,
  });

  @override
  State<AssetViewerScreen> createState() => _AssetViewerScreenState();
}

class _AssetViewerScreenState extends State<AssetViewerScreen>
    implements Zweitquelle {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _currentIndex = widget.initialIndex;

  /// Für die Positionierung des Teilen-Dialog-Popovers (siehe _shareAsset)
  /// – auf macOS/iPad erscheint der native Teilen-Dialog als Popover, das
  /// sich an einem Referenz-Rechteck ausrichtet, statt einfach zentriert zu
  /// erscheinen.
  final GlobalKey _shareButtonKey = GlobalKey();

  /// Der Kontext einer rechten Maustaste ist das sichtbare Foto, nicht das
  /// ganze Fenster mitsamt AppBar und optionalem Informationspanel.
  final GlobalKey _bildbereichKey = GlobalKey();

  /// Lokale, veränderliche Kopie von [AssetViewerScreen.assets] – nötig,
  /// damit Bearbeitungen in der Info-Ansicht (Datum/Ort/Beschreibung) und
  /// das Favorit-Umschalten sich sofort in dieser Ansicht widerspiegeln,
  /// statt nur in der DB und erst nach erneutem Öffnen sichtbar zu werden.
  final List<AssetData> _assets = [];

  /// Zeigt die Info-Ansicht als festes Seitenpanel statt als Bottom Sheet,
  /// das das Bild überlappen würde.
  bool _showInfo = false;

  /// Ob die erkannten Gesichter als Rahmen über dem Foto liegen.
  ///
  /// Gilt für die ganze Sitzung dieser Ansicht, also auch beim
  /// Weiterblättern – wer wissen will, wer auf den Fotos ist, will das
  /// meist für mehrere hintereinander und nicht für genau eines.
  bool _gesichterZeigen = false;

  /// Ob gerade ein Rahmen um ein übersehenes Gesicht aufgezogen wird.
  ///
  /// **Warum das hier steht und nicht nur in der Gesichts-Bearbeitung.**
  /// Ein Gesicht nachzutragen hiess bisher: Menü öffnen, in einen zweiten
  /// Bildschirm wechseln, dort dasselbe Foto noch einmal laden. Der Weg
  /// war so lang, dass man ihn nicht geht, während man Fotos ansieht – und
  /// genau dort fällt auf, dass jemand fehlt.
  ///
  /// Solange er an ist, sind die Rahmen zwingend sichtbar (man zieht nicht
  /// blind neben ein Gesicht, das schon einen hat) und PhotoView bekommt
  /// keine Gesten mehr: Ziehen verschiebt sonst das Bild, statt zu malen.
  bool _gesichtAufziehen = false;

  /// Ob beiseitegelegte Gesichter grau mit im Bild stehen (#495).
  ///
  /// Gewöhnlich nicht: Wer ein Plakatgesicht weggelegt hat, will es nicht
  /// bei jedem Ansehen wiedersehen. Wer eines zurückholen will, schaltet
  /// sie über das Menü ein – bisher ging das nur in der
  /// Gesichts-Bearbeitung. Wie [_gesichterZeigen] für die ganze Sitzung.
  bool _beiseitegelegteZeigen = false;

  /// Zählt jede Änderung an den Gesichtern. Die Seiten und die
  /// Info-Ansicht laden daraufhin neu – eine Erkennung, die über das Menü
  /// gelöscht wurde, stünde sonst weiter im Bild.
  int _gesichterStand = 0;

  /// Ob die gelesenen Textstellen als Kästen über dem Foto liegen (siehe
  /// [Textrahmen]). Wie bei den Gesichtern eine Sitzungseinstellung: Man
  /// schaltet sie für ein Schild ein und gleich danach wieder aus.
  bool _textZeigen = false;

  /// Wo die Kamera scharfgestellt hat, als Rahmen über dem Foto (#511).
  /// Für die Sitzung, wie die Textkästen – gerade beim Aussortieren
  /// schaltet man ihn an und lässt ihn an.
  bool _fokusZeigen = false;

  /// Fokus-Peaking (nur im Sichtungs-Modus verfügbar, siehe _CullingHintBar):
  /// hebt lokal scharfe Kanten farbig hervor, ergänzt den reinen
  /// Schärfe-Score um eine ortsaufgelöste Rückmeldung.
  bool _focusPeakingEnabled = false;

  /// Drittel-Raster über dem Foto – zum Beurteilen des Bildaufbaus beim
  /// Sichten, wie bei Excire 2027 und digiKam.
  bool _drittelRaster = false;

  /// Schwellenwert für "Augen geschlossen" – siehe EyeStateService, der
  /// Score ist die Wahrscheinlichkeit "Augen offen".
  /// Ob KEIN Gesicht dieses Fotos scharf genug ist (siehe
  /// [gesichtUnscharfSchwelle]).
  ///
  /// Das schärfste zählt, nicht der Durchschnitt: Auf einem Gruppenbild ist
  /// hinten fast immer jemand weich, und das ist kein Grund, die Aufnahme
  /// wegzuwerfen. Erst wenn auch der beste Kopf unscharf ist, hat man ein
  /// Bild ohne brauchbares Gesicht.
  bool _currentGesichterUnscharf = false;

  /// Prüft, ob die Gesichter des aktuellen Fotos alle zu weich sind.
  ///
  /// Hiess bis Fassung 63 `_refreshClosedEyesFlag` und prüfte zusätzlich
  /// den Augenzustand – der steht jetzt im Serienvergleich, neben dem
  /// Gesicht, über das er etwas sagt.
  Future<void> _pruefeGesichtsschaerfe() async {
    if (!widget.cullingMode) return;
    final assetId = _assets[_currentIndex].id;
    final faces = await widget.db.facesForAsset(assetId);
    final gemessen = [
      for (final f in faces)
        if (!f.isIgnored && f.schaerfe != null) f.schaerfe!,
    ];
    final unscharf =
        gemessen.isNotEmpty &&
        gemessen.reduce((a, b) => a > b ? a : b) < gesichtUnscharfSchwelle;
    if (mounted && _assets[_currentIndex].id == assetId) {
      setState(() => _currentGesichterUnscharf = unscharf);
    }
  }

  /// Diaschau: rückt automatisch alle [_slideshowInterval] zum nächsten
  /// Foto vor, bis manuell gestoppt oder manuell navigiert wird (siehe
  /// _goToPrevious/_goToNext/_jumpToIndex – die stoppen die Diaschau, damit
  /// sie nicht mitten in einer bewussten Interaktion weiterspringt).
  static const _slideshowInterval = Duration(seconds: 4);
  Timer? _slideshowTimer;
  bool _slideshowActive = false;

  // ---- Nachbarfoto vorladen (#676) ----

  /// Hält das Bild des Fotos, zu dem man als Nächstes blättert.
  final _vorlader = Bildvorlader();

  /// Welches Foto [_vorlader] gerade hält oder lädt.
  String? _vorgeladen;

  /// In welche Richtung zuletzt geblättert wurde: 1 vorwärts, -1 zurück.
  /// Wer sichtet, geht fast immer weiter in dieselbe Richtung – das Foto
  /// auf der anderen Seite hat er gerade gesehen.
  var _richtung = 1;

  /// Das Vorladen beginnt erst, wenn man auf einem Foto stehen bleibt.
  /// Wer die Pfeiltaste hält, überspringt Fotos; für jedes eines zu
  /// dekodieren, nähme dem gezeigten die Rechenzeit.
  Timer? _vorladeUhr;
  static const _vorladeVerzoegerung = Duration(milliseconds: 150);

  /// Zählt jeden neuen Plan; ein älterer, der noch auf seine Datei
  /// wartet, lädt danach nichts mehr.
  var _vorladeLauf = 0;

  /// „Zuletzt angesehen“ (#764): Ein Foto zählt erst, wenn es
  /// [zuletztAngesehenAb] lang zu sehen war – wer mit der Pfeiltaste
  /// durchläuft, hat die Fotos dazwischen nicht angesehen.
  Timer? _verlaufUhr;

  void _planeVerlauf() {
    _verlaufUhr?.cancel();
    if (_assets.isEmpty) return;
    final a = _currentAsset;
    // Gesperrtes und der Papierkorb kommen nicht in den Verlauf.
    if (a.isLocked || a.isTrashed) return;
    _verlaufUhr = Timer(zuletztAngesehenAb, () {
      if (mounted && _assets.isNotEmpty && _currentAsset.id == a.id) {
        unawaited(Zuletztverlauf.merkeAngesehen(a));
      }
    });
  }

  /// Lädt das Nachbarfoto in Blätterrichtung vor und verwirft ein
  /// vorgeladenes, das nicht mehr der Nachbar ist.
  ///
  /// Es kommt, wo es die Seite selbst holen würde ([begrenztesBild] aus
  /// [_vorladbar]) – nur so findet die Seite es im Bildspeicher.
  void _planeVorladen() {
    _vorladeUhr?.cancel();
    final i = _currentIndex + _richtung;
    final nachbar = _assets.isNotEmpty && i >= 0 && i < _assets.length
        ? _assets[i]
        : null;
    if (nachbar != null && nachbar.id == _vorgeladen) return;
    final lauf = ++_vorladeLauf;
    final gezeigt = _assets.isEmpty ? null : _currentAsset.id;
    _vorlader.loslassen(behalten: _vorgeladen == gezeigt);
    _vorgeladen = null;
    if (nachbar == null) return;
    _vorladeUhr = Timer(_vorladeVerzoegerung, () async {
      _vorgeladen = nachbar.id;
      final datei = await _vorladbar(nachbar);
      if (!mounted || lauf != _vorladeLauf || datei == null) return;
      await _vorlader.lade(
        begrenztesBild(datei),
        konfiguration: createLocalImageConfiguration(context),
      );
    });
  }

  /// Die Datei, die die Seite von [a] zeigen würde – oder `null`, wo
  /// Vorladen mehr kostet als es bringt: ein Video, eine 360°-Aufnahme
  /// (eigene Anzeige), ein gesperrtes Foto (es würde dafür entschlüsselt)
  /// und ein Original, das eine verbundene Bibliothek erst vom Server
  /// holen müsste.
  Future<File?> _vorladbar(AssetData a) async {
    if (a.type != 'IMAGE' || a.isLocked || isEquirectangular360(a)) {
      return null;
    }
    final pfade = widget.paths;
    final relativ = displayRelativePath(a, mitAnsichtsbild: false);
    try {
      if (pfade.beschaffe != null &&
          !pfade.istReferenziert(relativ) &&
          !await pfade.absolute(relativ).exists()) {
        return null;
      }
      return await pfade.bereit(relativ);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _assets.addAll(widget.assets);
    unawaited(_pruefeGesichtsschaerfe());
    _programme.addListener(_programmeGeaendert);
    unawaited(_programme.laden());
    unawaited(_ermittleArbeitsstaende(_currentAsset));
    Zweitfenster.instanz.addListener(_zweitfensterGeaendert);
    _zweitfensterNachfuehren();
    _planeVorladen();
    _planeVerlauf();
    if (widget.cullingMode) unawaited(Sichtungsmerker.lade());
  }

  // ---- Zweites Fenster (#511) ----

  /// Ist das zweite Fenster offen, zeigt es das Foto dieser Seite.
  void _zweitfensterNachfuehren() {
    final z = Zweitfenster.instanz;
    if (!z.offen || _assets.isEmpty || _currentAsset.isLocked) return;
    z.zeige(_currentAsset.id, db: widget.db, pfade: widget.paths, quelle: this);
  }

  /// Für den Knopf, der sein Symbol wechselt.
  void _zweitfensterGeaendert() {
    if (mounted) setState(() {});
  }

  Future<void> _zweitfensterUmschalten() async {
    final z = Zweitfenster.instanz;
    await z.umschalten(titel: AppTexte.of(context).zweitfensterTitel);
    _zweitfensterNachfuehren();
  }

  /// Nur für die Unterschrift von [_handleKeyEvent], die den Knoten
  /// nicht braucht.
  final _zweitKnoten = FocusNode(skipTraversal: true);

  @override
  KeyEventResult zweitTaste(KeyEvent event) =>
      mounted ? _handleKeyEvent(_zweitKnoten, event) : KeyEventResult.ignored;

  @override
  void dispose() {
    Zweitfenster.instanz
      ..removeListener(_zweitfensterGeaendert)
      ..meldeAb(this);
    _zweitKnoten.dispose();
    _programme.removeListener(_programmeGeaendert);
    _slideshowTimer?.cancel();
    _vorladeUhr?.cancel();
    _verlaufUhr?.cancel();
    _vorlader.loslassen();
    // Der PageController haengt als ChangeNotifier an der PageView; ohne
    // dies blieb er bei jedem geoeffneten Vollbild zurueck.
    _controller.dispose();
    super.dispose();
  }

  AssetData get _currentAsset => _assets[_currentIndex];

  void _replaceAsset(AssetData updated) {
    final index = _assets.indexWhere((a) => a.id == updated.id);
    if (index == -1) return;
    setState(() => _assets[index] = updated);
  }

  /// Liest die Aufnahme [id] neu – die, an der gearbeitet wurde, nicht die
  /// gerade gezeigte. Nach einem Bearbeiten oder einer Rückfrage konnte
  /// vorher längst ein anderes Foto zu sehen sein, und aufgefrischt wurde
  /// dann dieses; das bearbeitete zeigte weiter die alte Datei (#428).
  Future<void> _refreshAsset(String id) async {
    final updated = await widget.db.assetById(id);
    if (updated != null) _replaceAsset(updated);
  }

  void _toggleInfo() => setState(() => _showInfo = !_showInfo);

  bool get _hasPrevious => _currentIndex > 0;
  bool get _hasNext => _currentIndex < _assets.length - 1;

  void _goToPrevious() {
    _diaschauBeenden();
    if (_hasPrevious) {
      _controller.previousPage(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _goToNext() {
    _diaschauBeenden();
    if (_hasNext) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _jumpToIndex(int index) {
    _diaschauBeenden();
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _toggleSlideshow() =>
      _slideshowActive ? _stopSlideshow() : _startSlideshow();

  void _startSlideshow() {
    _slideshowTimer?.cancel();
    setState(() => _slideshowActive = true);
    _slideshowTimer = Timer.periodic(
      _slideshowInterval,
      (_) => _advanceSlideshow(),
    );
  }

  void _stopSlideshow() {
    _slideshowTimer?.cancel();
    _slideshowTimer = null;
    if (mounted) setState(() => _slideshowActive = false);
  }

  /// Beendet eine laufende Diaschau – zu Beginn jeder bewussten
  /// Interaktion: Blättern, und jede Aktion mit Rückfrage oder eigenem
  /// Bildschirm. Sonst blätterte der Timer unter dem Fenster weiter, und
  /// was danach geschah, traf das Foto, das gerade zu sehen war – nicht
  /// das, nach dem gefragt wurde (#428).
  void _diaschauBeenden() {
    if (_slideshowActive) _stopSlideshow();
  }

  /// Ob die Diaschau jetzt weiterblättern darf.
  ///
  /// Nicht, solange etwas über der Ansicht liegt (ein Fenster, ein anderer
  /// Bildschirm), das Rechtsklick-Menü offen ist oder in der Info-Leiste
  /// geschrieben wird: Die Leiste hängt am gezeigten Foto und speichert
  /// erst beim Verlassen des Feldes, ein Weiterblättern verwarf den
  /// getippten Text (#428). Danach geht es von selbst weiter.
  bool get _diaschauDarfBlaettern =>
      mounted &&
      (ModalRoute.isCurrentOf(context) ?? true) &&
      !_menue.isOpen &&
      !schreibtGerade();

  /// Vom Diaschau-Timer aufgerufen – bewusst NICHT über [_goToNext], da das
  /// die Diaschau als "manuelle Interaktion" sofort wieder stoppen würde.
  /// Am Ende der Liste angekommen: von vorn beginnen statt abzubrechen.
  void _advanceSlideshow() {
    if (!_diaschauDarfBlaettern) return;
    if (_hasNext) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    } else {
      _controller.animateToPage(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Wer in der Info-Leiste schreibt, meint das Zeichen, nicht das
    // Kürzel – auch Pfeile und Leertaste gehören dann dem Feld.
    if (schreibtGerade()) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _goToPrevious();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _goToNext();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      // Ein offenes Rechtsklick-Menü zuerst: Escape schliesst das Menü,
      // nicht die Vollansicht dahinter.
      if (_menue.isOpen) {
        _menue.close();
      } else {
        Navigator.of(context).maybePop();
      }
      return KeyEventResult.handled;
    }
    // Umschalt + Ziffer bewertet und geht weiter (#790); in der Sichtung
    // mit „Nach dem Bewerten weiter“ auch ohne Umschalt.
    final umschalt = HardwareKeyboard.instance.isShiftPressed;
    final ziffer = zifferntaste(event, umschalt: umschalt);
    final weiter =
        umschalt || (widget.cullingMode && Sichtungsmerker.weiter.value);
    final rating = bewertungFuerZiffer(ziffer);
    if (rating != null) {
      if (weiter) {
        _bewerteUndWeiter(event, () => _setRating(rating));
      } else {
        _setRating(rating);
      }
      return KeyEventResult.handled;
    }
    final farbe = farbmarkeFuerZiffer(ziffer);
    if (farbe != null) {
      if (weiter) {
        _bewerteUndWeiter(
          event,
          () => _setColorLabel(farbe, umschalten: false),
        );
      } else {
        _setColorLabel(farbe);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace ||
        event.logicalKey == LogicalKeyboardKey.delete) {
      // Gehalten wiederholt die Taste sich: In der Sichtung ginge so ohne
      // Rückfrage eine ganze Serie in den Papierkorb.
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      if (widget.cullingMode) {
        _rejectCurrent();
      } else if (widget.onDelete != null) {
        _confirmAndDeleteCurrent();
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyF &&
        widget.onToggleFavorite != null) {
      _toggleFavorite();
      return KeyEventResult.handled;
    }
    // Die Sichthilfen auf je einer Taste: Beim Sichten liegt die Hand auf
    // der Tastatur, und ein Knopf in der Leiste hiesse, zur Maus zu greifen.
    if (event.logicalKey == LogicalKeyboardKey.keyR) {
      setState(() => _drittelRaster = !_drittelRaster);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyP) {
      setState(() => _focusPeakingEnabled = !_focusPeakingEnabled);
      return KeyEventResult.handled;
    }
    // Das zweite Fenster der Sichtung (#511), auf einer Taste wie die
    // Sichthilfen.
    if (event.logicalKey == LogicalKeyboardKey.keyZ &&
        event is KeyDownEvent &&
        Zweitfenster.verfuegbar) {
      unawaited(_zweitfensterUmschalten());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Verschiebt das aktuelle Foto in den Papierkorb und springt automatisch
  /// zum nächsten weiter, statt (wie der Lösch-Knopf) den ganzen Screen zu
  /// schließen – gemeinsame Grundlage für [_rejectCurrent] (Sichtungs-Modus,
  /// ungefragt) und [_confirmAndDeleteCurrent] (normales Tastenkürzel, mit
  /// Bestätigung). Ist die Liste danach leer, schließt sich der Screen.
  ///
  /// [abgelehnt] ist die Aufnahme, die zu sehen war, als die Aktion begann
  /// – vor einer Rückfrage festgehalten, nicht erst danach gelesen (#428).
  Future<void> _removeAndAdvance(AssetData abgelehnt) async {
    if (_loescht) return;
    final platz = _assets.indexWhere((a) => a.id == abgelehnt.id);
    if (platz == -1) return;
    _loescht = true;
    try {
      final wasLastIndex = platz == _assets.length - 1;
      // Über denselben Weg wie der Knopf: Was „Löschen“ hier heisst,
      // weiss der Aufrufer. Im Album nahm die Taste das Foto sonst nicht
      // aus dem Album, beim Wiederherstellen stand es wieder darin.
      final loeschen = widget.onDelete;
      if (loeschen != null) {
        await loeschen(abgelehnt);
      } else {
        await widget.db.fuehreAus(InDenPapierkorb([abgelehnt.id]));
      }
      if (!mounted) return;
      final t = AppTexte.of(context);
      melde.hinweis(
        t.viewerImPapierkorb,
        aktion: (
          beschriftung: t.allgRueckgaengig,
          beiDruck: () => unawaited(_holeZurueck(abgelehnt, platz)),
        ),
      );
      // Das letzte Foto: schliessen, ohne die Liste vorher zu leeren. Die
      // Ansicht baut sich beim Schliessen noch auf und läse sonst das
      // Foto an einer Stelle, die es nicht mehr gibt (RangeError).
      if (_assets.length == 1) {
        Navigator.of(context).pop();
        return;
      }
      setState(() => _assets.removeWhere((a) => a.id == abgelehnt.id));
      if (wasLastIndex) {
        final newIndex = _assets.length - 1;
        setState(() => _currentIndex = newIndex);
        _controller.jumpToPage(newIndex);
      }
      // Auf den Platz des gelöschten rückt der Nachbar – meist schon
      // vorgeladen –, und dahinter steht ein neuer.
      _planeVorladen();
      _planeVerlauf();
    } finally {
      _loescht = false;
    }
  }

  /// Läuft schon ein Löschen, geht kein zweites los: Es träfe das Foto, das
  /// erst danach zu sehen ist.
  var _loescht = false;

  Future<void> _holeZurueck(AssetData aufnahme, int platz) async {
    final zurueck = widget.onRestore;
    if (zurueck != null) {
      await zurueck(aufnahme);
    } else {
      await widget.db.fuehreAus(AusDemPapierkorb([aufnahme.id]));
    }
    if (!mounted) return;
    final ziel = platz.clamp(0, _assets.length);
    setState(() {
      _assets.insert(ziel, aufnahme);
      _currentIndex = ziel;
    });
    _controller.jumpToPage(ziel);
    _planeVorladen();
    _planeVerlauf();
  }

  /// Nur im Sichtungs-Modus über das Tastenkürzel erreichbar (siehe
  /// [_handleKeyEvent]): bewusst OHNE Bestätigungsdialog. Der ganze Zweck des
  /// Sichtungs-Modus ist ein schneller Tastatur-Durchlauf; ein Dialog pro
  /// Ablehnung würde genau das verhindern (reversibel über den Papierkorb
  /// bleibt es trotzdem).
  Future<void> _rejectCurrent() {
    _diaschauBeenden();
    return _removeAndAdvance(_currentAsset);
  }

  /// Tastenkürzel ⌫/Delete AUSSERHALB des Sichtungs-Modus (siehe
  /// [_handleKeyEvent]): anders als [_rejectCurrent] MIT Bestätigungsdialog,
  /// da eine versehentliche Löschung beim normalen Durchblättern weniger zu
  /// erwarten ist als im dedizierten Sichtungs-Modus. Springt danach (wie
  /// [_rejectCurrent]) zum nächsten Foto weiter statt den Screen zu
  /// schließen – anders als der Maus-Lösch-Knopf, der bewusst schließt (eine
  /// gezielte Einzelaktion statt eines schnellen Tastatur-Durchlaufs).
  Future<void> _confirmAndDeleteCurrent() async {
    _diaschauBeenden();
    final asset = _currentAsset;
    final confirmed = await confirmDialog(
      context,
      AppTexte.of(context).loeschenTitel(1),
      AppTexte.of(context).loeschenHinweis(1),
    );
    if (!confirmed || !mounted) return;
    await _removeAndAdvance(asset);
  }

  Future<void> _toggleFavorite() async {
    if (widget.onToggleFavorite == null) return;
    final asset = _currentAsset;
    await widget.onToggleFavorite!(asset);
    await _refreshAsset(asset.id);
  }

  /// Gibt zurück, ob gelöscht wurde: „Abbrechen“ schloss sonst das Vollbild.
  Future<bool> _confirmAndDelete() async {
    if (widget.onDelete == null) return false;
    _diaschauBeenden();
    final asset = _currentAsset;
    final confirmed = await confirmDialog(
      context,
      AppTexte.of(context).loeschenTitel(1),
      AppTexte.of(context).loeschenHinweis(1),
    );
    if (!confirmed) return false;
    await widget.onDelete!(asset);
    return true;
  }

  void _showInTimeline() {
    final assetId = _currentAsset.id;
    final library = context.read<LibraryState>();
    library.requestTimelineHighlight(assetId);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _showSimilarImages() {
    _diaschauBeenden();
    final library = context.read<LibraryState>();
    final asset = _currentAsset;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SimilarPhotosScreen(library: library, sourceAsset: asset),
      ),
    );
  }

  Future<void> _openMetadataEditor() async {
    _diaschauBeenden();
    final asset = _currentAsset;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => MetadataEditorDialog(asset: asset, db: widget.db),
    );
    if (saved == true) await _refreshAsset(asset.id);
  }

  /// Nimmt jede Bearbeitung der gezeigten Aufnahme zurueck – siehe
  /// [originalWiederherstellen]. Mit Rueckfrage, wie in der Info-Ansicht.
  Future<void> _originalWiederherstellen() async {
    _diaschauBeenden();
    final t = AppTexte.of(context);
    final asset = _currentAsset;
    if (!await confirmDialog(
      context,
      t.infoOriginalHerstellen,
      t.infoOriginalHerstellenFrage,
      bestaetigen: t.infoOriginalHerstellen,
    )) {
      return;
    }
    await originalWiederherstellen(
      db: widget.db,
      paths: widget.paths,
      asset: asset,
    );
    if (!mounted) return;
    melde.erfolg(t.infoOriginalHergestellt);
    await _refreshAsset(asset.id);
  }

  /// Das Rechtsklick-Menü des Fotos (Issue #18).
  ///
  /// **Ein [MenuAnchor] statt `showMenu`.** `showMenu` legt ein modales
  /// Fenster mit eigener Sperrfläche über die App: Ein zweiter Rechtsklick
  /// schloss das Menü nur, und es blendete gut 300 ms lang aus. Wer gleich
  /// noch einmal klickte – wie man es am Desktop tut, um das Menü an eine
  /// andere Stelle zu holen –, sah das neue Menü über dem verblassenden
  /// alten. Der Anker ist nicht modal: Ein Rechtsklick daneben schliesst
  /// das alte Menü sofort und öffnet das neue an der neuen Stelle.
  final MenuController _menue = MenuController();

  /// Der Rahmen, auf den zuletzt rechts geklickt wurde.
  final _rahmenklick = Rahmenklick<FaceData>();

  /// Das Gesicht, für das das Menü gerade gilt – `null` für einen Klick
  /// daneben.
  FaceData? _menueGesicht;

  /// Die Gesichter des Fotos [_menueGesichterFuer] und ihre Namen – für
  /// die Sammeleinträge und deren Anzahl. Sie kommen nach, wenn das Menü
  /// schon offen ist (siehe [_menueGesichterLaden]).
  List<FaceData> _menueGesichter = const [];
  Map<String, String> _menueNamen = const {};
  String? _menueGesichterFuer;

  /// Ob das Menü Gesichtseinträge trägt: nur für Fotos, nicht für Videos
  /// und nichts aus dem gesperrten Ordner, und nur mit Bibliothek – das
  /// Löschen einer Erkennung räumt deren Ausschnitt dort mit weg.
  bool get _gesichtsmenue => _gesichtsmenueFuer(_currentAsset);

  bool _gesichtsmenueFuer(AssetData a) =>
      widget.library != null && a.type == 'IMAGE' && !a.isLocked;

  /// Ein Rechtsklick auf einen Gesichtsrahmen (#495): dasselbe Menü, mit
  /// den Einträgen für dieses Gesicht obenauf.
  void _gesichtRechtsklick(FaceData gesicht, Offset stelle) {
    _rahmenklick.merke(gesicht, stelle);
    _showContextMenu(stelle);
  }

  void _showContextMenu(Offset globalPosition) {
    // Jeder Punkt darin ändert die Aufnahme oder sucht sie dort, wo eine
    // gesperrte nicht steht (Zeitleiste, ähnliche Fotos) – siehe
    // [_bearbeitbar].
    if (!_bearbeitbar) return;
    final bildbereich =
        _bildbereichKey.currentContext?.findRenderObject() as RenderBox?;
    if (bildbereich == null) return;
    // Ein Rechtsklick auf einen Rahmen kommt hier ein zweites Mal an,
    // über den Erkenner der Fläche. An derselben Stelle und gleich danach
    // gilt deshalb weiter das Gesicht des Rahmens (siehe [Rahmenklick]).
    final gesicht = _rahmenklick.fuer(globalPosition);
    final asset = _currentAsset;
    setState(() {
      _menueGesicht = gesicht;
      // Die Zahlen eines anderen Fotos wären falsch; bis die eigenen da
      // sind, sind die Sammeleinträge ausgegraut.
      if (_menueGesichterFuer != asset.id) {
        _menueGesichter = const [];
        _menueNamen = const {};
        _menueGesichterFuer = asset.id;
      }
    });
    final lokal = bildbereich.globalToLocal(globalPosition);
    // Innerhalb des Fotobereichs bleiben: Ein Menü, das am Rand des
    // Bildbereichs ansetzt, lag sonst halb unter der Seitenleiste.
    _menue.open(
      position: Offset(
        lokal.dx.clamp(4.0, bildbereich.size.width - 4),
        lokal.dy.clamp(4.0, bildbereich.size.height - 4),
      ),
    );
    if (_gesichtsmenue) unawaited(_menueGesichterLaden(asset.id, gesicht?.id));
  }

  /// Holt die Gesichter für das offene Menü.
  ///
  /// **Erst nach dem Öffnen**, nicht davor: Läuft im Hintergrund eine
  /// Gesichtssuche, kann die Datenbank einen Moment brauchen – das Menü
  /// ginge dann bei jedem Rechtsklick auf ein Foto spürbar später auf. Die
  /// Einträge für das angeklickte Gesicht stehen sofort da; sie brauchen
  /// nur die Zeile, die der Rahmen schon hat.
  Future<void> _menueGesichterLaden(String assetId, String? gesichtId) async {
    final gesichter = await widget.db.facesForAsset(assetId);
    final personen = await widget.db.peopleForAsset(assetId);
    if (!mounted || _currentAsset.id != assetId) return;
    setState(() {
      _menueGesichter = gesichter;
      _menueNamen = {for (final p in personen) p.id: p.name};
      _menueGesichterFuer = assetId;
      // Die frische Zeile, nicht die des Rahmens: Sie kann inzwischen eine
      // andere Person tragen – oder gelöscht sein.
      if (gesichtId != null && _menueGesicht?.id == gesichtId) {
        FaceData? frisch;
        for (final g in gesichter) {
          if (g.id == gesichtId) frisch = g;
        }
        _menueGesicht = frisch;
      }
    });
  }

  late final Bearbeitungsprogramme _programme =
      widget.programme ?? Bearbeitungsprogramme.standard;

  /// Eine Einstellung hat sich geändert, oder die Erkennung ist fertig:
  /// Das Menü baut beim nächsten Öffnen mit der neuen Liste.
  void _programmeGeaendert() {
    if (!mounted) return;
    setState(() {});
    unawaited(_ermittleArbeitsstaende(_currentAsset));
  }

  /// Wie es um die Arbeitsordner der gezeigten Aufnahme steht, je
  /// Programm (#499). Das Menü baut bei jedem Neuaufbau des Vollbilds mit;
  /// Plattenzugriffe dort kosteten bei jedem Blättern und jedem Bild der
  /// Diaschau. Deshalb wird es beim Blättern einmal im Hintergrund
  /// ermittelt und nach jedem Öffnen und Übernehmen neu.
  ({String id, Map<String, Arbeitsstand> je})? _arbeitsstaende;

  Future<void> _ermittleArbeitsstaende(AssetData asset) async {
    if (widget.library == null || asset.type != 'IMAGE' || asset.isLocked) {
      return;
    }
    final je = <String, Arbeitsstand>{};
    for (final programm in _programme.alle) {
      try {
        je[programm.kennung] = await _brueckeFuer(programm).stand(asset.id);
      } on Object catch (e) {
        debugPrint('Arbeitsordner von ${programm.name}: $e');
      }
    }
    if (!mounted || _currentAsset.id != asset.id) return;
    setState(() => _arbeitsstaende = (id: asset.id, je: je));
  }

  /// Für welche Aufnahme gerade nachgefragt wird (siehe [_arbeitsstand]).
  String? _staendeFuer;

  /// Der Stand aus dem Zwischenspeicher. Gehört der zu einer anderen
  /// Aufnahme – nach dem Löschen rückt die nächste auf denselben Platz,
  /// ohne dass geblättert wurde –, wird einmal nachgefragt.
  Arbeitsstand _arbeitsstand(Fremdprogramm programm) {
    final asset = _currentAsset;
    if (_arbeitsstaende?.id == asset.id) {
      return _arbeitsstaende!.je[programm.kennung] ?? Arbeitsstand.keiner;
    }
    if (_staendeFuer != asset.id) {
      _staendeFuer = asset.id;
      unawaited(
        _ermittleArbeitsstaende(asset).whenComplete(() {
          if (_staendeFuer == asset.id) _staendeFuer = null;
        }),
      );
    }
    return Arbeitsstand.keiner;
  }

  /// Der Weg zu [programm]. Für darktable der eigene eines Tests, wenn er
  /// einen mitgibt.
  Bearbeitungsbruecke _brueckeFuer(Fremdprogramm programm) =>
      programm.art == Bekannt.darktable && widget.darktable != null
      ? widget.darktable!
      : _programme.bruecke(programm);

  /// Nur Fotos, und nichts aus dem gesperrten Ordner: Dessen Klartext hat
  /// in einem fremden Programm nichts zu suchen.
  bool get _kannBearbeitenIn =>
      widget.library != null &&
      _currentAsset.type == 'IMAGE' &&
      !_currentAsset.isLocked;

  /// Ein externes Original (#285) lässt sich nicht durch eine neue Fassung
  /// ersetzen; die Übernahme scheiterte erst ganz am Ende, nach der
  /// ganzen Arbeit im anderen Programm. Der eingebaute Editor sagt es
  /// vorher, genauso hier.
  bool _externOriginal(AssetData asset) {
    if (!widget.paths.istReferenziert(asset.relativePath)) return false;
    melde.warnung(AppTexte.of(context).katalogGrenzen);
    return true;
  }

  /// Name der Arbeitskopie (siehe [arbeitsname]).
  ({String name, String? frueher}) _arbeitsname(AssetData asset) =>
      arbeitsname(asset.originalFileName, asset.relativePath);

  /// Wie [_fuehreAus], für die Einträge, die an einem Programm hängen.
  Future<void> _mitProgramm(Future<void> Function() tun) async {
    if (!mounted) return;
    _diaschauBeenden();
    await tun();
  }

  /// Legt die Arbeitskopie für [programm] an und startet es (#347, #499).
  /// Nur darktable bekommt eine Beilage mit Sternen, Farbmarke und
  /// Schlagwörtern: Es liest sie als seine eigene Bearbeitung ein. Die
  /// anderen läsen eine `IMG.JPG.xmp` gar nicht – Photoshop und ON1
  /// erwarten `IMG.xmp` und schrieben ihre Bearbeitung hinein.
  Future<void> _inProgramm(Fremdprogramm programm) async {
    final asset = _currentAsset;
    final t = AppTexte.of(context);
    if (_externOriginal(asset)) return;
    final darktable = programm.art == Bekannt.darktable;
    final bruecke = _brueckeFuer(programm);
    final n = _arbeitsname(asset);
    try {
      final tags = darktable
          ? await widget.db.tagsForAsset(asset.id)
          : const <TagData>[];
      final gestartet = await bruecke.oeffne(
        id: asset.id,
        name: n.name,
        frueher: n.frueher,
        original: await widget.paths.bereit(asset.relativePath),
        // Ohne ausdrückliche 0 vergibt darktable beim Einlesen seine
        // Vorgabe von einem Stern, und die käme als Änderung zurück.
        xmp: darktable
            ? buildXmpPacket(asset, [
                for (final x in tags) x.name,
              ], bewertungImmer: true)
            : null,
      );
      if (!mounted) return;
      // Jetzt liegt eine Arbeitskopie bereit: Das Menü muss „Ergebnis aus
      // … übernehmen“ zeigen (BEA-152).
      await _ermittleArbeitsstaende(asset);
      if (gestartet) {
        melde.hinweis(switch (programm.art) {
          Bekannt.darktable => t.darktableGeoeffnet,
          Bekannt.on1 => t.fremdGeoeffnetOn1,
          _ => t.fremdGeoeffnet(programm.name),
        });
      } else {
        await _programme.zeigeOrdner(bruecke.ordner(asset.id).path);
        melde.hinweis(
          darktable
              ? t.darktableNichtGestartet
              : t.fremdNichtGestartet(programm.name),
        );
      }
    } on Object catch (e) {
      melde.fehler(
        darktable
            ? t.darktableFehler('$e')
            : t.fremdFehler(programm.name, '$e'),
      );
    }
  }

  /// „Anderes Programm …“: wählen, für die Zukunft merken und gleich
  /// damit öffnen.
  Future<void> _anderesProgramm() async {
    final t = AppTexte.of(context);
    if (_externOriginal(_currentAsset)) return;
    try {
      final pfad = await _programme.waehle(t.fremdProgrammWaehlen);
      if (pfad == null || !mounted) return;
      final programm = await _programme.fuegeHinzu(pfad);
      if (!mounted) return;
      await _inProgramm(programm);
    } on Object catch (e) {
      melde.fehler('$e');
    }
  }

  /// Warum [e] nicht übernommen werden kann, als Satz.
  String _unlesbar(AppTexte t, ErgebnisUnlesbar e) {
    final datei = p.basename(e.pfad);
    return switch (e.grund) {
      Unlesbarkeit.format => t.fremdErgebnisUnlesbar(datei),
      Unlesbarkeit.unvollstaendig => t.fremdErgebnisUnvollstaendig(datei),
      Unlesbarkeit.zuGross => t.fremdErgebnisZuGross(
        datei,
        e.megapixel ?? 0,
        ergebnisHoechstensPixel ~/ 1000000,
      ),
      Unlesbarkeit.nurMitWerkzeug => t.fremdErgebnisNurMitWerkzeug(datei),
    };
  }

  /// Ob [datei] übernommen werden kann: fertig geschrieben und ein
  /// lesbares Bild. Liefert die Bytes des JPEG oder `null` nach einer
  /// Meldung; der Ordner ist dann offen.
  Future<Uint8List?> _pruefeErgebnis(
    Bearbeitungsbruecke bruecke,
    String id,
    File datei,
  ) async {
    final t = AppTexte.of(context);
    if (!await bruecke.fertig(datei)) {
      melde.hinweis(t.fremdNochNichtFertig(p.basename(datei.path)));
      return null;
    }
    try {
      return await ergebnisAlsJpeg(datei);
    } on ErgebnisUnlesbar catch (e) {
      await _programme.zeigeOrdner(bruecke.ordner(id).path);
      if (mounted) melde.warnung(_unlesbar(t, e));
      return null;
    }
  }

  /// Holt das Ergebnis aus [programm] ab und legt es als neue Fassung
  /// über die Aufnahme; das Original bleibt als Variante dahinter.
  ///
  /// **Eine neuere Arbeitsdatei.** Liegt neben dem Ergebnis ein PSD, eine
  /// XCF oder eine Affinity-Datei, die später gespeichert wurde, steckt
  /// der letzte Stand vermutlich nur darin. Dann wird gefragt, statt still
  /// den älteren zu übernehmen.
  Future<void> _ausProgramm(Fremdprogramm programm) async {
    if (programm.art == Bekannt.darktable) return _ausDarktable(programm);
    final asset = _currentAsset;
    final library = widget.library;
    if (library == null) return;
    final t = AppTexte.of(context);
    final bruecke = _brueckeFuer(programm);
    final n = _arbeitsname(asset);
    try {
      final fund = await bruecke.suche(asset.id, n.name, frueher: n.frueher);
      final datei = fund.datei;
      if (datei == null) {
        await _programme.zeigeOrdner(bruecke.ordner(asset.id).path);
        melde.hinweis(switch (fund.unlesbar) {
          final f? => t.fremdNurUnlesbar(p.basename(f.path)),
          null when programm.art == Bekannt.on1 => t.fremdKeinErgebnisOn1,
          null => t.fremdKeinErgebnis(programm.name),
        });
        return;
      }
      if (fund.unlesbar case final fremd?
          when (await fremd.lastModified()).isAfter(
            await datei.lastModified(),
          )) {
        if (!mounted) return;
        final trotzdem = await confirmDialog(
          context,
          t.fremdNeuereArbeitsdateiTitel,
          t.fremdNeuereArbeitsdatei(
            p.basename(fremd.path),
            p.basename(datei.path),
          ),
          bestaetigen: t.fremdAelterenUebernehmen,
          destruktiv: false,
        );
        if (!trotzdem) {
          await _programme.zeigeOrdner(bruecke.ordner(asset.id).path);
          return;
        }
      }
      if (!mounted) return;
      final jpeg = await _pruefeErgebnis(bruecke, asset.id, datei);
      if (jpeg == null) return;
      await library.speichereNeueFassung(asset, jpeg);
      final blieb = await bruecke.nachUebernahme(
        asset.id,
        datei,
        name: n.name,
        frueher: n.frueher,
      );
      vergissAlleBilder();
      await _refreshAsset(asset.id);
      if (mounted) await _ermittleArbeitsstaende(_currentAsset);
      melde.erfolg(
        blieb
            ? t.fremdUebernommenArbeitsdateien(programm.name)
            : t.fremdUebernommen,
      );
    } on Object catch (e) {
      melde.fehler(t.fremdFehler(programm.name, '$e'));
    }
  }

  Future<void> _ausDarktable(Fremdprogramm programm) async {
    final asset = _currentAsset;
    final library = widget.library;
    if (library == null) return;
    final t = AppTexte.of(context);
    final bruecke = _brueckeFuer(programm);
    try {
      final n = _arbeitsname(asset);
      final beilage = await bruecke.beilage(
        asset.id,
        n.name,
        frueher: n.frueher,
      );
      final jpeg = await bruecke.ergebnis(asset.id, n.name, frueher: n.frueher);
      // Kein Export, aber bearbeitet: Das Rendern kann der Server (#351).
      if (jpeg == null &&
          await library.darktableAmServer() &&
          await library.entwickleAmServer(asset.id, beilage)) {
        melde.hinweis(t.darktableAmServerLaeuft);
        final ok = await library.warteAufServerEntwicklung(asset.id);
        if (ok) {
          await bruecke.schliesse(asset.id);
          vergissAlleBilder();
          if (mounted) await _refreshAsset(asset.id);
          if (mounted) await _ermittleArbeitsstaende(_currentAsset);
          melde.erfolg(t.darktableAmServerFertig);
        } else {
          melde.fehler(t.darktableAmServerFehler);
        }
        return;
      }
      if (jpeg == null) {
        await _programme.zeigeOrdner(bruecke.ordner(asset.id).path);
        melde.hinweis(t.darktableKeinErgebnis);
        return;
      }
      if (!mounted) return;
      if (await _pruefeErgebnis(bruecke, asset.id, jpeg) == null) return;
      await library.uebernimmAusDarktable(asset, jpeg, beilage);
      await bruecke.nachUebernahme(
        asset.id,
        jpeg,
        name: n.name,
        frueher: n.frueher,
      );
      vergissAlleBilder();
      await _refreshAsset(asset.id);
      if (mounted) await _ermittleArbeitsstaende(_currentAsset);
      melde.erfolg(t.darktableUebernommen);
    } on Object catch (e) {
      melde.fehler(t.darktableFehler('$e'));
    }
  }

  /// „Bearbeiten in ▸“ mit den eingeschalteten Programmen und „Anderes
  /// Programm …“, darunter je ein „Ergebnis aus … übernehmen“, solange
  /// für dieses Foto eine Arbeitskopie offen ist. Das Übernehmen steht
  /// auch bei einem ausgeschalteten Programm da: Wer es abschaltet, soll
  /// seine angefangene Arbeit trotzdem noch abholen können.
  ///
  /// Hat ein Programm nach dem Übernehmen Arbeitsdateien hinterlassen
  /// (siehe [Bearbeitungsbruecke.nachUebernahme]), steht dort stattdessen
  /// „Arbeitsdateien aus … zeigen“: Es gibt nichts mehr zu übernehmen,
  /// aber einen Ordner, den man sonst unter „Bilder“ suchen müsste.
  List<Widget> _bearbeitenInEintraege(AppTexte t) {
    MenuItemButton eintrag(
      IconData symbol,
      String text,
      Future<void> Function() tun,
    ) => MenuItemButton(
      leadingIcon: Icon(symbol, size: 20),
      onPressed: () => unawaited(_mitProgramm(tun)),
      child: Text(text),
    );
    final aktive = _programme.aktive;
    return [
      SubmenuButton(
        leadingIcon: const Icon(Icons.tune, size: 20),
        menuChildren: [
          for (final programm in aktive)
            eintrag(
              Icons.open_in_new,
              programm.name,
              () => _inProgramm(programm),
            ),
          if (aktive.isNotEmpty) const Divider(height: 1),
          eintrag(
            Icons.apps_outlined,
            t.viewerAnderesProgramm,
            _anderesProgramm,
          ),
        ],
        child: Text(t.viewerBearbeitenIn),
      ),
      for (final programm in _programme.alle)
        ?switch (_arbeitsstand(programm)) {
          Arbeitsstand.offen => eintrag(
            Icons.file_download_done_outlined,
            t.viewerErgebnisAus(programm.name),
            () => _ausProgramm(programm),
          ),
          Arbeitsstand.arbeitsdateien => eintrag(
            Icons.folder_open_outlined,
            t.viewerArbeitsdateienAus(programm.name),
            () => _programme.zeigeOrdner(
              _brueckeFuer(programm).ordner(_currentAsset.id).path,
            ),
          ),
          Arbeitsstand.keiner => null,
        },
    ];
  }

  List<Widget> _menuepunkte(BuildContext context) {
    final t = AppTexte.of(context);
    final gesicht = _gesichtsmenue ? _menueGesicht : null;
    Widget punkt(_ContextMenuAction aktion, IconData symbol, String text) =>
        MenuItemButton(
          leadingIcon: Icon(symbol, size: 20),
          onPressed: () => unawaited(_fuehreAus(aktion)),
          child: Text(text),
        );
    final punkte = [
      // Nur, wenn tatsächlich Einstellungen kopiert wurden. Der Weg über
      // die Mehrfachauswahl bleibt daneben bestehen – hier gesucht hatte
      // ihn der erste Bericht (Fehlerbericht).
      if (widget.library?.hatKopierteEntwicklung ?? false)
        punkt(
          _ContextMenuAction.entwicklungEinfuegen,
          Icons.auto_fix_high_outlined,
          t.viewerEntwicklungAnwenden,
        ),
      if (_kannBearbeitenIn) ..._bearbeitenInEintraege(t),
      punkt(
        _ContextMenuAction.showInTimeline,
        Icons.photo_library_outlined,
        t.viewerInTimelineZeigen,
      ),
      punkt(
        _ContextMenuAction.showSimilar,
        Icons.image_search_outlined,
        t.viewerAehnlicheZeigen,
      ),
      // Der Weg zurueck – nur bei einer Aufnahme, an der es etwas
      // zurueckzunehmen gibt. Denselben Knopf traegt die Info-Ansicht;
      // hier steht er, weil das Rechtsklick-Menue der Ort ist, an dem
      // man an einem Foto etwas TUT.
      if (bearbeitungsarten(_currentAsset).isNotEmpty)
        punkt(
          _ContextMenuAction.originalHerstellen,
          Icons.restore,
          t.infoOriginalHerstellen,
        ),
      // Hochskalieren (#500): nur Fotos, und nur ausserhalb des gesperrten
      // Ordners – das Ergebnis wird eine offene Aufnahme.
      if (widget.library != null &&
          _currentAsset.type == 'IMAGE' &&
          _bearbeitbar)
        punkt(
          _ContextMenuAction.hochskalieren,
          Icons.open_in_full,
          t.hochskalierenMenue,
        ),
      // KI-Schärfen (#616): wie das Hochskalieren, in derselben
      // Warteschlange.
      if (widget.library != null &&
          _currentAsset.type == 'IMAGE' &&
          _bearbeitbar)
        punkt(_ContextMenuAction.schaerfen, Icons.deblur, t.schaerfenMenue),
      // Motiv freistellen (#616): ebenfalls nur Fotos ausserhalb des
      // gesperrten Ordners, das Ergebnis wird eine offene Aufnahme.
      if (widget.library != null &&
          freistellenMoeglich(_currentAsset) &&
          _bearbeitbar)
        punkt(
          _ContextMenuAction.freistellen,
          Icons.content_cut,
          t.freistellenMenue,
        ),
      // Live-Effekte (#542): aus dem Video eines Live Photos eine neue
      // Variante – wie beim Hochskalieren nur ausserhalb des gesperrten
      // Ordners.
      if (widget.library != null && liveEffekteMoeglich(_currentAsset))
        SubmenuButton(
          leadingIcon: const Icon(Icons.motion_photos_on_outlined, size: 20),
          menuChildren: [
            punkt(
              _ContextMenuAction.liveLangzeitbelichtung,
              Icons.blur_on,
              t.liveLangzeitbelichtung,
            ),
            punkt(
              _ContextMenuAction.liveAbpraller,
              Icons.sync_alt,
              t.liveAbpraller,
            ),
          ],
          child: Text(t.liveEffekte),
        ),
      punkt(
        _ContextMenuAction.editMetadata,
        Icons.edit_note_outlined,
        t.viewerMetadatenBearbeiten,
      ),
      // Angaben übertragen (#511): von diesem Foto kopieren, oder kopierte
      // hierher übertragen – nicht auf das Foto, von dem sie stammen.
      if (widget.library != null && _bearbeitbar)
        punkt(
          _ContextMenuAction.angabenKopieren,
          Icons.content_copy_outlined,
          t.angabenKopieren,
        ),
      if (widget.library?.kopierteAngaben case final k?
          when k.quelleId != _currentAsset.id && _bearbeitbar)
        punkt(
          _ContextMenuAction.angabenEinfuegen,
          Icons.content_paste_go_outlined,
          t.angabenEinfuegenMenue,
        ),
      // Alles, was die Gesichts-Bearbeitung an Gesichtern kann, hier – in
      // einem Untermenü unter dem Namen, unter dem bisher der Sprung
      // dorthin stand (#495).
      if (_gesichtsmenue)
        SubmenuButton(
          leadingIcon: const Icon(
            Icons.face_retouching_natural_outlined,
            size: 20,
          ),
          menuChildren: _gesichtsuntermenue(t),
          child: Text(t.viewerGesichterBearbeiten),
        ),
    ];
    if (gesicht == null) return punkte;
    return [
      ...gesichtsEintraege(
        t,
        gesicht,
        (wahl) => unawaited(_gesichtswahl(wahl, gesicht)),
      ),
      const Divider(height: 1),
      ...punkte,
    ];
  }

  /// Was das ganze Foto betrifft: Rahmen zeigen, nachtragen, die
  /// beiseitegelegten zeigen, die unbenannten auf einmal wegräumen und das
  /// Foto von der Suche ausnehmen.
  List<Widget> _gesichtsuntermenue(AppTexte t) {
    void waehle(Gesichtswahl wahl) => unawaited(_gesichtswahl(wahl, null));
    final beiseite = _menueGesichter.where((g) => g.isIgnored).length;
    MenuItemButton punkt(IconData symbol, String text, VoidCallback tun) =>
        MenuItemButton(
          leadingIcon: Icon(symbol, size: 20),
          onPressed: tun,
          child: Text(text),
        );
    return [
      punkt(
        _gesichterZeigen
            ? Icons.face_retouching_natural
            : Icons.face_retouching_natural_outlined,
        _gesichterZeigen ? t.viewerGesichterVerbergen : t.viewerGesichterZeigen,
        _gesichterUmschalten,
      ),
      punkt(
        Icons.person_add_outlined,
        _gesichtAufziehen
            ? t.viewerGesichtAufziehenEnde
            : t.viewerGesichtAufziehen,
        () {
          _diaschauBeenden();
          setState(() {
            // Wer nachträgt, muss sehen, was schon da ist.
            if (!_gesichtAufziehen) _gesichterZeigen = true;
            _gesichtAufziehen = !_gesichtAufziehen;
          });
        },
      ),
      if (beiseite > 0 || _beiseitegelegteZeigen)
        punkt(
          _beiseitegelegteZeigen
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          _beiseitegelegteZeigen
              ? t.viewerBeiseitegelegteVerbergen
              : t.viewerBeiseitegelegteZeigen(beiseite),
          () => setState(() {
            _beiseitegelegteZeigen = !_beiseitegelegteZeigen;
            if (_beiseitegelegteZeigen) _gesichterZeigen = true;
          }),
        ),
      const Divider(height: 1),
      ...unbenannteEintraege(t, _menueGesichter, waehle),
      const Divider(height: 1),
      durchsuchenEintrag(t, _currentAsset, waehle),
    ];
  }

  void _gesichterUmschalten() => setState(() {
    _gesichterZeigen = !_gesichterZeigen;
    // Rahmen aus heisst auch: nicht mehr aufziehen. Sonst bliebe ein
    // unsichtbarer Malmodus zurück, in dem sich das Bild nicht mehr
    // verschieben lässt.
    if (!_gesichterZeigen) _gesichtAufziehen = false;
  });

  /// Ein Eintrag aus dem gemeinsamen Gesichtsmenü – dieselben wie in der
  /// Gesichts-Bearbeitung (siehe [fuehreGesichtswahlAus]).
  Future<void> _gesichtswahl(Gesichtswahl wahl, FaceData? gesicht) async {
    final library = widget.library;
    if (library == null || !mounted) return;
    // Die Diaschau zuerst: Sonst träfe die Wahl nach einer Rückfrage ein
    // anderes Foto als das, auf dem sie getroffen wurde (#428).
    _diaschauBeenden();
    final asset = _currentAsset;
    final geaendert = await fuehreGesichtswahlAus(
      context,
      library: library,
      wahl: wahl,
      asset: asset,
      gesichter: _menueGesichter,
      gesicht: gesicht,
      aktuellerName: _menueNamen[gesicht?.personId],
    );
    if (!geaendert || !mounted) return;
    if (wahl == Gesichtswahl.durchsuchen) await _refreshAsset(asset.id);
    if (mounted) _gesichterGeaendert();
  }

  /// Nach jeder Änderung an den Gesichtern: Seiten und Info-Ansicht laden
  /// neu, und das nächste Menü zählt nicht mit dem alten Stand – sonst
  /// liefe „unbenannte löschen“ einen Augenblick lang über Erkennungen,
  /// die es schon nicht mehr gibt.
  void _gesichterGeaendert() => setState(() {
    _gesichterStand++;
    _menueGesichter = const [];
    _menueNamen = const {};
    _menueGesichterFuer = null;
  });

  Future<void> _fuehreAus(_ContextMenuAction aktion) async {
    if (!mounted) return;
    _diaschauBeenden();
    switch (aktion) {
      case _ContextMenuAction.showInTimeline:
        _showInTimeline();
      case _ContextMenuAction.showSimilar:
        _showSimilarImages();
      case _ContextMenuAction.editMetadata:
        await _openMetadataEditor();
      case _ContextMenuAction.entwicklungEinfuegen:
        final id = _currentAsset.id;
        await runBatchPasteDevelop(context, widget.library!, [id]);
        await _refreshAsset(id);
      case _ContextMenuAction.originalHerstellen:
        await _originalWiederherstellen();
      case _ContextMenuAction.angabenKopieren:
        await angabenKopieren(context, widget.library!, _currentAsset.id);
      case _ContextMenuAction.angabenEinfuegen:
        final id = _currentAsset.id;
        if (await runAngabenUebertragen(context, widget.library!, [id])) {
          await _refreshAsset(id);
        }
      case _ContextMenuAction.hochskalieren:
        await hochskalierenAnbieten(
          context,
          warteschlange: widget.library?.restoreQueue,
          asset: _currentAsset,
        );
      case _ContextMenuAction.schaerfen:
        await schaerfenEinreihen(
          AppTexte.of(context),
          warteschlange: widget.library?.restoreQueue,
          asset: _currentAsset,
        );
      case _ContextMenuAction.freistellen:
        // Nicht abwarten: Der Lauf steht in der Aufgabenleiste und meldet
        // sich am Ende selbst.
        unawaited(starteFreistellen(context, widget.library!, _currentAsset));
      case _ContextMenuAction.liveLangzeitbelichtung:
      case _ContextMenuAction.liveAbpraller:
        // Nicht abwarten: Der Lauf steht in der Aufgabenleiste und meldet
        // sich am Ende selbst.
        unawaited(
          starteLiveEffekt(
            AppTexte.of(context),
            widget.library!,
            _currentAsset,
            aktion == _ContextMenuAction.liveAbpraller
                ? LiveEffekt.abpraller
                : LiveEffekt.langzeitbelichtung,
          ),
        );
    }
  }

  Future<void> _editAsset() async {
    _diaschauBeenden();
    final asset = _currentAsset;
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) => ImageEditorScreen(
          asset: asset,
          db: widget.db,
          paths: widget.paths,
          modelsDir: widget.library?.modelsDir,
          speichern: switch (widget.library) {
            final l? when l.verbunden => (jpeg) => l.speichereNeueFassung(
              asset,
              jpeg,
            ),
            _ => null,
          },
        ),
      ),
    );
    if (saved == true) await _refreshAsset(asset.id);
  }

  /// Angaben einer Aufnahme aus dem gesperrten Ordner ändert die Ansicht
  /// nicht (#492): Sie landeten im Klartext in der Datenbank, und beim
  /// Herausnehmen überschrieb das verschlüsselte Paket sie wieder. Das
  /// Infoblatt zeigt sie dort nur.
  bool get _bearbeitbar => !_currentAsset.isLocked;

  Future<void> _setRating(int rating) async {
    if (!_bearbeitbar) return;
    final id = _currentAsset.id;
    await widget.db.fuehreAus(BewertungSetzen([id], rating));
    await _refreshAsset(id);
  }

  /// Farbmarke über die Tasten 6–9 (siehe [farbmarkeFuerZiffer]). Dieselbe
  /// Taste noch einmal nimmt die Marke wieder weg – wie ein zweiter Klick auf
  /// denselben Kreis in der Palette.
  ///
  /// Ohne [umschalten] setzt sie nur: Wer danach weitergeht, sähe nicht
  /// mehr, dass er eine Marke eben weggenommen hat (#790).
  Future<void> _setColorLabel(String farbe, {bool umschalten = true}) async {
    if (!_bearbeitbar) return;
    final asset = _currentAsset;
    final weg = umschalten && asset.colorLabel == farbe;
    await widget.db.fuehreAus(FarbmarkeSetzen([asset.id], weg ? null : farbe));
    await _refreshAsset(asset.id);
  }

  /// Bewertet das gezeigte Foto und geht zum nächsten (#790); am Ende der
  /// Liste bleibt es stehen.
  ///
  /// Gehalten wiederholt sich die Taste – ohne diese Sperre vergäbe sie
  /// Foto um Foto dieselbe Bewertung, bis die Liste zu Ende ist (wie beim
  /// Ablehnen abgefangen).
  Future<void> _bewerteUndWeiter(
    KeyEvent event,
    Future<void> Function() bewerte,
  ) async {
    if (event is KeyRepeatEvent || !_bearbeitbar) return;
    final bewertet = _currentAsset.id;
    await bewerte();
    // Wer inzwischen selbst geblättert hat, ist schon woanders.
    if (mounted && _currentAsset.id == bewertet) _goToNext();
  }

  Future<void> _developAsset() async {
    _diaschauBeenden();
    final asset = _currentAsset;
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) => DevelopScreen(
          asset: asset,
          db: widget.db,
          paths: widget.paths,
          segmentation: widget.library?.segmentationHalter,
          restoreQueue: widget.library?.restoreQueue,
          onEinstellungenKopieren: widget.library?.setzeKopierteEntwicklung,
          kopierteEinstellungen: () => widget.library?.kopierteEntwicklung,
          kopierteAutomasken: () =>
              widget.library?.kopierteAutomasken ?? const [],
        ),
      ),
    );
    if (saved == true) await _refreshAsset(asset.id);
  }

  Future<void> _trimVideoAsset() async {
    _diaschauBeenden();
    final asset = _currentAsset;
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) => VideoTrimScreen(
          asset: asset,
          db: widget.db,
          paths: widget.paths,
          alsNeuesVideo: switch (widget.library) {
            final l? => (datei, name) => l.legeAbgeleitetAb(
              Hochskalierablage.datei(
                originalId: asset.id,
                datei: datei,
                name: name,
              ),
            ),
            null => null,
          },
        ),
      ),
    );
    if (saved == true) await _refreshAsset(asset.id);
  }

  Future<void> _exportAsset() async {
    final asset = _currentAsset;
    final destination = await FilePicker.getDirectoryPath(
      dialogTitle: AppTexte.of(context).viewerExportZielordner,
    );
    if (destination == null || !mounted) return;

    final exporter = ExportService(widget.paths, library: widget.library);
    try {
      final exported = [await exporter.exportAsset(asset, destination)];
      if (asset.linkedAssetId != null) {
        final partner = await widget.db.assetById(asset.linkedAssetId!);
        if (partner != null) {
          exported.add(await exporter.exportAsset(partner, destination));
        }
      }
      unawaited(Zuletztverlauf.merkeGeteilt([asset]));
      if (mounted) {
        melde.erfolg(
          AppTexte.of(context).viewerExportiert(exported.join(', ')),
        );
      }
    } on OrtNichtEntfernbar {
      if (mounted) melde.warnung(AppTexte.of(context).privatzoneAusgelassen(1));
    } catch (e) {
      if (mounted) {
        melde.fehler(AppTexte.of(context).viewerExportFehlgeschlagen('$e'));
      }
    }
  }

  /// Öffnet den nativen macOS-Teilen-Dialog (AirDrop/Mail/Nachrichten & Co.)
  /// – im Unterschied zu [_exportAsset] wird dabei keine Kopie in einem vom
  /// Nutzer gewählten Ordner abgelegt, sondern die Datei(en) direkt an eine
  /// andere App übergeben. `fileNameOverrides` sorgt dafür, dass im
  /// Teilen-Dialog der echte Originalname erscheint statt des internen
  /// Entschlüsselungs-Cache-Dateinamens (siehe LibraryState.decryptForViewing).
  ///
  /// Aus einer Privatzone (#542) geht das Foto ohne Ort hinaus, als JPEG
  /// wie beim Export ([ExportService.zumWeitergeben]); die Videohälfte
  /// eines Live Photos lässt sich nicht säubern und bleibt dann weg.
  Future<void> _shareAsset() async {
    final asset = _currentAsset;
    // Heikle Fotos (#727): erst fragen. Weggelassen heisst hier: nicht
    // geteilt.
    Heikelergebnis? heikel;
    if (widget.library case final library?) {
      heikel = await heikleVorDemTeilen(context, library, [asset]);
      if (heikel == null || !mounted) return;
      if (heikel.assets.isEmpty) {
        melde.warnung(AppTexte.of(context).heikelNichtsUebrig);
        return;
      }
    }
    try {
      final exporter = ExportService(widget.paths, library: widget.library);
      // Nur angelegt, wenn eine Fassung ohne Ort nötig ist; liegen bleibt
      // sie, weil die Ziel-App die Datei auch nach dem Dialog noch liest.
      Directory? ordner;
      Future<Directory> ohneOrt() async =>
          ordner ??= await Directory.systemTemp.createTemp('pv_teilen_');
      // Der echte Name, auch aus dem gesperrten Ordner (BEA-132).
      final erste = await exporter.zumWeitergeben(asset, ohneOrt);
      final files = <XFile>[XFile(erste.datei.path)];
      final names = <String>[erste.name];
      var ausgelassen = 0;
      if (asset.linkedAssetId != null) {
        final partner = await widget.db.assetById(asset.linkedAssetId!);
        if (partner != null) {
          try {
            final zweite = await exporter.zumWeitergeben(partner, ohneOrt);
            files.add(XFile(zweite.datei.path));
            names.add(zweite.name);
          } on OrtNichtEntfernbar {
            ausgelassen++;
          }
        }
      }
      if (ausgelassen > 0 && mounted) {
        melde.warnung(AppTexte.of(context).privatzoneAusgelassen(ausgelassen));
      }
      final box =
          _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
      final origin = box != null
          ? (box.localToGlobal(Offset.zero) & box.size)
          : null;
      final r = await SharePlus.instance.share(
        ShareParams(
          files: files,
          fileNameOverrides: names,
          sharePositionOrigin: origin,
        ),
      );
      // „Trotzdem teilen“ erst, wenn der Dialog die Datei weitergegeben hat
      // (#727). Unter Linux und Windows sagt er es nicht: dann auch.
      if (r.status != ShareResultStatus.dismissed) {
        await heikel?.geteilt();
        unawaited(Zuletztverlauf.merkeGeteilt([asset]));
      }
    } on OrtNichtEntfernbar {
      if (mounted) melde.warnung(AppTexte.of(context).privatzoneAusgelassen(1));
    } catch (e) {
      if (mounted) {
        melde.fehler(AppTexte.of(context).viewerTeilenFehlgeschlagen('$e'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = _currentAsset;
    return Focus(
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          // Ortszeichen und Formatschild nur, wenn neben dem Datum Platz
          // ist. Bei 800 Punkten Breite und voller Knopfleiste blieben dem
          // Titel unter Linux 40 Punkte (ohne „Teilen“ ein Knopf weniger),
          // und das Schild lief über; unter macOS blieb gar nichts, und der
          // Titel fiel ganz weg.
          title: LayoutBuilder(
            builder: (context, platz) {
              final beiwerk = platz.maxWidth >= 140;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Kürzbar: Bei schmalem Fenster und voller Knopfleiste
                  // lief die Zeile sonst über.
                  Flexible(
                    child: Text(
                      asset.kalenderdatierung != null
                          ? datierungstext(
                              asset.kalenderdatierung!,
                              Localizations.localeOf(context).toLanguageTag(),
                            )
                          : '${asset.fileCreatedAt.day}.${asset.fileCreatedAt.month}.${asset.fileCreatedAt.year}',
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                    ),
                  ),
                  if (beiwerk && assetHasLocation(asset)) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.location_on,
                      size: 16,
                      color: Colors.white70,
                    ),
                  ],
                  if (beiwerk && assetFormatLabel(asset).isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: Text(
                        assetFormatLabel(asset),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          actions: [
            if (_assets.length > 1)
              IconButton(
                icon: Icon(
                  _slideshowActive
                      ? Icons.pause_circle_outline
                      : Icons.slideshow_outlined,
                ),
                tooltip: _slideshowActive
                    ? AppTexte.of(context).viewerDiaschauStoppen
                    : AppTexte.of(context).viewerDiaschauStarten,
                onPressed: _toggleSlideshow,
              ),
            IconButton(
              icon: Icon(_showInfo ? Icons.info : Icons.info_outline),
              tooltip: AppTexte.of(context).viewerInfo,
              onPressed: _toggleInfo,
            ),
            // Sichtbar in der Leiste und nicht im Rechtsklick-Menü: Wer
            // wissen will, wer auf einem Foto ist, sucht einen Knopf und
            // keine verborgene Geste. Dasselbe hatte schon die
            // Gesichts-Bearbeitung gelehrt.
            if (asset.type == 'IMAGE' && !asset.isLocked)
              IconButton(
                icon: Icon(
                  _gesichterZeigen
                      ? Icons.face_retouching_natural
                      : Icons.face_retouching_natural_outlined,
                ),
                tooltip: _gesichterZeigen
                    ? AppTexte.of(context).viewerGesichterVerbergen
                    : AppTexte.of(context).viewerGesichterZeigen,
                onPressed: _gesichterUmschalten,
              ),
            // Nur wenn die Rahmen an sind: Wer nachtragen will, muss erst
            // sehen, was schon da ist.
            if (asset.type == 'IMAGE' && !asset.isLocked && _gesichterZeigen)
              IconButton(
                icon: Icon(
                  _gesichtAufziehen
                      ? Icons.person_add
                      : Icons.person_add_outlined,
                ),
                color: _gesichtAufziehen
                    ? Theme.of(context).colorScheme.primary
                    : null,
                tooltip: _gesichtAufziehen
                    ? AppTexte.of(context).viewerGesichtAufziehenEnde
                    : AppTexte.of(context).viewerGesichtAufziehen,
                onPressed: () =>
                    setState(() => _gesichtAufziehen = !_gesichtAufziehen),
              ),
            // Neben den Gesichtern und aus demselben Grund sichtbar statt im
            // Menü: 2406 der 7988 Aufnahmen dieser Bibliothek tragen
            // erkannten Text, der bis Schema 60 nirgends zu sehen war.
            if (asset.type == 'IMAGE' && !widget.cullingMode)
              IconButton(
                isSelected: _drittelRaster,
                icon: const Icon(Icons.grid_3x3_outlined),
                selectedIcon: const Icon(Icons.grid_3x3),
                tooltip: AppTexte.of(context).viewerDrittelRaster,
                onPressed: () =>
                    setState(() => _drittelRaster = !_drittelRaster),
              ),
            if (asset.type == 'IMAGE' && !widget.cullingMode)
              IconButton(
                isSelected: _focusPeakingEnabled,
                icon: const Icon(Icons.center_focus_weak),
                selectedIcon: const Icon(Icons.center_focus_strong),
                tooltip: AppTexte.of(context).viewerFokusPeaking,
                onPressed: () => setState(
                  () => _focusPeakingEnabled = !_focusPeakingEnabled,
                ),
              ),
            if (asset.type == 'IMAGE' && !asset.isLocked)
              IconButton(
                icon: Icon(
                  _textZeigen ? Icons.text_fields : Icons.text_fields_outlined,
                ),
                tooltip: _textZeigen
                    ? AppTexte.of(context).viewerTextVerbergen
                    : AppTexte.of(context).viewerTextZeigen,
                onPressed: () => setState(() => _textZeigen = !_textZeigen),
              ),
            if (Zweitfenster.verfuegbar && !asset.isLocked)
              IconButton(
                isSelected: Zweitfenster.instanz.offen,
                icon: const Icon(Icons.present_to_all),
                selectedIcon: const Icon(Icons.cancel_presentation),
                tooltip: Zweitfenster.instanz.offen
                    ? AppTexte.of(context).viewerZweitfensterSchliessen
                    : AppTexte.of(context).viewerZweitfensterOeffnen,
                onPressed: _zweitfensterUmschalten,
              ),
            if (asset.type == 'IMAGE' && !asset.isLocked)
              IconButton(
                isSelected: _fokusZeigen,
                icon: const Icon(Icons.filter_center_focus_outlined),
                selectedIcon: const Icon(Icons.filter_center_focus),
                tooltip: _fokusZeigen
                    ? AppTexte.of(context).viewerFokusVerbergen
                    : AppTexte.of(context).viewerFokusZeigen,
                onPressed: () => setState(() => _fokusZeigen = !_fokusZeigen),
              ),
            // Unter Linux kann share_plus keine Dateien teilen.
            if (!Platform.isLinux)
              IconButton(
                key: _shareButtonKey,
                icon: const Icon(Icons.ios_share),
                tooltip: AppTexte.of(context).viewerTeilen,
                onPressed: _shareAsset,
              ),
            IconButton(
              icon: const Icon(Icons.save_alt_outlined),
              tooltip: AppTexte.of(context).viewerExportieren,
              onPressed: _exportAsset,
            ),
            if (asset.type == 'IMAGE' && !asset.isLocked)
              IconButton(
                icon: const Icon(Icons.exposure),
                tooltip: AppTexte.of(context).viewerEntwickeln,
                onPressed: _developAsset,
              ),
            // Sichtbar in der Leiste statt nur im Rechtsklick-Menü: Dort
            // hatte ihn niemand gefunden, weil in einer Vollbildansicht
            // niemand einen Rechtsklick erwartet (Fehlerbericht).
            if (asset.type == 'IMAGE' &&
                !asset.isLocked &&
                (widget.library?.hatKopierteEntwicklung ?? false))
              IconButton(
                icon: const Icon(Icons.auto_fix_high_outlined),
                tooltip: AppTexte.of(context).viewerEntwicklungAnwendenLang,
                onPressed: () async {
                  _diaschauBeenden();
                  await runBatchPasteDevelop(context, widget.library!, [
                    asset.id,
                  ]);
                  await _refreshAsset(asset.id);
                },
              ),
            if (asset.type == 'IMAGE' && !asset.isLocked)
              IconButton(
                icon: const Icon(Icons.tune),
                tooltip: AppTexte.of(context).viewerBearbeiten,
                onPressed: _editAsset,
              ),
            if (asset.type == 'VIDEO' && !asset.isLocked)
              IconButton(
                icon: const Icon(Icons.movie_edit),
                tooltip: AppTexte.of(context).viewerZuschneiden,
                onPressed: _trimVideoAsset,
              ),
            if (widget.onToggleFavorite != null)
              IconButton(
                icon: Icon(
                  asset.isFavorite ? Icons.favorite : Icons.favorite_border,
                ),
                tooltip: asset.isFavorite
                    ? AppTexte.of(context).viewerFavoritEntfernen
                    : AppTexte.of(context).viewerFavoritSetzen,
                onPressed: _toggleFavorite,
              ),
            if (widget.onLock != null)
              IconButton(
                icon: const Icon(Icons.lock_outline),
                tooltip: AppTexte.of(context).viewerInGesperrtenOrdner,
                onPressed: () async {
                  await widget.onLock!(asset);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            if (widget.onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: AppTexte.of(context).viewerInPapierkorb,
                onPressed: () async {
                  final geloescht = await _confirmAndDelete();
                  if (geloescht && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        MenuAnchor(
                          controller: _menue,
                          menuChildren: _menuepunkte(context),
                          child: GestureDetector(
                            key: _bildbereichKey,
                            onSecondaryTapDown: (details) =>
                                _showContextMenu(details.globalPosition),
                            child: PageView.builder(
                              controller: _controller,
                              // Kein Blättern, solange ein Rahmen aufgezogen
                              // wird (Issue #17): Mit der Maus nimmt der
                              // Wischer zum Blättern einen Zug schon nach
                              // einem Punkt an, der Zeichner erst nach zwei.
                              // Ein waagerechter Zug blätterte deshalb, das
                              // Foto rutschte unter dem Rahmen weg, und der
                              // blieb kleiner stehen als gezogen.
                              physics: _gesichtAufziehen
                                  ? const NeverScrollableScrollPhysics()
                                  : null,
                              itemCount: _assets.length,
                              onPageChanged: (i) {
                                if (i != _currentIndex) {
                                  _richtung = i < _currentIndex ? -1 : 1;
                                }
                                setState(() => _currentIndex = i);
                                _planeVorladen();
                                _planeVerlauf();
                                _zweitfensterNachfuehren();
                                unawaited(_pruefeGesichtsschaerfe());
                                unawaited(_ermittleArbeitsstaende(_assets[i]));
                              },
                              itemBuilder: (context, index) {
                                final a = _assets[index];
                                return _AssetPage(
                                  // Mit Key: Nach dem Löschen rückt ein anderes
                                  // Foto auf denselben Platz, und nach dem
                                  // Bearbeiten trägt dasselbe Foto eine neue
                                  // Datei. Ohne ihn blieb das alte Bild
                                  // stehen, gelöscht wurde aber schon das
                                  // nächste.
                                  key: ValueKey(
                                    '${a.id}|'
                                    '${displayRelativePath(a, mitAnsichtsbild: false)}',
                                  ),
                                  asset: a,
                                  db: widget.db,
                                  paths: widget.paths,
                                  library: widget.library,
                                  isCurrent: index == _currentIndex,
                                  gesichterZeigen: _gesichterZeigen,
                                  beiseitegelegteZeigen: _beiseitegelegteZeigen,
                                  gesichterStand: _gesichterStand,
                                  beiGesichtsmenue: _gesichtsmenueFuer(a)
                                      ? _gesichtRechtsklick
                                      : null,
                                  beiGesichterGeaendert: _gesichterGeaendert,
                                  gesichtAufziehen:
                                      _gesichtAufziehen &&
                                      index == _currentIndex,
                                  beiGesichtAngelegt: () =>
                                      setState(() => _gesichtAufziehen = false),
                                  textZeigen: _textZeigen,
                                  fokusZeigen: _fokusZeigen,
                                  focusPeakingEnabled: _focusPeakingEnabled,
                                  drittelRaster: _drittelRaster,
                                );
                              },
                            ),
                          ),
                        ),
                        if (_hasPrevious)
                          Positioned(
                            left: 8,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: _NavArrowButton(
                                icon: Icons.chevron_left,
                                tooltip: AppTexte.of(
                                  context,
                                ).viewerVorherigesFoto,
                                onPressed: _goToPrevious,
                              ),
                            ),
                          ),
                        if (_hasNext)
                          Positioned(
                            right: 8,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: _NavArrowButton(
                                icon: Icons.chevron_right,
                                tooltip: AppTexte.of(
                                  context,
                                ).viewerNaechstesFoto,
                                onPressed: _goToNext,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_showInfo) ...[
                    const VerticalDivider(width: 1, color: Colors.white24),
                    SizedBox(
                      width: 340,
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        child: AssetInfoSheet(
                          key: ValueKey(asset.id),
                          asset: asset,
                          db: widget.db,
                          paths: widget.paths,
                          gesichterStand: _gesichterStand,
                          onUpdated: _replaceAsset,
                          onClose: _toggleInfo,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.cullingMode) ...[
              const Divider(height: 1, color: Colors.white24),
              _CullingHintBar(
                current: _currentIndex + 1,
                total: _assets.length,
                focusPeakingEnabled: _focusPeakingEnabled,
                onToggleFocusPeaking: () => setState(
                  () => _focusPeakingEnabled = !_focusPeakingEnabled,
                ),
                drittelRaster: _drittelRaster,
                onToggleDrittelRaster: () =>
                    setState(() => _drittelRaster = !_drittelRaster),
                gesichterUnscharf: _currentGesichterUnscharf,
              ),
            ] else if (_assets.length > 1) ...[
              const Divider(height: 1, color: Colors.white24),
              _Filmstrip(
                assets: _assets,
                currentIndex: _currentIndex,
                paths: widget.paths,
                onSelect: _jumpToIndex,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kompakte Hinweisleiste im Sichtungs-Modus (Culling) – ersetzt den
/// Filmstreifen, da bei einem schnellen Tastatur-Durchlauf frisch
/// importierter Fotos die Miniaturansichten aller übrigen Fotos eher
/// ablenken als helfen; stattdessen ein knapper Fortschritt + die aktiven
/// Tastenkürzel.
class _CullingHintBar extends StatelessWidget {
  final int current;
  final int total;
  final bool focusPeakingEnabled;
  final VoidCallback onToggleFocusPeaking;
  final bool drittelRaster;
  final VoidCallback onToggleDrittelRaster;

  /// Auch das schärfste Gesicht dieses Fotos liegt unter der Schwelle.
  final bool gesichterUnscharf;

  const _CullingHintBar({
    required this.current,
    required this.total,
    required this.focusPeakingEnabled,
    required this.onToggleFocusPeaking,
    required this.drittelRaster,
    required this.onToggleDrittelRaster,
    required this.gesichterUnscharf,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      color: Colors.black,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            AppTexte.of(context).sichtungHilfeleiste(current, total),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // **Die Warnung „geschlossene Augen" steht hier nicht
                  // mehr.** Sie behauptete etwas über ein Gesicht, das man
                  // an dieser Stelle nicht sieht – und sie hatte unrecht:
                  // An der echten Bibliothek meldete das Modell für 64,5 %
                  // der grossen Gesichter „geschlossen", und fünf zufällig
                  // herausgegriffene Gesichter mit dem Wert 0,00 hatten
                  // allesamt die Augen offen. In einem Ablauf, an dessen
                  // Ende gelöscht wird, ist eine unprüfbare Falschaussage
                  // schlimmer als keine Aussage.
                  //
                  // Der Wert steht jetzt im Serienvergleich, direkt neben
                  // dem Gesicht, über das er etwas sagt.
                  if (gesichterUnscharf) ...[
                    Tooltip(
                      message: AppTexte.of(context).viewerGesichtUnscharf,
                      child: const Icon(
                        Icons.blur_on,
                        size: 18,
                        color: Colors.orangeAccent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Nach dem Bewerten weiter (#790), gemerkt für diesen
                // Rechner.
                ValueListenableBuilder<bool>(
                  valueListenable: Sichtungsmerker.weiter,
                  builder: (context, an, _) => IconButton(
                    icon: Icon(
                      Icons.skip_next,
                      size: 20,
                      color: an
                          ? Theme.of(context).colorScheme.primary
                          : Colors.white70,
                    ),
                    isSelected: an,
                    tooltip: AppTexte.of(context).sichtungWeiterNachBewertung,
                    onPressed: () => Sichtungsmerker.setze(!an),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.grid_3x3,
                    size: 20,
                    color: drittelRaster
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white70,
                  ),
                  tooltip: AppTexte.of(context).viewerDrittelRaster,
                  onPressed: onToggleDrittelRaster,
                ),
                IconButton(
                  icon: Icon(
                    Icons.center_focus_strong,
                    size: 20,
                    color: focusPeakingEnabled
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white70,
                  ),
                  tooltip: AppTexte.of(context).viewerFokusPeaking,
                  onPressed: onToggleFocusPeaking,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Halbtransparenter Pfeil-Button links/rechts über dem Bild, für die
/// Maus-Navigation zwischen Fotos (zusätzlich zu den Pfeiltasten und dem
/// Filmstreifen unten).
class _NavArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  const _NavArrowButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black38,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon, color: Colors.white),
        iconSize: 32,
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

/// Filmstreifen-Vorschau unten in der Vollbildansicht ("Dia-Vorschau"): eine
/// horizontal scrollende Reihe kleiner Thumbnails aller Fotos dieser
/// Ansicht, scrollt beim Durchblättern automatisch mit, damit das aktuelle
/// Foto sichtbar bleibt. Antippen eines Thumbnails springt direkt dorthin.
class _Filmstrip extends StatefulWidget {
  final List<AssetData> assets;
  final int currentIndex;
  final StoragePaths paths;
  final ValueChanged<int> onSelect;

  const _Filmstrip({
    required this.assets,
    required this.currentIndex,
    required this.paths,
    required this.onSelect,
  });

  @override
  State<_Filmstrip> createState() => _FilmstripState();
}

class _FilmstripState extends State<_Filmstrip> {
  static const _itemWidth = 56.0;
  static const _itemSpacing = 4.0;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToCurrent(animate: false),
    );
  }

  @override
  void didUpdateWidget(covariant _Filmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _scrollToCurrent(animate: true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrent({required bool animate}) {
    if (!_scrollController.hasClients) return;
    final viewport = _scrollController.position.viewportDimension;
    final target =
        widget.currentIndex * (_itemWidth + _itemSpacing) -
        viewport / 2 +
        _itemWidth / 2;
    final clamped = target.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (animate) {
      _scrollController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      color: Colors.black,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        itemCount: widget.assets.length,
        separatorBuilder: (_, _) => const SizedBox(width: _itemSpacing),
        itemBuilder: (context, index) {
          final asset = widget.assets[index];
          final selected = index == widget.currentIndex;
          final thumbPath = asset.thumbnailRelativePath;
          return GestureDetector(
            onTap: () => widget.onSelect(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: _itemWidth,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xs),
                border: Border.all(
                  color: selected ? Colors.white : Colors.transparent,
                  width: 2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: thumbPath != null
                  ? Builder(
                      builder: (context) {
                        // Nur eine Kante begrenzen, sonst wird das Bild
                        // gestaucht - siehe [deckendeDekodiermasse].
                        final masse = deckendeDekodiermasse(
                          kachelBreite: _itemWidth,
                          kachelHoehe: _itemWidth,
                          bildBreite: asset.widthPx,
                          bildHoehe: asset.heightPx,
                          pixelverhaeltnis: MediaQuery.of(
                            context,
                          ).devicePixelRatio,
                        );
                        return bibliotheksbild(
                          widget.paths,
                          thumbPath,
                          fit: BoxFit.cover,
                          cacheWidth: masse.breite,
                          cacheHeight: masse.hoehe,
                          errorBuilder: (_, _, _) =>
                              Container(color: Colors.grey.shade900),
                        );
                      },
                    )
                  : Container(color: Colors.grey.shade900),
            ),
          );
        },
      ),
    );
  }
}

/// Löst die anzuzeigende Datei eines Assets auf – bei gesperrten
/// (verschlüsselten) Assets über [LibraryState.decryptForViewing] in einen
/// temporären Klartext-Zwischenspeicher, sonst direkt den Originalpfad –
/// und rendert je nach Typ Foto, Video oder Live Photo.
class _AssetPage extends StatefulWidget {
  final AssetData asset;
  final AppDatabase db;
  final StoragePaths paths;
  final LibraryState? library;
  final bool isCurrent;

  /// Ob die erkannten Gesichter als Rahmen über dem Foto liegen.
  final bool gesichterZeigen;

  /// Ob beiseitegelegte Gesichter grau mit im Bild stehen.
  final bool beiseitegelegteZeigen;

  /// Ändert sich, sobald an den Gesichtern etwas geändert wurde – dann
  /// lädt die Seite ihre Rahmen neu.
  final int gesichterStand;

  /// Ein Rechtsklick auf einen Rahmen; `null`, wo das Menü keine
  /// Gesichtseinträge trägt.
  final void Function(FaceData gesicht, Offset stelle)? beiGesichtsmenue;

  /// Nach einer Änderung an den Gesichtern über einen Tipp auf den Rahmen.
  final VoidCallback? beiGesichterGeaendert;

  /// Ob ein Rahmen um ein übersehenes Gesicht aufgezogen werden kann.
  /// Immer nur auf der gerade sichtbaren Seite – ein Malmodus auf den
  /// Nachbarseiten des Blätterwerks wäre unsichtbar und würde dort still
  /// die Gesten fangen.
  final bool gesichtAufziehen;

  /// Wird gerufen, sobald ein Gesicht angelegt ist – der Modus endet dann.
  /// Nach jedem Rahmen von Hand, nicht dauerhaft: Es ist die Ausnahme,
  /// nicht die Arbeitsweise.
  final VoidCallback? beiGesichtAngelegt;

  /// Ob die gelesenen Textstellen als Kästen über dem Foto liegen.
  final bool textZeigen;

  /// Ob der Fokuspunkt aus der Originaldatei über dem Foto liegt (#511).
  final bool fokusZeigen;
  final bool focusPeakingEnabled;

  /// Linien bei einem und zwei Dritteln – auf dem Foto, nicht dem Fenster.
  final bool drittelRaster;
  const _AssetPage({
    super.key,
    required this.asset,
    required this.db,
    required this.paths,
    required this.library,
    required this.isCurrent,
    this.gesichterZeigen = false,
    this.beiseitegelegteZeigen = false,
    this.gesichterStand = 0,
    this.beiGesichtsmenue,
    this.beiGesichterGeaendert,
    this.gesichtAufziehen = false,
    this.beiGesichtAngelegt,
    this.textZeigen = false,
    this.fokusZeigen = false,
    this.focusPeakingEnabled = false,
    this.drittelRaster = false,
  });

  @override
  State<_AssetPage> createState() => _AssetPageState();
}

class _AssetPageState extends State<_AssetPage> {
  /// Der Massstab der Vollbildansicht – gebraucht, damit [BildZoomGesten]
  /// ihn setzen kann (siehe dort: eine Magic Mouse kann nicht kneifen).
  final PhotoViewController _zoomsteuerung = PhotoViewController();

  /// HDR im Vollbild (#669): Ob das Foto gerade im Grundmass steht – nur
  /// dann liegt die native Ansicht darüber. Vergrössert zeigt Flutter
  /// allein, scharf bis in die Pixel.
  final PhotoViewScaleStateController _skalenzustand =
      PhotoViewScaleStateController();
  StreamSubscription<PhotoViewScaleState>? _skalenabo;
  bool _imGrundmass = true;

  /// Das Original für die native Ansicht; `null` heisst: nur Flutter, wie
  /// bisher.
  String? _hdrPfad;
  var _hdrLauf = 0;

  /// Die beiden Ecken, während ein Rahmen aufgezogen wird – in Punkten
  /// der Fotofläche, nicht des Fensters.
  Offset? _zugAnfang;
  Offset? _zugJetzt;

  // Einmalig ermittelt statt inline in build(): PageView.builder ruft
  // itemBuilder bei jedem Rebuild der übergeordneten Ansicht (z.B. nach dem
  // Umschalten eines Favoriten) für alle aktuell aufgebauten Seiten erneut
  // auf – ein dort neu erzeugtes Future würde bei gesperrten Fotos jedes Mal
  // eine erneute Entschlüsselung anstoßen. Dateipfad/Sperrstatus ändern sich
  // nicht, solange dieses Asset in der Vollbildansicht angezeigt wird (beim
  // Sperren wird die Ansicht sofort verlassen, siehe onLock oben).
  late final Future<File> _fileFuture = _resolveFile();

  /// Fokus-Peaking-Overlay (siehe blur_detection.dart), nur berechnet
  /// während widget.focusPeakingEnabled && widget.isCurrent && Bildtyp
  /// IMAGE. `null` heißt "noch nicht fertig/nicht angefordert" – die
  /// Foto-Anzeige wartet NICHT darauf, das Overlay blendet sich nachträglich
  /// ein, sobald es vorliegt.
  Uint8List? _focusPeakingOverlay;
  Timer? _focusPeakingDebounce;

  /// Die erkannten Gesichter dieses Fotos samt den Namen dahinter – erst
  /// geladen, wenn jemand sie sehen will. Ein Foto ohne Rahmen soll
  /// nicht für jede Seite der Blätterliste eine Abfrage kosten.
  List<FaceData> _gesichter = const [];
  Map<String, String> _gesichtsnamen = const {};

  /// Die gelesenen Textstellen dieses Fotos. Anders als die Gesichter
  /// kostet das keine Abfrage – sie stehen in der Asset-Zeile selbst.
  late final List<Textstelle> _stellen = textstellenAusJson(
    widget.asset.ocrBoxen,
  );

  /// Die Masse des angezeigten Bildes. Gebraucht, weil die Kästen als
  /// Anteile davon gespeichert sind – ohne sie liegt jeder Rahmen falsch.
  Size? _bildmasse;

  /// Der Fokuspunkt (#511), gelesen beim ersten Einschalten. `null` mit
  /// [_fokusGeladen] heisst: Die Datei hat keinen.
  Fokusangabe? _fokus;
  bool _fokusGeladen = false;

  /// Gelesen wird je Foto einmal je Programmlauf – beim Blättern mit
  /// eingeschaltetem Rahmen sonst bei jedem Seitenwechsel neu.
  static final _fokusSpeicher = <String, Fokusangabe?>{};

  /// Nur das Original trägt den Fokuspunkt der Kamera. Eine entwickelte,
  /// restaurierte oder zugeschnittene Fassung zeigt einen anderen
  /// Ausschnitt; der Rahmen läge daneben.
  bool get _fokusFaehig {
    final a = widget.asset;
    return a.type == 'IMAGE' &&
        !a.isLocked &&
        a.restoredRelativePath == null &&
        a.developedRelativePath == null &&
        a.trimmedRelativePath == null;
  }

  Future<void> _fokusLaden() async {
    final asset = widget.asset;
    if (!_fokusFaehig) {
      if (!_fokusGeladen) setState(() => _fokusGeladen = true);
      return;
    }
    Fokusangabe? fokus;
    if (_fokusSpeicher.containsKey(asset.id)) {
      fokus = _fokusSpeicher[asset.id];
    } else {
      try {
        // Das Original, nicht die Vorschau: Nur dort stehen die
        // Herstellerangaben. Verbunden holt `bereit` es vom Server.
        final datei = await widget.paths.bereit(asset.relativePath);
        fokus = await liesFokuspunkt(datei);
      } catch (_) {
        fokus = null;
      }
      _fokusSpeicher[asset.id] = fokus;
    }
    if (!mounted || widget.asset.id != asset.id) return;
    setState(() {
      _fokus = fokus;
      _fokusGeladen = true;
    });
  }

  /// Was die Fahne zum Fokuspunkt sagt – oder `null`, solange es nichts
  /// zu sagen gibt.
  String? _fokusHinweis(AppTexte t) {
    if (!widget.fokusZeigen || !_fokusGeladen) return null;
    final f = _fokus;
    if (f != null) return t.viewerFokusQuelle(f.quelle);
    return _fokusFaehig ? t.viewerKeinFokus : t.viewerFokusNurOriginal;
  }

  /// Für als 360° erkannte Fotos (siehe isEquirectangular360): zeigt per
  /// Default die Kugel-Ansicht, `true` schaltet auf die flache Vorschau um
  /// (falsch erkannt, oder der Nutzer will das Originalbild sehen).
  bool _showFlatPreview = false;

  /// Innerhalb der 360°-Ansicht: echte 3D-Kugel (Default) oder flaches
  /// Pan/Zoom über das equirechteckige Bild.
  Panorama360Mode _panoramaMode = Panorama360Mode.sphere;

  /// Legt die angetippte Zeile in die Zwischenablage und sagt, was drin ist.
  ///
  /// Die Rückmeldung nennt den Text selbst und nicht nur „kopiert": Bei
  /// dicht stehenden Zeilen ist die Frage, welche man getroffen hat, die
  /// einzige, die sich hier stellt.
  Future<void> _zeileKopieren(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    melde.erfolg(AppTexte.of(context).viewerZeileKopiert(text));
  }

  Future<void> _videobildSichern(Duration position) async {
    final t = AppTexte.of(context);
    final ergebnis = await widget.library!.sichereVideobild(
      widget.asset,
      position,
    );
    final sekunden = position.inSeconds;
    final stelle =
        '${sekunden ~/ 60}:${(sekunden % 60).toString().padLeft(2, '0')}';
    switch (ergebnis) {
      case Videobildergebnis.gesichert:
        melde.erfolg(t.viewerVideobildGesichert(stelle));
      case Videobildergebnis.schonDa:
        melde.hinweis(t.viewerVideobildSchonDa);
      case Videobildergebnis.fehlgeschlagen:
        melde.fehler(t.viewerVideobildFehler);
    }
  }

  Future<File> _resolveFile() {
    // Der Rechner zeigt das Original, nicht das Ansichtsbild für Handy und
    // Browser (#333) – bis 4096 Punkte und beim Zoomen.
    final relativePath = displayRelativePath(
      widget.asset,
      mitAnsichtsbild: false,
    );
    if (widget.asset.isLocked && widget.library != null) {
      return widget.library!.decryptForViewing(relativePath);
    }
    // In einer verbundenen Bibliothek erst vom Server geholt.
    return widget.paths.bereit(relativePath);
  }

  /// Die Datei für alles neben der Anzeige – Masse, Gesichter – oder
  /// `null`, wenn sie sich nicht holen lässt. Den Grund zeigt [build]; ein
  /// zweites `await` auf dieselbe gescheiterte Zukunft liefe sonst als
  /// unbehandelte Ausnahme ins Leere.
  Future<File?> _dateiWennDa() async {
    try {
      return await _fileFuture;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _maybeScheduleFocusPeaking();
    if (widget.gesichterZeigen) unawaited(_gesichterLaden());
    if (_brauchtMasse(widget)) unawaited(_masseSicherstellen());
    if (widget.fokusZeigen) unawaited(_fokusLaden());
    _skalenabo = _skalenzustand.outputScaleStateStream.listen((zustand) {
      final grund = zustand == PhotoViewScaleState.initial;
      if (grund != _imGrundmass && mounted) {
        setState(() => _imGrundmass = grund);
      }
    });
    unawaited(_hdrPruefen());
  }

  /// Ob die native HDR-Ansicht über dieses Foto kommt (#669): nur am Mac
  /// mit eingeschaltetem „HDR anzeigen“, auf der sichtbaren Seite, für ein
  /// Foto, dessen Original eine Gain Map trägt und das weder entwickelt
  /// noch restauriert ist ([hdrFassung]), nicht gesperrt und kein
  /// Panorama – und nur, wenn der Bildschirm HDR zeigen kann.
  Future<void> _hdrPruefen() async {
    final lauf = ++_hdrLauf;
    final a = widget.asset;
    String? pfad;
    if (HdrAnzeige.moeglich &&
        widget.isCurrent &&
        hdrFassung(a) &&
        !a.isLocked &&
        !isPanorama(a)) {
      await HdrAnzeige.lies();
      if (HdrAnzeige.an.value && await HdrAnzeige.bildschirmKann()) {
        try {
          pfad = (await widget.paths.bereit(a.relativePath)).path;
        } catch (_) {
          // Ohne Original (offline) bleibt es beim Bild von Flutter.
        }
      }
    }
    if (!mounted || lauf != _hdrLauf || pfad == _hdrPfad) return;
    setState(() => _hdrPfad = pfad);
  }

  /// Raster, Textkästen und der Rahmen zum Nachtragen brauchen die Masse
  /// des Bildes so wie die Gesichtsrahmen – unabhängig davon, ob die
  /// Gesichter an sind. Die Gesichtsrahmen holen sie in [_gesichterLaden]
  /// mit.
  ///
  /// Eine Ebene, die hier fehlt, erscheint nie: Früher holte nur das
  /// Raster die Masse selbst; „Erkannten Text hervorheben“ allein zeigte
  /// deshalb keine Rahmen, erst zusammen mit „Gesichter zeigen“.
  bool _brauchtMasse(_AssetPage w) =>
      w.drittelRaster ||
      (w.textZeigen && _stellen.isNotEmpty) ||
      w.fokusZeigen ||
      w.gesichtAufziehen;

  /// Nur mit den Massen ist das Kind der Zoomfläche genau das Foto, und
  /// ein Drittel des Fotos liegt nicht auf einem Drittel des Fensters samt
  /// schwarzer Ränder.
  Future<void> _masseSicherstellen() async {
    if (_bildmasse != null) return;
    final asset = widget.asset;
    final breite = asset.widthPx, hoehe = asset.heightPx;
    if (breite != null && hoehe != null && breite > 0 && hoehe > 0) {
      setState(() => _bildmasse = Size(breite.toDouble(), hoehe.toDouble()));
      return;
    }
    // Ohne Datei (offline, Original nicht hier) zeigt die Seite schon
    // ihren Hinweis; die Masse fehlen dann eben (BEA-177).
    final datei = await _dateiWennDa();
    if (datei == null || !mounted || widget.asset.id != asset.id) return;
    final masse = await _masseVon(begrenztesBild(datei));
    if (!mounted || widget.asset.id != asset.id) return;
    setState(() => _bildmasse = masse);
  }

  @override
  void didUpdateWidget(covariant _AssetPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ein anderes Foto in derselben Seite: Die alten Rahmen gehören zum
    // vorigen Bild und lägen sonst auf dem neuen.
    if (widget.asset.id != oldWidget.asset.id) {
      _gesichter = const [];
      _gesichtsnamen = const {};
      _bildmasse = null;
      _fokus = null;
      _fokusGeladen = false;
      if (widget.fokusZeigen) unawaited(_fokusLaden());
      if (widget.gesichterZeigen) unawaited(_gesichterLaden());
    } else if (widget.gesichterZeigen &&
        (!oldWidget.gesichterZeigen ||
            widget.gesichterStand != oldWidget.gesichterStand)) {
      unawaited(_gesichterLaden());
    }
    if (_brauchtMasse(widget) &&
        (!_brauchtMasse(oldWidget) || widget.asset.id != oldWidget.asset.id)) {
      unawaited(_masseSicherstellen());
    }
    if (widget.isCurrent != oldWidget.isCurrent ||
        widget.asset.id != oldWidget.asset.id) {
      unawaited(_hdrPruefen());
    }
    if (widget.fokusZeigen &&
        !oldWidget.fokusZeigen &&
        widget.asset.id == oldWidget.asset.id) {
      unawaited(_fokusLaden());
    }
    if (widget.focusPeakingEnabled && widget.isCurrent) {
      if (!oldWidget.focusPeakingEnabled || !oldWidget.isCurrent) {
        _maybeScheduleFocusPeaking();
      }
    } else if (_focusPeakingOverlay != null || _focusPeakingDebounce != null) {
      _focusPeakingDebounce?.cancel();
      _focusPeakingDebounce = null;
      setState(() => _focusPeakingOverlay = null);
    }
  }

  @override
  void dispose() {
    _focusPeakingDebounce?.cancel();
    _zoomsteuerung.dispose();
    unawaited(_skalenabo?.cancel());
    _skalenzustand.dispose();
    super.dispose();
  }

  /// Ob über dem Foto etwas liegen soll: Gesichtsrahmen, der Rahmen zum
  /// Nachtragen, Textkästen, Fokus-Hervorhebung oder Drittel-Raster.
  bool get _mitEbenen =>
      widget.gesichterZeigen ||
      widget.gesichtAufziehen ||
      widget.textZeigen ||
      widget.fokusZeigen ||
      widget.focusPeakingEnabled ||
      widget.drittelRaster;

  /// Holt die Gesichter dieses Fotos und die Masse des Bildes.
  ///
  /// **Die Masse zuerst aus der Datenbank.** Dort stehen sie beim Import
  /// bereits, und sie zu lesen kostet nichts – dieselbe Reihenfolge wie
  /// in der Gesichts-Bearbeitung, wo sie sich bewährt hat. Fehlen sie
  /// (ältere Einträge, ungewöhnliche Formate), werden sie aus dem
  /// Bildanbieter geholt, der das Foto ohnehin anzeigt; ein zweites Mal
  /// dekodiert wird dabei nichts.
  ///
  /// Ohne Masse kein Rahmen: Der Anteil 0,3 ist für sich genommen kein
  /// Ort.
  Future<void> _gesichterLaden() async {
    final asset = widget.asset;
    if (asset.type != 'IMAGE' || asset.isLocked) return;
    final gesichter = await widget.db.facesForAsset(asset.id);
    if (!mounted) return;
    final personen = await widget.db.peopleForAsset(asset.id);
    if (!mounted || widget.asset.id != asset.id) return;
    final breite = asset.widthPx, hoehe = asset.heightPx;
    setState(() {
      _gesichter = gesichter;
      _gesichtsnamen = {for (final p in personen) p.id: p.name};
      if (breite != null && hoehe != null && breite > 0 && hoehe > 0) {
        _bildmasse = Size(breite.toDouble(), hoehe.toDouble());
      }
    });
    if (_bildmasse == null && gesichter.isNotEmpty) {
      final datei = await _dateiWennDa();
      if (datei == null || !mounted || widget.asset.id != asset.id) return;
      final masse = await _masseVon(begrenztesBild(datei));
      if (!mounted || widget.asset.id != asset.id) return;
      setState(() => _bildmasse = masse);
    }
  }

  /// Die Punktmasse eines Bildanbieters, sobald er geladen ist.
  Future<Size?> _masseVon(ImageProvider anbieter) {
    final fertig = Completer<Size?>();
    final strom = anbieter.resolve(ImageConfiguration.empty);
    late final ImageStreamListener horcher;
    horcher = ImageStreamListener(
      (info, _) {
        if (!fertig.isCompleted) {
          fertig.complete(
            Size(info.image.width.toDouble(), info.image.height.toDouble()),
          );
        }
        info.dispose();
        strom.removeListener(horcher);
      },
      onError: (_, _) {
        if (!fertig.isCompleted) fertig.complete(null);
        strom.removeListener(horcher);
      },
    );
    strom.addListener(horcher);
    return fertig.future;
  }

  /// Ein Tipp auf einen Rahmen.
  ///
  /// **Benannt führt zur Person, unbenannt fragt nach dem Namen.** Das
  /// war der eigentliche Mangel: Benennen ging bisher nur über „das erste
  /// unbenannte Gesicht dieses Fotos" in der Info-Ansicht – bei einer
  /// Gruppenaufnahme benannte man damit blind irgendwen.
  Future<void> _gesichtAngetippt(FaceData gesicht) async {
    final person = gesicht.personId;
    final bibliothek = widget.library;
    // Grau, also beiseitegelegt: Der Tipp holt es zurück – wie in der
    // Gesichts-Bearbeitung, auch wenn es einen Namen trägt.
    if (gesicht.isIgnored) {
      await gesichtZurueckholen(context, widget.db, gesicht);
      if (mounted) _gesichterGeaendert();
      return;
    }
    if (person != null) {
      if (bibliothek == null) return;
      final zeile = await (widget.db.select(
        widget.db.people,
      )..where((t) => t.id.equals(person))).getSingleOrNull();
      if (!mounted || zeile == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              PersonDetailScreen(library: bibliothek, person: zeile),
        ),
      );
      // Dort kann die Person umbenannt worden sein.
      if (mounted) _gesichterGeaendert();
      return;
    }
    // Ohne Bibliothek gibt es keinen Vorschlag – der Betrachter läuft auch
    // ohne sie (siehe [widget.library]).
    final geaendert = await gesichtBenennen(
      context,
      db: widget.db,
      paths: widget.paths,
      library: bibliothek,
      gesicht: gesicht,
      titel: AppTexte.of(context).viewerGesichtBenennen,
    );
    if (geaendert && mounted) _gesichterGeaendert();
  }

  /// Nach einer Änderung an den Gesichtern: Die Ansicht zählt mit, die
  /// Info-Ansicht lädt ihre Personen neu und diese Seite ihre Rahmen.
  void _gesichterGeaendert() {
    final melden = widget.beiGesichterGeaendert;
    if (melden != null) {
      melden();
    } else {
      unawaited(_gesichterLaden());
    }
  }

  /// Bestätigt eine automatische Zuordnung (PER-074).
  Future<void> _gesichtBestaetigen(FaceData gesicht) async {
    final person = gesicht.personId;
    if (person == null) return;
    await bestaetigeZuordnung(context, widget.db, [gesicht.id], person);
    _gesichterGeaendert();
  }

  /// Ein aufgezogener Rahmen wird zu einem Gesicht.
  ///
  /// [kasten] steht in Anteilen des Fotos (0..1) – dieselbe Rechnung wie
  /// bei den vorhandenen Rahmen, damit ein neuer dort landet, wo er
  /// aufgezogen wurde.
  Future<void> _rahmenFertig(Rect kasten) async {
    final bibliothek = widget.library;
    setState(() {
      _zugAnfang = null;
      _zugJetzt = null;
    });
    if (bibliothek == null) return;
    if (!rahmenGrossGenug(kasten)) {
      // Ein Tipp statt eines Zuges. Wortlos verwerfen sähe aus, als sei
      // der Modus kaputt.
      if (mounted) melde.hinweis(AppTexte.of(context).viewerRahmenZuKlein);
      return;
    }

    final personen = await widget.db.select(widget.db.people).get();
    if (!mounted) return;
    // Kein Vorschlag: Der Rahmen ist gerade erst entstanden, eine
    // Einbettung dazu gibt es noch nicht – sie entsteht beim Anlegen.
    final wahl = await showPersonPickerDialog(
      context,
      personen,
      paths: widget.paths,
      title: AppTexte.of(context).viewerGesichtNachtragen,
    );
    if (wahl == null || !mounted) return;

    // Eine neue Person entsteht erst mit dem Gesicht, in
    // gesichtVonHandAnlegen – sonst bliebe ohne Server eine leere zurück
    // (PER-090).
    final String? angelegt;
    try {
      final datei = await _fileFuture;
      angelegt = await gesichtVonHandAnlegen(
        library: bibliothek,
        assetId: widget.asset.id,
        bilddatei: datei,
        kasten: kasten,
        personId: wahl.existingPersonId,
        neuerName: wahl.newName,
        beiEinbettungsfehler: (e) {
          if (mounted) {
            melde.fehler(AppTexte.of(context).gesichtEmbeddingFehler('$e'));
          }
        },
      );
    } on Exception catch (e) {
      if (mounted) {
        melde.fehler(gesichtVonHandFehlertext(AppTexte.of(context), e));
      }
      return;
    }
    if (!mounted) return;
    if (angelegt == null) {
      melde.fehler(AppTexte.of(context).viewerRahmenNichtLesbar);
      return;
    }
    widget.beiGesichtAngelegt?.call();
    _gesichterGeaendert();
  }

  /// Nur für Fotos, nicht für Videos. Ein Live Photo zeigt mit
  /// eingeschalteter Hervorhebung sein Standbild wie jedes Foto (siehe
  /// [_mitEbenen]). Mit kurzer Verzögerung (Muster: Filmstrip-Debounce),
  /// damit schnelles Durchblättern per Pfeiltasten nicht bei jedem
  /// Zwischenstopp eine Berechnung anstößt, die sofort wieder verworfen wird.
  void _maybeScheduleFocusPeaking() {
    if (!widget.focusPeakingEnabled ||
        !widget.isCurrent ||
        widget.asset.type != 'IMAGE') {
      return;
    }
    _focusPeakingDebounce?.cancel();
    _focusPeakingDebounce = Timer(
      const Duration(milliseconds: 200),
      _computeFocusPeaking,
    );
  }

  Future<void> _computeFocusPeaking() async {
    final requestedAssetId = widget.asset.id;
    try {
      final file = await _fileFuture;
      final bytes = await file.readAsBytes();
      final overlay = await compute(computeFocusPeakingOverlay, bytes);
      if (!mounted ||
          widget.asset.id != requestedAssetId ||
          !widget.focusPeakingEnabled) {
        return;
      }
      setState(() => _focusPeakingOverlay = overlay);
    } catch (_) {
      // Overlay ist rein visuelles Extra – ein Fehler hier darf die
      // eigentliche Foto-Anzeige nicht stören.
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    return FutureBuilder<File>(
      future: _fileFuture,
      builder: (context, snapshot) {
        // Scheitert das Holen (verbunden, Server nicht erreichbar), ist
        // das ein Ergebnis und kein Warten: Die Seite zeigte sonst für
        // immer die Ladeanzeige, ohne Hinweis und ohne Vorschaubild.
        if (snapshot.hasError) {
          return _OriginalFehlt(
            asset: asset,
            paths: widget.paths,
            fehler: snapshot.error!,
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final file = snapshot.data!;
        // Ein Live Photo spielt auf seiner eigenen Seite sein Video ab –
        // die kennt aber keine der Ebenen über dem Foto. Ist eine davon
        // eingeschaltet, zeigt es das Standbild wie jedes Foto (#225):
        // Vorher erschien beim Nachtragen eines Gesichts kein Rahmen, und
        // die Rahmen der erkannten Gesichter fehlten ebenso – bei fast
        // jedem iPhone-Foto.
        if (asset.type == 'IMAGE' &&
            asset.linkedAssetId != null &&
            !_mitEbenen) {
          return _LivePhotoPage(
            db: widget.db,
            paths: widget.paths,
            library: widget.library,
            imageFile: file,
            videoAssetId: asset.linkedAssetId!,
            isLocked: asset.isLocked,
            isPanorama: isPanorama(asset),
          );
        }
        if (asset.type != 'IMAGE') {
          return _VideoPage(
            file: file,
            isCurrent: widget.isCurrent,
            onBildSichern: widget.library == null || widget.asset.isLocked
                ? null
                : _videobildSichern,
          );
        }
        if (isEquirectangular360(asset) && !_showFlatPreview) {
          final isSphere = _panoramaMode == Panorama360Mode.sphere;
          return Stack(
            children: [
              Panorama360View(imageFile: file, mode: _panoramaMode),
              // Oben links, nicht rechts: Oben rechts unter der Titelleiste
              // steht die Glocke des Meldungsfensters, solange es
              // ungelesene Meldungen gibt (siehe meldungsfenster.dart) – ein
              // Klick dort öffnete den Verlauf statt dieses Knopfs.
              Positioned(
                top: 8,
                left: 8,
                child: Row(
                  children: [
                    _NavArrowButton(
                      icon: isSphere
                          ? Icons.panorama_horizontal
                          : Icons.threed_rotation,
                      tooltip: isSphere
                          ? AppTexte.of(context).viewerFlachesSchwenken
                          : AppTexte.of(context).viewerKugelSchwenken,
                      onPressed: () => setState(() {
                        _panoramaMode = isSphere
                            ? Panorama360Mode.flat
                            : Panorama360Mode.sphere;
                      }),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _NavArrowButton(
                      icon: Icons.crop_original,
                      tooltip: AppTexte.of(context).viewerFlacheVorschau,
                      onPressed: () => setState(() => _showFlatPreview = true),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        final overlay = _focusPeakingOverlay;
        // Die Rahmen brauchen die Masse des Bildes: Ohne sie ist der
        // Anteil 0,3 kein Ort.
        final masse = _bildmasse;
        final rahmen =
            widget.gesichterZeigen && masse != null && _gesichter.isNotEmpty;
        final textkaesten =
            widget.textZeigen && masse != null && _stellen.isNotEmpty;
        final fokuskaesten =
            widget.fokusZeigen &&
            masse != null &&
            (_fokus?.bereiche.isNotEmpty ?? false);
        final fokusHinweis = _fokusHinweis(AppTexte.of(context));
        final fokusFahne = fokusHinweis == null || !widget.isCurrent
            ? null
            : Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                top: AppSpacing.md,
                child: IgnorePointer(
                  child: Center(child: _Hinweisfahne(text: fokusHinweis)),
                ),
              );
        // Der Malmodus zählt mit: Gerade auf einem Foto, auf dem die
        // Erkennung NICHTS gefunden hat, will man nachtragen – und dort ist
        // `rahmen` falsch, weil es keine Rahmen gibt. Ohne diese Zeile wäre
        // Nachtragen genau dort unmöglich, wo es am nötigsten ist.
        final malen = widget.gesichtAufziehen && masse != null;
        final raster = widget.drittelRaster && masse != null;
        // Eine Überlagerung genügt, damit das Kind genau das Bild sein muss.
        final ueberlagert =
            rahmen || textkaesten || fokuskaesten || malen || raster;
        if (overlay == null && !ueberlagert) {
          return Stack(
            children: [
              BildZoomGesten(
                steuerung: _zoomsteuerung,
                child: PhotoView(
                  imageProvider: begrenztesBild(file),
                  controller: _zoomsteuerung,
                  scaleStateController: _skalenzustand,
                  backgroundDecoration: const BoxDecoration(
                    color: Colors.black,
                  ),
                  initialScale: isPanorama(asset)
                      ? PhotoViewComputedScale.covered
                      : null,
                  minScale: isPanorama(asset)
                      ? PhotoViewComputedScale.covered
                      : null,
                ),
              ),
              // HDR (#669): im Grundmass dasselbe Foto als EDR darüber.
              // Nur in diesem Zweig – über Rahmen und Kästen gehört das
              // Bild von Flutter, an dem sie ausgerichtet sind.
              if (_hdrPfad case final pfad? when _imGrundmass)
                Positioned.fill(
                  child: HdrBild(key: ValueKey(pfad), pfad: pfad),
                ),
              // Im Malmodus steht stattdessen die Fahne zum Aufziehen – der
              // Malmodus ist eine Überlagerung und landet im Zweig unten.
              if (widget.gesichterZeigen && _gesichter.isEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: AppSpacing.md,
                  child: Center(
                    child: _Hinweisfahne(
                      text: AppTexte.of(context).viewerKeineGesichter,
                    ),
                  ),
                ),
              // Zwei verschiedene Auskünfte, und der Unterschied trägt:
              // „kein Text im Bild" ist ein Ergebnis, „noch keine Stellen
              // gespeichert" ist ein Foto aus einem Lauf vor Schema 60, das
              // die Texterkennung noch einmal anfassen muss.
              if (widget.textZeigen && _stellen.isEmpty)
                Positioned(
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  bottom: widget.gesichterZeigen && _gesichter.isEmpty
                      ? 56
                      : AppSpacing.md,
                  child: Center(
                    child: _Hinweisfahne(
                      text: (widget.asset.ocrText ?? '').trim().isEmpty
                          ? AppTexte.of(context).viewerKeinText
                          : AppTexte.of(context).viewerTextNochNicht,
                    ),
                  ),
                ),
              ?fokusFahne,
              // Oben links wie die Knöpfe der Kugel – siehe dort.
              if (isEquirectangular360(asset))
                Positioned(
                  top: 8,
                  left: 8,
                  child: _NavArrowButton(
                    icon: Icons.public,
                    tooltip: AppTexte.of(context).ansicht360,
                    onPressed: () => setState(() => _showFlatPreview = false),
                  ),
                ),
            ],
          );
        }
        return LayoutBuilder(
          builder: (context, aussen) {
            // Mit Rahmen ist das Kind genau das Bild – nur dann liegt ein
            // Kasten bei 0,3 auch auf drei Zehnteln des Fotos und nicht auf
            // drei Zehnteln des Fensters samt seiner schwarzen Ränder.
            //
            // **So gross, wie es im Fenster steht, nicht in Fotopunkten**
            // (#225). PhotoView legt das Kind in eine Box von der Grösse
            // des Fensters und verkleinert beides; getroffen wird aber gegen
            // die unverkleinerte Box. Ein Foto von 4284 × 5712 Punkten nahm
            // so nur in einem Fleck um die Mitte Klicks an – kein Gesicht
            // weiter oben liess sich benennen, und der Zug zum Nachtragen
            // kam nicht an. Innen bleibt es bei Fotopunkten
            // ([_InFotopunkten]), damit alle Rechnungen in Anteilen gleich
            // bleiben.
            final gezeigt = ueberlagert
                ? applyBoxFit(BoxFit.contain, masse, aussen.biggest).destination
                : null;
            // Von Fotopunkten zum Kind: Der Zoom von PhotoView zählt jetzt
            // ab dieser Grösse, Schrift und Grenzen rechnen in Fotopunkten.
            final verkleinerung = gezeigt == null
                ? 1.0
                : gezeigt.width / masse!.width;
            return Stack(
              fit: StackFit.expand,
              children: [
                BildZoomGesten(
                  steuerung: _zoomsteuerung,
                  kleinster: 0.1 / verkleinerung,
                  groesster: 8.0 / verkleinerung,
                  child: PhotoView.customChild(
                    controller: _zoomsteuerung,
                    backgroundDecoration: const BoxDecoration(
                      color: Colors.black,
                    ),
                    childSize: gezeigt,
                    // Ohne das verschöbe der Zug das Bild, statt einen Rahmen zu
                    // malen: PhotoView greift dieselbe Geste ab.
                    disableGestures: malen,
                    initialScale: isPanorama(asset)
                        ? PhotoViewComputedScale.covered
                        : null,
                    minScale: isPanorama(asset)
                        ? PhotoViewComputedScale.covered
                        : null,
                    child: _InFotopunkten(
                      masse: gezeigt == null ? null : masse,
                      child: GestureDetector(
                        // `opaque` nur im Malmodus: Sonst schluckte diese Fläche die
                        // Tipps auf die Gesichtsrahmen darunter.
                        behavior: malen
                            ? HitTestBehavior.opaque
                            : HitTestBehavior.deferToChild,
                        // Der Rahmen beginnt dort, wo die Maus gedrückt wurde – nicht
                        // dort, wo der Zug als Zug erkannt war. Sonst setzte die
                        // Ecke ein paar Punkte neben dem Klick an.
                        dragStartBehavior: DragStartBehavior.down,
                        // Nur Maus, Stift und Finger – nicht das Wischen auf Trackpad
                        // oder Magic Mouse (Issue #17). Ein Finger, der beim Ziehen
                        // über die Magic Mouse streicht, kam sonst als zweiter Zeiger
                        // in denselben Zug, und seit Flutter 3.22 lenkt der jüngste
                        // Zeiger: Die Ecke sprang mitten im Ziehen an seine Stelle.
                        supportedDevices: const {
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.stylus,
                          PointerDeviceKind.invertedStylus,
                          PointerDeviceKind.touch,
                        },
                        onPanStart: malen
                            ? (d) => setState(() {
                                _zugAnfang = d.localPosition;
                                _zugJetzt = d.localPosition;
                              })
                            : null,
                        onPanUpdate: malen
                            ? (d) => setState(() => _zugJetzt = d.localPosition)
                            : null,
                        onPanEnd: malen
                            ? (_) {
                                final a = _zugAnfang, b = _zugJetzt;
                                if (a == null || b == null) return;
                                // Die Umrechnung steht in [kastenAusZug] und nicht
                                // hier: Sie ist die Umkehrung dessen, was
                                // [Gesichtsrahmen] rechnet, und das gehört geprüft.
                                unawaited(
                                  _rahmenFertig(kastenAusZug(a, b, masse)),
                                );
                              }
                            : null,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Derselbe Deckel wie im Zweig ohne Überlagerung. Er
                            // fehlte hier: Die Fokus-Hervorhebung einzuschalten hob
                            // dasselbe Foto von 4096 Punkten auf seine volle Grösse –
                            // bei der breitesten Aufnahme der Prüfbibliothek von 64 MB
                            // auf 317 MB. Das Overlay selbst ist ohnehin begrenzt
                            // (siehe computeFocusPeakingOverlay).
                            Image(
                              image: begrenztesBild(file),
                              fit: BoxFit.contain,
                            ),
                            if (overlay != null)
                              Image.memory(overlay, fit: BoxFit.contain),
                            if (raster)
                              const IgnorePointer(
                                child: CustomPaint(painter: Drittelraster()),
                              ),
                            if (rahmen)
                              for (final gesicht in _gesichter)
                                if (widget.beiseitegelegteZeigen ||
                                    !gesicht.isIgnored)
                                  // Der Massstab folgt dem Zoom: Die Namen bleiben
                                  // auf dem Schirm gleich gross (Issue #16).
                                  StreamBuilder<PhotoViewControllerValue>(
                                    stream: _zoomsteuerung.outputStateStream,
                                    builder: (context, zustand) =>
                                        Gesichtsrahmen(
                                          gesicht: gesicht,
                                          personName:
                                              _gesichtsnamen[gesicht.personId],
                                          flaeche: masse,
                                          massstab:
                                              (zustand.data?.scale ??
                                                  _zoomsteuerung.scale ??
                                                  1) *
                                              verkleinerung,
                                          beiTipp: () =>
                                              _gesichtAngetippt(gesicht),
                                          beiMenue:
                                              widget.beiGesichtsmenue == null
                                              ? null
                                              : (stelle) =>
                                                    widget.beiGesichtsmenue!(
                                                      gesicht,
                                                      stelle,
                                                    ),
                                          beiBestaetigen: () =>
                                              _gesichtBestaetigen(gesicht),
                                        ),
                                  ),
                            if (textkaesten)
                              for (final stelle in _stellen)
                                Textrahmen(
                                  stelle: stelle,
                                  flaeche: masse,
                                  beiTipp: _zeileKopieren,
                                ),
                            if (fokuskaesten)
                              for (final bereich in _fokus!.bereiche)
                                Fokusrahmen(bereich: bereich, flaeche: masse),
                            // Der Rahmen, der gerade gezogen wird. Ohne ihn zöge man
                            // blind und sähe erst nach dem Loslassen, was man getroffen
                            // hat.
                            if (malen &&
                                _zugAnfang != null &&
                                _zugJetzt != null)
                              Positioned.fromRect(
                                rect: begrenzterZug(
                                  _zugAnfang!,
                                  _zugJetzt!,
                                  masse,
                                ),
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      // Auf dem Schirm zwei Punkte breit:
                                      // In Fotopunkten wären es bei einem
                                      // grossen Foto nur Bruchteile davon.
                                      border: Border.all(
                                        color: Colors.orangeAccent,
                                        width:
                                            2 /
                                            ((_zoomsteuerung.scale ?? 1) *
                                                verkleinerung),
                                      ),
                                      color: Colors.orangeAccent.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                ?fokusFahne,
                // Im Malmodus sagt die Fahne, was zu tun ist. Sie stand
                // bisher nur im Zweig ohne Überlagerung – den der Malmodus
                // nie erreicht.
                if (malen)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: AppSpacing.md,
                    child: IgnorePointer(
                      child: Center(
                        child: _Hinweisfahne(
                          text: AppTexte.of(context).viewerAufziehenHinweis,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Legt [child] in Fotopunkten an ([masse]) und zeigt es so gross, wie
/// PhotoView es vorgibt. Ohne [masse] bleibt [child] unverändert.
///
/// Die Rahmen, der Zug zum Nachtragen und die Textkästen rechnen in
/// Fotopunkten – siehe [Gesichtsrahmen] und [kastenAusZug]. Die
/// Verkleinerung auf die Fenstergrösse nimmt [FittedBox] vor, und die
/// rechnet auch beim Treffen um.
class _InFotopunkten extends StatelessWidget {
  final Size? masse;
  final Widget child;
  const _InFotopunkten({required this.masse, required this.child});

  @override
  Widget build(BuildContext context) {
    final m = masse;
    if (m == null) return child;
    return FittedBox(
      child: SizedBox.fromSize(size: m, child: child),
    );
  }
}

/// Ein kurzer Satz auf dunklem Grund, über das Foto gelegt.
///
/// Gebraucht für die Auskunft „hier ist kein Gesicht". Ohne sie sähe das
/// Einschalten der Rahmen bei einer Landschaftsaufnahme aus, als sei der
/// Knopf kaputt.
/// Was eine Seite zeigt, deren Original sich nicht holen liess: das
/// Vorschaubild, soweit es da ist, und darüber den Grund.
class _OriginalFehlt extends StatelessWidget {
  final AssetData asset;
  final StoragePaths paths;
  final Object fehler;

  const _OriginalFehlt({
    required this.asset,
    required this.paths,
    required this.fehler,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final vorschau = asset.isLocked ? null : asset.thumbnailRelativePath;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (vorschau != null)
          bibliotheksbild(
            paths,
            vorschau,
            fit: BoxFit.contain,
            // Eine Miniatur, aber mit Deckel wie jedes Bild aus der
            // Bibliothek (siehe test/bilddekodierung_test.dart).
            cacheWidth: 1024,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        Positioned(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.md,
          child: Center(
            child: _Hinweisfahne(
              text: fehler is KeineVerbindung
                  ? t.viewerOriginalNichtDa
                  : t.viewerOriginalFehler,
            ),
          ),
        ),
      ],
    );
  }
}

class _Hinweisfahne extends StatelessWidget {
  final String text;
  const _Hinweisfahne({required this.text});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
    ),
  );
}

/// Lädt den verknüpften Video-Asset-Datensatz (für den Dateipfad) und zeigt
/// dann die Live-Photo-Ansicht mit Press-and-Hold-Wiedergabe.
class _LivePhotoPage extends StatefulWidget {
  final AppDatabase db;
  final StoragePaths paths;
  final LibraryState? library;
  final File imageFile;
  final String videoAssetId;
  final bool isLocked;
  final bool isPanorama;
  const _LivePhotoPage({
    required this.db,
    required this.paths,
    required this.library,
    required this.imageFile,
    required this.videoAssetId,
    required this.isLocked,
    required this.isPanorama,
  });

  @override
  State<_LivePhotoPage> createState() => _LivePhotoPageState();
}

class _LivePhotoPageState extends State<_LivePhotoPage> {
  /// Siehe [BildZoomGesten] – eigene Steuerung, weil dies ein eigener
  /// Zustand ist.
  final PhotoViewController _zoomsteuerung = PhotoViewController();

  @override
  void dispose() {
    _zoomsteuerung.dispose();
    super.dispose();
  }

  late final Future<AssetData?> _videoAssetFuture = widget.db.assetById(
    widget.videoAssetId,
  );
  // Erst berechenbar, sobald _videoAssetFuture aufgelöst ist – deshalb per
  // `??=` einmalig gecacht statt (wie ursprünglich) bei jedem Rebuild neu im
  // FutureBuilder-Callback erzeugt zu werden.
  Future<File>? _videoFileFuture;

  Future<File> _resolveVideoFile(AssetData videoAsset) {
    return _videoFileFuture ??= (widget.isLocked && widget.library != null
        ? widget.library!.decryptForViewing(videoAsset.relativePath)
        : widget.paths.bereit(videoAsset.relativePath));
  }

  /// Das Standbild ohne Live-Funktion.
  Widget _standbild() => BildZoomGesten(
    steuerung: _zoomsteuerung,
    child: PhotoView(
      imageProvider: begrenztesBild(widget.imageFile),
      controller: _zoomsteuerung,
      backgroundDecoration: const BoxDecoration(color: Colors.black),
      initialScale: widget.isPanorama ? PhotoViewComputedScale.covered : null,
      minScale: widget.isPanorama ? PhotoViewComputedScale.covered : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AssetData?>(
      future: _videoAssetFuture,
      builder: (context, snapshot) {
        final videoAsset = snapshot.data;
        if (videoAsset == null) {
          // Video (noch) nicht geladen oder wurde gelöscht – Standbild ohne
          // Live-Funktion zeigen, statt die Ansicht zu blockieren.
          return _standbild();
        }
        return FutureBuilder<File>(
          future: _resolveVideoFile(videoAsset),
          builder: (context, videoSnapshot) {
            // Lässt sich die Videohälfte nicht holen (verbunden, ohne
            // Server), bleibt das Foto selbst – nicht eine Ladeanzeige
            // für immer.
            if (videoSnapshot.hasError) return _standbild();
            if (!videoSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return LivePhotoView(
              imageFile: widget.imageFile,
              videoFile: videoSnapshot.data!,
            );
          },
        );
      },
    );
  }
}

class _VideoPage extends StatefulWidget {
  final File file;
  final bool isCurrent;

  /// Sichert das gerade gezeigte Bild als Foto; `null` blendet den Knopf
  /// aus (gesperrte Videos: Das Standbild läge im Klartext daneben).
  final Future<void> Function(Duration position)? onBildSichern;
  const _VideoPage({
    required this.file,
    required this.isCurrent,
    this.onBildSichern,
  });

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  // Nicht mehr eager im Feld-Initialisierer erzeugt: PageView.builder kann
  // Nachbarseiten schon vorab aufbauen, bevor zu ihnen geblättert wurde – ein
  // dort sofort erzeugter, initialisierter und abspielender
  // Videocontroller würde dann außerhalb der sichtbaren Seite unnötig
  // Speicher/Decoder-Ressourcen belegen und (bei zwei gleichzeitig
  // abspielenden Videos) sogar doppelten Ton erzeugen. Stattdessen wird der
  // Controller erst erzeugt, sobald diese Seite tatsächlich [isCurrent] ist,
  // und beim Verlassen pausiert statt weiterzulaufen.
  VideoPlaybackController? _controller;
  bool _sichert = false;

  @override
  void initState() {
    super.initState();
    if (widget.isCurrent) _ensureController();
  }

  @override
  void didUpdateWidget(covariant _VideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCurrent && !oldWidget.isCurrent) {
      _ensureController();
      _controller?.play();
    } else if (!widget.isCurrent && oldWidget.isCurrent) {
      _controller?.pause();
    }
  }

  void _ensureController() {
    if (_controller != null) return;
    final controller = VideoPlaybackController();
    _controller = controller;
    controller.open(widget.file, loop: true).then((ok) {
      if (!mounted) return;
      setState(() {});
      if (ok && widget.isCurrent) controller.play();
    });
    // Start/Stopp kommt bei media_kit über einen Strom, nicht über einen
    // ChangeNotifier – ohne dieses Abo bliebe das Play-Symbol stehen.
    controller.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.isReady) {
      return widget.isCurrent
          ? const Center(child: CircularProgressIndicator())
          : const ColoredBox(color: Colors.black);
    }
    return Center(
      child: GestureDetector(
        onTap: () => setState(() {
          controller.isPlaying ? controller.pause() : controller.play();
        }),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: controller.aspectRatio,
              child: VideoSurface(controller: controller),
            ),
            // Kurz aufblitzendes Play-Symbol, solange pausiert (z.B. direkt
            // nach dem Öffnen oder nach einem Tap zum Pausieren).
            if (!controller.isPlaying)
              const Icon(Icons.play_arrow, color: Colors.white70, size: 72),
            if (widget.onBildSichern case final sichern?)
              // Oben links: Oben rechts steht die Glocke des
              // Meldungsfensters (siehe die Knöpfe der 360°-Ansicht).
              Positioned(
                top: AppSpacing.sm,
                left: AppSpacing.sm,
                child: IconButton.filledTonal(
                  tooltip: AppTexte.of(context).viewerVideobildSichern,
                  icon: _sichert
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_photo_alternate_outlined),
                  onPressed: _sichert
                      ? null
                      : () async {
                          // Anhalten: Gesichert wird das Bild, das man
                          // sieht, nicht eines ein paar Bilder später.
                          controller.pause();
                          setState(() => _sichert = true);
                          try {
                            await sichern(controller.position);
                          } finally {
                            if (mounted) setState(() => _sichert = false);
                          }
                        },
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: VideoProgressBar(
                controller: controller,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Linien bei einem und zwei Dritteln der Fläche, hell mit dunklem Saum –
/// so bleiben sie auf Schnee wie auf Nacht sichtbar.
@visibleForTesting
class Drittelraster extends CustomPainter {
  const Drittelraster();

  @override
  void paint(Canvas canvas, Size size) {
    final saum = Paint()
      ..color = Colors.black54
      ..strokeWidth = 3;
    final linie = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1;
    for (final stift in [saum, linie]) {
      for (final t in [1 / 3, 2 / 3]) {
        canvas.drawLine(
          Offset(size.width * t, 0),
          Offset(size.width * t, size.height),
          stift,
        );
        canvas.drawLine(
          Offset(0, size.height * t),
          Offset(size.width, size.height * t),
          stift,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Drittelraster old) => false;
}
