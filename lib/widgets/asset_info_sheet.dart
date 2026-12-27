import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'datierungs_dialog.dart';
import '../services/datierungstext.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import 'package:kern/services/zeitversatz.dart';
import 'package:kern/services/datumsvorschlag.dart';
import 'package:kern/services/namensdatum.dart';
import '../screens/aufnahmedaten_screen.dart' show vorschlagsdatumText;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:kern/db/database.dart';
import '../screens/person_detail_screen.dart';
import '../screens/search_screen.dart';
import 'package:kern/services/search_filters.dart';
import '../screens/serienvergleich_screen.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:kern/services/asset_format.dart';
import 'package:kern/services/herkunft.dart';
import '../services/bearbeitung_zuruecknehmen.dart';
import '../services/export_service.dart';
import 'eigene_orte.dart';
import 'damals_zeile.dart';
import 'sprachnotiz_knopf.dart';
import 'wanderpunkt_zeile.dart';
import 'package:kern/services/schlagwortnachbarn.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/textstellen.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'color_label_picker.dart';
import 'mini_location_map.dart';
import 'person_picker_dialog.dart';
import 'star_rating.dart';
import 'selection_action_bar.dart' show confirmDialog;
import '../services/meldungsdienst.dart';
import 'namens_dialog.dart' show frageNamen;
import 'automatisch_zugeordnet_marke.dart';
import 'profilbild.dart';
import 'package:kern/services/laendernamen.dart';
import 'package:kern/services/exif_camera.dart'
    show ersteWahl, fruehesteAufnahme;
import 'einfuegbares_menue.dart';

/// Info-Ansicht für ein einzelnes Asset (Foto/Video) in der Vollbildvorschau
/// – Layout angelehnt an Google Fotos: Zeilen mit Icon, Titel und optionalem
/// Untertext statt Label/Wert-Paaren, randlose Karte am unteren Ende statt
/// eingerahmt. Zeigt Beschreibung, zugeordnete Personen, Aufnahmedatum,
/// Datei-/Kamera-Metadaten, Tags und Ort – vieles davon direkt korrigierbar,
/// z.B. wenn die EXIF-Daten fehlen oder falsch sind, oder für Videos, die
/// grundsätzlich keine EXIF-GPS-Daten haben.
///
/// Ruft [onUpdated] nach jeder Änderung mit dem frisch aus der DB gelesenen
/// Asset auf, damit die aufrufende Vollbildansicht ihre Anzeige (Favorit,
/// Datum im Titel, …) synchron halten kann.
class AssetInfoSheet extends StatefulWidget {
  final AssetData asset;
  final AppDatabase db;
  final StoragePaths paths;
  final void Function(AssetData updated) onUpdated;
  final VoidCallback onClose;

  /// Ändert sich, wenn an den Gesichtern des Fotos etwas geändert wurde –
  /// dann lädt die Personenzeile neu.
  final int gesichterStand;

  const AssetInfoSheet({
    super.key,
    required this.asset,
    required this.db,
    required this.paths,
    required this.onUpdated,
    required this.onClose,
    this.gesichterStand = 0,
  });

  @override
  State<AssetInfoSheet> createState() => _AssetInfoSheetState();
}

/// Eine auf diesem Foto erkannte, benannte Person samt dem Gesichts-Crop
/// AUS DIESEM FOTO (nicht dem globalen Profilbild der Person) – für die
/// Avatar-Reihe in der "Personen"-Sektion.
class _AssetFace {
  final PersonData person;
  final String? cropRelativePath;

  /// Die Gesichter dieser Person im Foto, die die Wiedererkennung ohne
  /// Rückfrage zugeordnet hat (PER-074) – leer, wenn keins.
  final List<String> automatisch;
  const _AssetFace(this.person, this.cropRelativePath, this.automatisch);
}

class _AssetInfoSheetState extends State<AssetInfoSheet> {
  late AssetData _asset = widget.asset;
  late final TextEditingController _descriptionController =
      TextEditingController(text: widget.asset.description ?? '');
  late final FocusNode _descriptionFocusNode = FocusNode()
    ..addListener(_onDescriptionFocusChange);
  final TextEditingController _tagController = TextEditingController();
  List<TagData> _tags = [];

  /// Eigene Schlagwörter ähnlicher Fotos (#601).
  List<Schlagwortvorschlag> _tagVorschlaege = const [];
  List<_AssetFace> _peopleFaces = [];

  /// Benannte Tiere auf dem Foto (#542).
  List<TierData> _tiere = [];

  /// Was der Dateiname als Datum nennt, wenn es gelten sollte (#203).
  Datumsvorschlag? _datumsvorschlag;

  /// Welche Fassung der KI-Bildunterschrift gerade bearbeitet wird.
  ///
  /// Anfangs die, die auch angezeigt würde: bei deutscher Oberfläche die
  /// deutsche, sofern es sie gibt. Umschalten geht über die zwei Knöpfe
  /// neben der Beschriftung – nur so kommt man an das englische Original
  /// heran, wenn eine Übersetzung vorliegt (und umgekehrt an eine deutsche
  /// Fassung, die es noch gar nicht gibt).
  bool? _kiDeutsch;

  late final TextEditingController _ortController = TextEditingController();
  bool _ortSucheLaeuft = false;

  /// Die Vorschläge unter dem Suchfeld – höchstens sechs.
  List<OrtsTreffer> _ortVorschlaege = const [];
  late final TextEditingController _kiController = TextEditingController();
  late final FocusNode _kiFocusNode = FocusNode()
    ..addListener(_onKiFocusChange);

  /// Die Fassungen eines Formatstapels (#374): Welche Formate darin liegen,
  /// sah man bisher nirgends, und an ein bestimmtes kam man nur über das
  /// Auflösen.
  List<AssetData> _formate = const [];

  /// Eine Aufnahme aus dem gesperrten Ordner: Das Blatt zeigt sie nur
  /// (#492). Jede Eingabe landete sonst im Klartext in der Datenbank, und
  /// beim Herausnehmen überschrieb das verschlüsselte Paket sie wieder.
  /// Wer etwas ändern will, nimmt das Foto zuerst aus dem Ordner.
  bool get _nurLesen => widget.asset.isLocked;

  @override
  void initState() {
    super.initState();
    if (_nurLesen) {
      _ladeTresorangaben();
      return;
    }
    _loadTags();
    _loadPeople();
    _ladeDatumsvorschlag();
    _ladeFormate();
  }

  /// Die echten Angaben aus dem verschlüsselten Paket, nur im Speicher
  /// (siehe [LibraryState.angabenImTresor]). Ohne Paket, also ohne Schutz
  /// der Angaben gesperrt, stehen sie wie sonst in der Datenbank.
  Future<void> _ladeTresorangaben() async {
    final angaben = await context.read<LibraryState>().angabenImTresor(
      widget.asset,
    );
    if (!mounted) return;
    if (angaben == null) {
      await _loadTags();
      return;
    }
    setState(() {
      _asset = angaben.asset;
      _tags = angaben.schlagwoerter;
    });
  }

  /// Eine neue Fassung von aussen – etwa Bewertung oder Farbmarke, per
  /// Taste in der Einzelansicht gesetzt. Ohne das blieb die offene Leiste
  /// bei der Fassung, mit der sie aufgegangen war: In der Datenbank stand
  /// „4 Sterne“, hier weiter keiner.
  @override
  void didUpdateWidget(covariant AssetInfoSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Im Vollbild über das Gesichtsmenü benannt, gelöst oder gelöscht:
    // Die Personenzeile zöge sonst nicht nach (#495).
    if (widget.gesichterStand != oldWidget.gesichterStand && !_nurLesen) {
      unawaited(_loadPeople());
    }
    if (identical(widget.asset, oldWidget.asset) || widget.asset == _asset) {
      return;
    }
    // Die Zeile eines gesperrten Fotos ist neutral; gezeigt wird das Paket.
    if (_nurLesen) {
      _ladeTresorangaben();
      return;
    }
    _asset = widget.asset;
    // Was gerade geschrieben wird, bleibt; sonst zieht das Feld nach.
    final beschreibung = _asset.description ?? '';
    if (!_descriptionFocusNode.hasFocus &&
        _descriptionController.text != beschreibung) {
      _descriptionController.text = beschreibung;
    }
  }

  Future<void> _ladeFormate() async {
    final stapel = _asset.stackId;
    var formate = const <AssetData>[];
    if (_asset.isStackCover && istFormatstapel(stapel)) {
      formate = [
        for (final a in await widget.db.assetsInStack(stapel!))
          if (!a.isTrashed && !a.isLocked) a,
      ]..sort(vergleicheFassungen);
    }
    if (mounted && (formate.isNotEmpty || _formate.isNotEmpty)) {
      setState(() => _formate = formate);
    }
  }

  /// Exportiert das Original einer Fassung, etwa nur das RAW.
  Future<void> _exportiereFassung(AssetData fassung) async {
    final t = AppTexte.of(context);
    final library = context.read<LibraryState>();
    final ziel = await FilePicker.getDirectoryPath(
      dialogTitle: t.viewerExportZielordner,
    );
    if (ziel == null || !mounted) return;
    try {
      final datei = await ExportService(
        widget.paths,
        library: library,
      ).exportAsset(fassung, ziel);
      if (mounted) melde.erfolg(t.viewerExportiert(datei));
    } on OrtNichtEntfernbar {
      if (mounted) melde.warnung(t.privatzoneAusgelassen(1));
    } catch (e) {
      if (mounted) melde.fehler(t.viewerExportFehlgeschlagen('$e'));
    }
  }

  /// Nur wenn der Name überhaupt ein anderes Datum nennt, wird geprüft –
  /// nach denselben Regeln wie unter „Aufnahmedaten aus dem Dateinamen“.
  Future<void> _ladeDatumsvorschlag() async {
    final name = namensdatumAus(_asset.originalFileName);
    Datumsvorschlag? v;
    if (name != null && !name.passtZu(_asset.fileCreatedAt)) {
      try {
        v = (await context.read<LibraryState>().pruefeAufnahmedaten(
          nur: _asset.id,
        )).firstOrNull;
      } catch (e) {
        debugPrint('Aufnahmedatum nicht geprüft: $e');
      }
    }
    if (mounted && v?.id != _datumsvorschlag?.id) {
      setState(() => _datumsvorschlag = v);
    }
  }

  Future<void> _datumsvorschlagUebernehmen() async {
    final v = _datumsvorschlag;
    if (v == null) return;
    // Über die Bibliothek: Sie legt die Datei auch in den Monatsordner des
    // neuen Datums (IMP-119).
    await context.read<LibraryState>().uebernimmAufnahmedaten([v.alsEintrag]);
    if (!mounted) return;
    setState(() => _datumsvorschlag = null);
    await _refresh();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _descriptionFocusNode.dispose();
    _kiController.dispose();
    _kiFocusNode.dispose();
    _tagController.dispose();
    _ortController.dispose();
    super.dispose();
  }

  /// Die Sprache, die beim Öffnen gezeigt wird – siehe [_kiDeutsch].
  bool _kiSpracheVorgabe(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'de' &&
      (_asset.aiCaptionDe ?? '').trim().isNotEmpty;

  String _kiText(bool deutsch) =>
      ((deutsch ? _asset.aiCaptionDe : _asset.aiCaption) ?? '').trim();

  void _onKiFocusChange() {
    if (!_kiFocusNode.hasFocus) _saveKiBeschreibung();
  }

  Future<void> _saveKiBeschreibung() async {
    final deutsch = _kiDeutsch;
    if (deutsch == null || _nurLesen) return;
    final neu = _kiController.text.trim();
    if (neu == _kiText(deutsch)) return;
    await widget.db.fuehreAus(
      BildbeschreibungSetzen(_asset.id, neu, deutsch: deutsch),
    );
    await _refresh();
  }

  /// Übernimmt die KI-Beschreibung in der Sprache der Oberfläche als eigene
  /// Beschreibung und setzt den Cursor dorthin, zum Anpassen (#541).
  ///
  /// Nur die eigene Beschreibung geht in XMP, Export, Fotobuch und
  /// Sicherung; die der KI liess sich bis hierher ändern, kam aber nie
  /// dorthin. Steht schon eine eigene da, wird vorher gefragt.
  Future<void> _kiAlsBeschreibung() async {
    await _saveKiBeschreibung();
    if (!mounted || _nurLesen) return;
    final t = AppTexte.of(context);
    final text = kiBeschreibungIn(
      _asset,
      deutsch: Localizations.localeOf(context).languageCode == 'de',
    );
    if (text == null) return;
    final bisher = _descriptionController.text.trim();
    if (bisher.isNotEmpty && bisher != text) {
      final ersetzen = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t.infoKiErsetzenTitel),
          content: Text(t.infoKiErsetzenText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.allgAbbrechen),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.infoKiErsetzen),
            ),
          ],
        ),
      );
      if (ersetzen != true || !mounted) return;
    }
    _descriptionController.text = text;
    await widget.db.fuehreAus(BeschreibungSetzen([_asset.id], text));
    await _refresh();
    if (!mounted) return;
    _descriptionFocusNode.requestFocus();
    _descriptionController.selection = TextSelection.collapsed(
      offset: _descriptionController.text.length,
    );
  }

  /// Wechselt zwischen deutscher und englischer Fassung. Speichert vorher,
  /// damit ein Umschalten nicht wie ein Verwerfen wirkt.
  Future<void> _kiSpracheWechseln(bool deutsch) async {
    if (_kiDeutsch == deutsch) return;
    await _saveKiBeschreibung();
    if (!mounted) return;
    setState(() {
      _kiDeutsch = deutsch;
      _kiController.text = _kiText(deutsch);
    });
  }

  Future<void> _refresh() async {
    final updated = await widget.db.assetById(_asset.id);
    if (updated == null || !mounted) return;
    setState(() => _asset = updated);
    widget.onUpdated(updated);
    await _ladeFormate();
  }

  /// Tags getrennt von [_refresh] geladen, da [AppDatabase.tagsForAsset]
  /// (anders als die restlichen Felder hier) über eine eigene Join-Abfrage
  /// läuft statt Teil der Assets-Zeile zu sein.
  Future<void> _loadTags() async {
    final tags = await widget.db.tagsForAsset(_asset.id);
    if (mounted) setState(() => _tags = tags);
    if (_nurLesen) return;
    // Danach und getrennt: Die Vorschläge brauchen die Bildvektoren, und
    // die Schlagwörter sollen nicht auf sie warten (#601).
    final id = _asset.id;
    final vorschlaege = await schlagwortvorschlaegeFuer(widget.db, id);
    if (mounted && _asset.id == id) {
      setState(() => _tagVorschlaege = vorschlaege);
    }
  }

  Future<void> _loadPeople() async {
    final faces = await widget.db.facesForAsset(_asset.id);
    final people = await widget.db.peopleForAsset(_asset.id);
    final tiere = await widget.db.tiereAufAufnahme(_asset.id);
    final peopleById = {for (final p in people) p.id: p};
    final items = <_AssetFace>[];
    final seen = <String>{};
    final automatisch = <String, List<String>>{};
    for (final face in faces) {
      if (automatischZugeordnet(face)) {
        (automatisch[face.personId!] ??= <String>[]).add(face.id);
      }
    }
    for (final face in faces) {
      final personId = face.personId;
      if (personId == null) continue;
      final person = peopleById[personId];
      if (person == null || !seen.add(personId)) continue;
      items.add(
        _AssetFace(
          person,
          face.cropRelativePath,
          automatisch[personId] ?? const [],
        ),
      );
    }
    if (mounted) {
      setState(() {
        _peopleFaces = items;
        _tiere = tiere;
      });
    }
  }

  Future<void> _addTag() async {
    final name = _tagController.text.trim();
    if (name.isEmpty) return;
    await widget.db.fuehreAus(SchlagwortAnheften([_asset.id], name));
    _tagController.clear();
    await _loadTags();
  }

  /// Benennt [tag] um – an allen Fotos zugleich (#273). Einen schon
  /// vergebenen Namen lehnt die Bibliothek ab.
  Future<void> _renameTag(TagData tag) async {
    final t = AppTexte.of(context);
    final name = await frageNamen(
      context,
      titel: t.infoTagUmbenennen,
      feldbeschriftung: t.infoTagUmbenennenFeld,
      vorgabe: tag.name,
    );
    if (name == null || name == tag.name || !mounted) return;
    try {
      await widget.db.fuehreAus(SchlagwortUmbenennen(tag.id, name));
    } on StateError catch (e) {
      if (e.message != 'pv_schlagwort_vorhanden') rethrow;
      melde.warnung(t.infoTagVorhanden(name));
      return;
    }
    await _loadTags();
  }

  Future<void> _removeTag(TagData tag) async {
    await widget.db.fuehreAus(SchlagwortLoesen(_asset.id, tag.id));
    await _loadTags();
  }

  /// Ordnet das erste noch unbenannte Gesicht dieses Fotos einer (neuen oder
  /// bestehenden) Person zu. Bei mehreren unbenannten Gesichtern auf
  /// demselben Foto (mehrere Personen) lässt sich die Zuordnung durch
  /// erneutes Antippen von "+" fortsetzen.
  Future<void> _addPerson() async {
    // Vor dem ersten `await` geholt: Danach ist der Kontext nicht mehr
    // sicher da, und die Analyse mahnt das zu Recht an.
    final bibliothek = context.read<LibraryState>();
    final faces = await widget.db.facesForAsset(_asset.id);
    final unassigned = faces
        .where((f) => f.personId == null && !f.isIgnored)
        .toList();
    if (unassigned.isEmpty) {
      if (mounted) {
        melde.hinweis(AppTexte.of(context).infoKeineUnbenannten);
      }
      return;
    }
    final people = await widget.db.select(widget.db.people).get();
    final vorschlag = await bibliothek.personenvorschlag(
      unassigned.first.embedding,
      gesichtId: unassigned.first.id,
    );
    if (!mounted) return;
    final choice = await showPersonPickerDialog(
      context,
      people,
      paths: widget.paths,
      suggestedPerson: vorschlag,
      title: AppTexte.of(context).personZuordnenTitel,
    );
    if (choice == null) return;

    String personId;
    if (choice.newName != null) {
      personId = const Uuid().v4();
      await widget.db.fuehreAus(PersonAnlegen(personId, choice.newName!));
    } else {
      personId = choice.existingPersonId!;
    }
    await widget.db.fuehreAus(
      GesichterZuordnen([unassigned.first.id], personId),
    );
    await _loadPeople();
  }

  void _onDescriptionFocusChange() {
    if (!_descriptionFocusNode.hasFocus) _saveDescription();
  }

  Future<void> _saveDescription() async {
    if (_nurLesen ||
        _descriptionController.text.trim() == (_asset.description ?? '')) {
      return;
    }
    await widget.db.fuehreAus(
      BeschreibungSetzen([_asset.id], _descriptionController.text.trim()),
    );
    await _refresh();
  }

  Future<void> _setRating(int rating) async {
    await widget.db.fuehreAus(BewertungSetzen([_asset.id], rating));
    await _refresh();
  }

  Future<void> _setColorLabel(String? colorLabel) async {
    await widget.db.fuehreAus(FarbmarkeSetzen([_asset.id], colorLabel));
    await _refresh();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _asset.fileCreatedAt,
      // Auch gescannte Abzüge von früher (#407).
      firstDate: ersteWahl(fruehesteAufnahme, _asset.fileCreatedAt),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_asset.fileCreatedAt),
    );
    if (!mounted) return;
    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? _asset.fileCreatedAt.hour,
      time?.minute ?? _asset.fileCreatedAt.minute,
    );
    // Über LibraryState, damit die Datei in den Ordner des neuen Monats
    // mitgeht (siehe [LibraryState.setzeAufnahmedatumVonHand]).
    await context.read<LibraryState>().setzeAufnahmedatumVonHand([
      _asset.id,
    ], combined);
    await _refresh();
  }

  Future<void> _setLocation(double latitude, double longitude) async {
    // Über den Bibliothekszustand: Der trägt die Ortsnamen gleich nach.
    // Die Datenbankschicht allein leert sie nur (siehe
    // [AppDatabase.setLocation]), und bis zur nächsten Hintergrundaufgabe
    // stünde hier gar kein Ort mehr.
    await context.read<LibraryState>().setzeOrtVonHand(
      [_asset.id],
      latitude,
      longitude,
    );
    await _refresh();
  }

  /// Setzt den Ort über seinen **Namen** statt über einen Klick auf die
  /// Karte.
  ///
  /// Für alles, was kein GPS mitbrachte – eingescannte Bilder, Fotos aus
  /// einer Kamera ohne Empfänger, Aufnahmen fremder Leute. Die Karte
  /// konnte das schon, aber nur, wenn man weiss, wo der Ort liegt; „Goslar"
  /// weiss man, 51,9° N / 10,4° O nicht.
  ///
  /// **Die Auswahl ist eine Vermutung, und die Meldung sagt das.** Gibt es
  /// den Namen mehrfach – „Springfield" über zwanzig Mal –, nennt die
  /// Antwort die Zahl der übrigen. Gewählt wird der nächstgelegene zum
  /// bisherigen Ort des Fotos, sonst der grösste; entscheidet
  /// [ReverseGeocoder.sucheOrt].
  /// Bei jedem Tastendruck: Vorschläge nachführen.
  ///
  /// Ohne Verzögerung und ohne Nebenläufigkeit – die Suche läuft auf
  /// einer Liste, die ohnehin im Speicher liegt, und braucht dafür
  /// Bruchteile einer Millisekunde. Ein Debounce wäre hier eine Lösung
  /// für ein Problem, das es nicht gibt.
  void _ortEingabe(String eingabe) {
    final geo = context.read<LibraryState>().geocoder;
    final text = eingabe.trim();
    if (geo == null || text.length < 2) {
      if (_ortVorschlaege.isNotEmpty) {
        setState(() => _ortVorschlaege = const []);
      }
      return;
    }
    final treffer = geo.vorschlaege(
      text,
      naheBreite: _asset.latitude,
      naheLaenge: _asset.longitude,
    );
    setState(() => _ortVorschlaege = treffer);
  }

  /// Ein Vorschlag wurde angetippt.
  Future<void> _ortUebernehmen(OrtsTreffer treffer) async {
    await _setLocation(treffer.breite, treffer.laenge);
    if (!mounted) return;
    _ortController.clear();
    setState(() => _ortVorschlaege = const []);
    melde.erfolg(
      AppTexte.of(context).infoOrtGesetzt(
        treffer.herkunft.isEmpty
            ? treffer.name
            : '${treffer.name}, ${treffer.herkunft}',
      ),
    );
  }

  Future<void> _sucheOrt() async {
    final eingabe = _ortController.text.trim();
    if (eingabe.isEmpty || _ortSucheLaeuft) return;
    final t = AppTexte.of(context);
    final geo = context.read<LibraryState>().geocoder;
    if (geo == null) {
      melde.warnung(t.infoOrtKeinVerzeichnis);
      return;
    }
    setState(() => _ortSucheLaeuft = true);
    try {
      final treffer = geo.sucheOrt(
        eingabe,
        naheBreite: _asset.latitude,
        naheLaenge: _asset.longitude,
      );
      if (treffer == null) {
        melde.warnung(t.infoOrtNichtGefunden(eingabe));
        return;
      }
      await _setLocation(treffer.breite, treffer.laenge);
      if (!mounted) return;
      _ortController.clear();
      setState(() => _ortVorschlaege = const []);
      final bezeichnung = treffer.land == null
          ? treffer.name
          : '${treffer.name}, ${treffer.land}';
      melde.erfolg(
        treffer.weitere == 0
            ? t.infoOrtGesetzt(bezeichnung)
            : t.infoOrtGesetztMehrdeutig(bezeichnung, treffer.weitere),
      );
    } finally {
      if (mounted) setState(() => _ortSucheLaeuft = false);
    }
  }

  Future<void> _clearLocation() async {
    await context.read<LibraryState>().setzeOrtVonHand([_asset.id], null, null);
    await _refresh();
  }

  /// Was an dieser Aufnahme bearbeitet ist, als Aufzaehlung.
  String _bearbeitungstext(AppTexte t) => [
    for (final art in bearbeitungsarten(_asset))
      switch (art) {
        Bearbeitungsart.entwickelt => t.infoBearbeitetEntwickelt,
        Bearbeitungsart.restauriert => t.infoBearbeitetRestauriert,
        Bearbeitungsart.zugeschnitten => t.infoBearbeitetZugeschnitten,
      },
  ].join(', ');

  /// Nimmt jede Bearbeitung dieser Aufnahme zurueck – siehe
  /// [originalWiederherstellen].
  ///
  /// Mit Rueckfrage: Die abgeleiteten Dateien verschwinden dabei von der
  /// Platte, und wer eine halbe Stunde an den Reglern gesessen hat, soll
  /// das nicht durch einen verrutschten Klick verlieren.
  Future<void> _originalWiederherstellen() async {
    final t = AppTexte.of(context);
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
      asset: _asset,
    );
    if (!mounted) return;
    melde.erfolg(t.infoOriginalHergestellt);
    await _refresh();
  }

  /// Löst eine Serien- oder Varianten-Gruppierung wieder auf – nur
  /// vom Titelbild aus erreichbar, da nur dessen Info-Panel überhaupt
  /// sichtbar ist (die übrigen Mitglieder sind aus der Rasteransicht
  /// ausgeblendet).
  Future<void> _unstack() async {
    final stackId = _asset.stackId;
    if (stackId == null) return;
    await widget.db.fuehreAus(
      istVariantenstapel(stackId)
          ? VariantenAufloesen(stackId)
          : SerieAufloesen(stackId),
    );
    await _refresh();
  }

  /// Öffnet den Serienvergleich für den Stapel dieses Titelbildes.
  Future<void> _serieVergleichen() async {
    final stackId = _asset.stackId;
    if (stackId == null) return;
    final library = context.read<LibraryState>();
    final serie = await widget.db.assetsInStack(stackId);
    if (!mounted) return;
    if (serie.length < 2) {
      melde.hinweis(AppTexte.of(context).serienvergleichZuKurz);
      return;
    }
    serie.sort((a, b) => a.fileCreatedAt.compareTo(b.fileCreatedAt));
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => SerienvergleichScreen(
          library: library,
          serie: serie,
          varianten: istVariantenstapel(stackId),
        ),
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatDuration(double seconds) {
    final total = seconds.round();
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _fileDetailsSubtitle(AssetData asset) {
    final parts = <String>[];
    if (asset.type == 'IMAGE' &&
        asset.widthPx != null &&
        asset.heightPx != null) {
      final megapixels = asset.widthPx! * asset.heightPx! / 1000000;
      if (megapixels >= 0.1) {
        parts.add('${megapixels.toStringAsFixed(megapixels < 10 ? 1 : 0)} MP');
      }
      parts.add('${asset.widthPx} × ${asset.heightPx}');
    }
    if (asset.type == 'VIDEO' && asset.durationSeconds != null) {
      parts.add(_formatDuration(asset.durationSeconds!));
    }
    parts.add(_formatFileSize(asset.fileSizeBytes));
    // Das Formatkürzel (HEIC, DNG, JPG) gehört zu den Angaben, nach denen
    // man in dieser Ansicht sucht – bisher stand es nur als kleines
    // Abzeichen an der Kachel in der Übersicht.
    final format = assetFormatLabel(asset);
    if (format.isNotEmpty) parts.add(format);
    return parts.join('   ');
  }

  @override
  Widget build(BuildContext context) {
    final asset = _asset;
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;

    // Kamera und Aufnahmewerte, aufgeteilt wie in den Informationen von
    // macOS Fotos: oben das Gerät, darunter das Objektiv, darunter die
    // Werte-Zeile. Vorher standen Zeit/ISO in der einen und
    // Blende/Brennweite in einer zweiten Zeile mit eigenem Symbol – wer die
    // Aufnahme beurteilen wollte, musste sie aus zwei Zeilen
    // zusammensuchen, und die Belichtungskorrektur fehlte ganz.
    final kameraTitel = cameraLabel(asset);
    // Nur der Objektivname, ohne die Brennweite noch einmal daneben: An
    // einer echten iPhone-Aufnahme geprüft steht sie im Namen bereits drin
    // („iPhone 13 Pro back triple camera 5.7mm f/1.5"), und in der
    // Werte-Zeile darunter ohnehin.
    final objektiv = asset.lensModel != kameraTitel ? asset.lensModel : null;
    final werte = aufnahmewerte(asset);

    final hasLocation = asset.latitude != null && asset.longitude != null;
    final sprache = Localizations.localeOf(context).toString();

    // Welche Fassung der KI-Bildunterschrift bearbeitet wird.
    //
    // Das Beschreibungsmodell liefert ausschliesslich Englisch; die deutsche
    // Fassung steht in einer eigenen Spalte, sobald sie übersetzt wurde
    // (siehe LibraryState.uebersetzeBildbeschreibungen).
    //
    // Die Vorgabe wird beim ersten Aufbau festgehalten und danach nur noch
    // von den Umschaltknöpfen geändert – sonst spränge das Feld beim
    // Speichern zurück, sobald jemand die deutsche Fassung leert.
    final kiDeutsch = _kiDeutsch ??= _kiSpracheVorgabe(context);
    final kiVorhanden =
        (asset.aiCaption ?? '').trim().isNotEmpty ||
        (asset.aiCaptionDe ?? '').trim().isNotEmpty;
    if (!_kiFocusNode.hasFocus && _kiController.text != _kiText(kiDeutsch)) {
      _kiController.text = _kiText(kiDeutsch);
    }
    // Der Ortsdatensatz kennt Länder nur englisch; die Region kommt
    // unverändert durch (siehe [landAnzeige]).
    final regionParts = [
      asset.locationState,
      landAnzeige(
        asset.locationCountry,
        Localizations.localeOf(context).languageCode,
      ),
    ].whereType<String>().where((s) => s.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: AppTexte.of(context).allgSchliessen,
                onPressed: widget.onClose,
              ),
              const SizedBox(width: 4),
              Text(
                AppTexte.of(context).infoTitel,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_nurLesen) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                AppTexte.of(context).infoGesperrtNurLesen,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                        if ((asset.description ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SelectableText(asset.description!.trim()),
                        ],
                      ] else
                        TextField(
                          contextMenuBuilder: einfuegbaresMenue,
                          controller: _descriptionController,
                          focusNode: _descriptionFocusNode,
                          maxLines: null,
                          decoration: InputDecoration(
                            hintText: AppTexte.of(
                              context,
                            ).infoBeschreibungHinzufuegen,
                            border: const UnderlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      if (kiVorhanden) ...[
                        const SizedBox(height: 12),
                        _KiBeschreibung(
                          controller: _kiController,
                          focusNode: _kiFocusNode,
                          deutsch: kiDeutsch,
                          vonHand: asset.aiCaptionEdited,
                          onSprache: _kiSpracheWechseln,
                          onAlsBeschreibung: _kiAlsBeschreibung,
                          nurLesen: _nurLesen,
                        ),
                        // Bei einem Video ruht die Beschreibung auf einem
                        // einzigen Standbild. Das gehört dazugesagt: Wer
                        // „drei Personen" liest, nimmt sonst an, der ganze
                        // Film sei beschrieben worden. Bildsuche,
                        // Schlagwörter und Gesichter sehen bei längeren
                        // Videos weitere Standbilder (Stufe Videobilder).
                        if (asset.type == 'VIDEO') ...[
                          const SizedBox(height: 6),
                          Text(
                            AppTexte.of(context).infoVideoStandbild,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ],
                      if ((asset.ocrText ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _ErkannterText(
                          text: asset.ocrText!.trim(),
                          stellen: textstellenAusJson(asset.ocrBoxen).length,
                        ),
                      ],
                      if ((asset.transkript ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _ErkannterText(
                          text: asset.transkript!.trim(),
                          stellen: 0,
                          gesprochen: true,
                        ),
                      ],
                      // Bei Fotos lässt sich eine Erinnerung einsprechen
                      // (#609); bei Videos ist es ihr eigener Ton.
                      if (asset.type != 'VIDEO' && !_nurLesen) ...[
                        const SizedBox(height: 4),
                        SprachnotizKnopf(asset: asset),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Semantics(
                            container: true,
                            label: AppTexte.of(context).infoBewertung,
                            child: StarRating(
                              value: _asset.rating,
                              onChanged: _nurLesen ? null : _setRating,
                            ),
                          ),
                          const Spacer(),
                          Semantics(
                            container: true,
                            label: AppTexte.of(context).suchoptFarbmarkierung,
                            child: ColorLabelPicker(
                              value: _asset.colorLabel,
                              onChanged: _nurLesen ? null : _setColorLabel,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Gesichter löscht das Sperren ohnehin (siehe
                      // AppDatabase.clearDerivedContentData).
                      if (!_nurLesen) ...[
                        Row(
                          children: [
                            Expanded(
                              child: _SectionLabel(
                                AppTexte.of(context).navPersonen,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              tooltip: AppTexte.of(context).personZuordnenTitel,
                              onPressed: _addPerson,
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 72,
                          child: _peopleFaces.isEmpty
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    AppTexte.of(context).infoNiemandZugeordnet,
                                    style: TextStyle(
                                      color: onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _peopleFaces.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, index) {
                                    final item = _peopleFaces[index];
                                    final kopf = GestureDetector(
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PersonDetailScreen(
                                            library: context
                                                .read<LibraryState>(),
                                            person: item.person,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Profilbild(
                                            datei: item.cropRelativePath == null
                                                ? null
                                                : widget.paths.absolute(
                                                    item.cropRelativePath!,
                                                  ),
                                            radius: 26,
                                            hintergrund: Colors.grey.shade800,
                                          ),
                                          const SizedBox(height: 4),
                                          SizedBox(
                                            width: 60,
                                            child: Text(
                                              item.person.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (item.automatisch.isEmpty) return kopf;
                                    // Neben dem Kopf im Stapel: Ein Tipp auf
                                    // das Zeichen bestätigt, einer auf den
                                    // Kopf öffnet weiter die Person.
                                    return Stack(
                                      children: [
                                        kopf,
                                        Positioned(
                                          top: 0,
                                          right: 0,
                                          child: AutomatischZugeordnetMarke(
                                            beiBestaetigen: () async {
                                              await bestaetigeZuordnung(
                                                context,
                                                widget.db,
                                                item.automatisch,
                                                item.person.id,
                                              );
                                              await _loadPeople();
                                            },
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                        ),
                        // Tiere (#542): nur wenn eines benannt ist. Ein Tipp
                        // sucht alle Fotos des Tiers; benannt wird im
                        // Reiter „Tiere“ unter Personen.
                        if (_tiere.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tier in _tiere)
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.pets_outlined,
                                    size: 16,
                                  ),
                                  label: Text(tier.name),
                                  tooltip: AppTexte.of(context).tiereTab,
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => SearchScreen(
                                        library: context.read<LibraryState>(),
                                        startFilter: SearchFilters(
                                          tierIds: [tier.id],
                                        ),
                                        titel: tier.name,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                      ],

                      _SectionLabel(AppTexte.of(context).infoDetails),
                      const SizedBox(height: 4),
                      // Die Uhrzeit weicht der Auskunft, wenn das Datum
                      // geraten ist: Sie wäre die genaueste Angabe im
                      // ganzen Blatt und zugleich die einzige, die sicher
                      // nicht stimmt. Bei 948 Aufnahmen dieser Bibliothek
                      // stünde dort „00:00:00" – eine Sekundenangabe, die
                      // aus dem Dateisystem stammt.
                      _IconDetailRow(
                        icon: asset.datumGeschaetzt
                            ? Icons.event_busy_outlined
                            : Icons.calendar_today_outlined,
                        title: asset.kalenderdatierung != null
                            ? datierungstext(asset.kalenderdatierung!, sprache)
                            : DateFormat.yMMMd(
                                sprache,
                              ).format(asset.fileCreatedAt),
                        // Die Zeitzone steht hinter der Uhrzeit, nicht
                        // statt ihrer: Der Zeitstempel ist und bleibt die
                        // ORTSZEIT der Kamera, und die ist die Zeit, an
                        // die man sich erinnert. Der Versatz sagt nur
                        // dazu, in welcher Zone sie galt - ob die
                        // Aufnahmen aus Mazar-e Sharif um 16 Uhr in
                        // Berlin oder um 18:30 vor Ort entstanden.
                        subtitle: asset.kalenderdatierung != null
                            ? [
                                    datierungsquelletext(
                                      AppTexte.of(context),
                                      asset.kalenderdatierung!.quelle,
                                    ),
                                    asset.datumHinweis,
                                  ]
                                  .whereType<String>()
                                  .where((s) => s.isNotEmpty)
                                  .join(' · ')
                            : asset.datumGeschaetzt
                            ? AppTexte.of(context).infoDatumGeschaetzt
                            : [
                                DateFormat.E(sprache)
                                    .addPattern(', ')
                                    .add_Hms()
                                    .format(asset.fileCreatedAt),
                                if (asset.zeitversatzMinuten case final v?)
                                  zeitversatzText(v),
                              ].join(' · '),
                        onEdit: _nurLesen ? null : _pickDate,
                      ),
                      if (!_nurLesen)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.date_range),
                            label: Text(AppTexte.of(context).datierungTitel),
                            onPressed: () async {
                              final d = await frageDatierung(context, _asset);
                              if (d == null || !mounted) return;
                              await widget.db.fuehreAus(
                                DatierungSetzen([_asset.id], d),
                              );
                              await _refresh();
                            },
                          ),
                        ),
                      if (_datumsvorschlag case final v?)
                        Padding(
                          padding: const EdgeInsets.only(left: 40),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.sm,
                            children: [
                              Text(
                                (v.quelle == Datumsquelle.dateiUndName
                                    ? AppTexte.of(context).infoDateiNennt
                                    : AppTexte.of(context).infoNameNennt)(
                                  vorschlagsdatumText(sprache, v),
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextButton(
                                onPressed: _datumsvorschlagUebernehmen,
                                child: Text(
                                  AppTexte.of(context).infoDatumUebernehmen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      _IconDetailRow(
                        icon: asset.type == 'VIDEO'
                            ? Icons.videocam_outlined
                            : Icons.image_outlined,
                        title: asset.originalFileName,
                        subtitle: _fileDetailsSubtitle(asset),
                      ),
                      // Der Weg zurueck. Nicht-destruktiv zu arbeiten
                      // heisst, dass es ihn gibt - nur stand er bisher
                      // allein in dem Werkzeug, das die Aenderung gemacht
                      // hat, und hiess dort "Zuruecksetzen". Wer eine
                      // Aufnahme vor sich hat, sieht hier, DASS sie
                      // bearbeitet ist, WAS an ihr bearbeitet ist und
                      // kommt mit einem Klick auf das Original zurueck.
                      if (bearbeitungsarten(_asset).isNotEmpty)
                        _IconDetailRow(
                          icon: Icons.auto_fix_high_outlined,
                          title: AppTexte.of(context).infoBearbeitet,
                          subtitle: AppTexte.of(context).infoOriginalUnberuehrt(
                            _bearbeitungstext(AppTexte.of(context)),
                          ),
                          onEdit: _nurLesen ? null : _originalWiederherstellen,
                          editIcon: Icons.restore,
                          editTooltip: AppTexte.of(
                            context,
                          ).infoOriginalHerstellen,
                        ),
                      if (kameraTitel != null || werte.isNotEmpty)
                        _Aufnahmeblock(
                          kamera: kameraTitel ?? asset.lensModel,
                          objektiv: objektiv,
                          werte: werte,
                        ),
                      // Urheber und Copyright (#542), nur zum Lesen: aus der
                      // Datei, ihrer Beilage oder der Vorlage beim Import.
                      if (asset.urheber ?? asset.rechte case final erste?)
                        _IconDetailRow(
                          icon: Icons.copyright_outlined,
                          title: erste,
                          subtitle: asset.urheber == null ? null : asset.rechte,
                        ),
                      // Aus einer Freigabe übernommen (#700).
                      if (Herkunft.aus(asset.herkunft) case final h?)
                        _IconDetailRow(
                          icon: Icons.library_add_check_outlined,
                          title: h.albumName == null
                              ? AppTexte.of(context).infoHerkunftPartner(h.name)
                              : AppTexte.of(
                                  context,
                                ).infoHerkunftAlbum(h.albumName!, h.name),
                          subtitle: AppTexte.of(context).infoHerkunftAm(
                            DateFormat.yMd(sprache).format(h.am.toLocal()),
                          ),
                        ),
                      // Ein geerbter Ort steht hier mit anderem Zeichen und
                      // sagt es in der Unterzeile: Er ist eine begruendete
                      // Vermutung aus den Nachbaraufnahmen, keine Messung.
                      // Die Region weicht dafuer – wer wissen will, wo das
                      // ungefaehr war, liest den Ortsnamen; wer wissen will,
                      // wie sicher das ist, braucht diesen Satz.
                      // Auch ein Name ohne Koordinaten, etwa ein angenommener
                      // Ortsvorschlag, den das Ortsverzeichnis nicht kennt
                      // (#484): Sonst sah man nicht, was übernommen wurde.
                      if (hasLocation || (asset.locationCity ?? '').isNotEmpty)
                        _IconDetailRow(
                          icon: asset.ortGeerbt
                              ? Icons.share_location_outlined
                              : Icons.location_on_outlined,
                          title:
                              asset.locationCity ??
                              AppTexte.of(context).infoStandortBekannt,
                          subtitle: !hasLocation
                              ? [
                                  ...regionParts,
                                  AppTexte.of(context).infoOrtOhneKoordinaten,
                                ].join(' · ')
                              : asset.ortGeerbt
                              ? AppTexte.of(context).infoOrtGeerbt
                              : asset.locationCity != null
                              ? (regionParts.isEmpty
                                    ? null
                                    : regionParts.join(', '))
                              : AppTexte.of(context).infoOrtNichtAufgeloest,
                          onEdit: _nurLesen ? null : _clearLocation,
                          editIcon: Icons.close,
                          editTooltip: AppTexte.of(context).infoOrtEntfernen,
                        ),
                      if (hasLocation)
                        EigeneOrteZeile(db: widget.db, asset: asset),
                      if (hasLocation)
                        WanderpunktZeile(db: widget.db, asset: asset),
                      if (hasLocation)
                        DamalsZeile(
                          db: widget.db,
                          paths: widget.paths,
                          asset: asset,
                        ),
                      if (asset.isStackCover && asset.stackSize != null) ...[
                        _IconDetailRow(
                          icon: Icons.filter_none_outlined,
                          title: istVariantenstapel(asset.stackId)
                              ? AppTexte.of(
                                  context,
                                ).infoVarianten(asset.stackSize!)
                              : AppTexte.of(
                                  context,
                                ).infoSerie(asset.stackSize!),
                          subtitle: _formate.length > 1
                              ? AppTexte.of(context).infoFormate(
                                  _formate.map(assetFormatLabel).join(', '),
                                )
                              : AppTexte.of(context).infoNurTitelbild,
                          onEdit: _nurLesen ? null : _unstack,
                          editIcon: Icons.close,
                          editTooltip: istVariantenstapel(asset.stackId)
                              ? AppTexte.of(context).infoVariantenAufloesen
                              : AppTexte.of(context).infoSerieAufloesen,
                        ),
                        if (_formate.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(left: 40, top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final f in _formate)
                                  ActionChip(
                                    avatar: const Icon(
                                      Icons.download_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      '${assetFormatLabel(f)} · '
                                      '${_formatFileSize(f.fileSizeBytes)}',
                                    ),
                                    tooltip: AppTexte.of(context)
                                        .infoFassungExportieren(
                                          f.originalFileName,
                                        ),
                                    onPressed: () => _exportiereFassung(f),
                                  ),
                              ],
                            ),
                          ),
                        // Der zweite Weg in den Vergleich – der erste liegt
                        // beim Zusammenfassen. Danach kommt man dort nicht
                        // mehr hin, und genau dann will man ihn: Wer eine
                        // Serie gestapelt hat, sucht später das beste Bild
                        // darin.
                        if (!_nurLesen)
                          Padding(
                            padding: const EdgeInsets.only(left: 40, top: 4),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: _serieVergleichen,
                                icon: const Icon(
                                  Icons.compare_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  istVariantenstapel(asset.stackId)
                                      ? AppTexte.of(
                                          context,
                                        ).variantenvergleichOeffnen
                                      : AppTexte.of(
                                          context,
                                        ).serienvergleichOeffnen,
                                ),
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),

                      _SectionLabel(AppTexte.of(context).suchoptTagsTitel),
                      const SizedBox(height: 8),
                      if (_tags.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in _tags)
                                if (_nurLesen)
                                  Chip(label: Text(tag.name))
                                else
                                  InputChip(
                                    label: Text(tag.name),
                                    tooltip: AppTexte.of(
                                      context,
                                    ).infoTagUmbenennenHinweis,
                                    onPressed: () => _renameTag(tag),
                                    onDeleted: () => _removeTag(tag),
                                  ),
                            ],
                          ),
                        ),
                      if (!_nurLesen)
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                contextMenuBuilder: einfuegbaresMenue,
                                controller: _tagController,
                                decoration: InputDecoration(
                                  hintText: AppTexte.of(
                                    context,
                                  ).infoTagHinzufuegenPlatzhalter,
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                                onSubmitted: (_) => _addTag(),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              tooltip: AppTexte.of(context).auswTagHinzufuegen,
                              onPressed: _addTag,
                            ),
                          ],
                        ),
                      if (!_nurLesen && _tagVorschlaege.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          AppTexte.of(context).infoTagVorschlaege,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final v in _tagVorschlaege)
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 16),
                                label: Text(v.name),
                                tooltip: AppTexte.of(
                                  context,
                                ).infoTagVorschlagHinweis(v.nachbarn),
                                onPressed: () async {
                                  await widget.db.fuehreAus(
                                    SchlagwortAnheften([_asset.id], v.name),
                                  );
                                  await _loadTags();
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
                // Ohne Ortssuche und ohne Karte, wenn das Blatt nur zeigt:
                // Die Kacheln holt die Karte von einem fremden Dienst, und
                // welche sie holt, verriete, wo ein gesperrtes Foto
                // entstanden ist.
                if (!_nurLesen) ...[
                  // Über der Karte und nicht darunter: Wer den Ortsnamen
                  // kennt, soll ihn eintippen können, ohne erst zu suchen,
                  // wo auf der Karte er liegt.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            contextMenuBuilder: einfuegbaresMenue,
                            controller: _ortController,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: AppTexte.of(context).infoOrtSuchen,
                              hintText: AppTexte.of(
                                context,
                              ).infoOrtSuchenBeispiel,
                              prefixIcon: const Icon(
                                Icons.travel_explore,
                                size: 20,
                              ),
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: _ortEingabe,
                            onSubmitted: (_) => _sucheOrt(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        IconButton(
                          tooltip: AppTexte.of(context).infoOrtSuchen,
                          icon: _ortSucheLaeuft
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.search),
                          onPressed: _ortSucheLaeuft ? null : _sucheOrt,
                        ),
                      ],
                    ),
                  ),
                  // Die Vorschläge. **Der eigentliche Umbau**: Bis hierher
                  // entschied die Suche sofort und sagte erst hinterher,
                  // dass die Wahl eine Vermutung war („es gibt 23 weitere
                  // gleichen Namens"). Wer den Ort seines Fotos kennt, will
                  // ihn auswählen, nicht hinterher berichtigen.
                  if (_ortVorschlaege.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: Material(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final v in _ortVorschlaege)
                              ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                leading: const Icon(
                                  Icons.place_outlined,
                                  size: 18,
                                ),
                                title: Text(v.name),
                                subtitle: v.herkunft.isEmpty
                                    ? null
                                    : Text(v.herkunft),
                                // Die Einwohnerzahl beantwortet „welches
                                // Berlin?", ohne dass jemand die Landkarte
                                // im Kopf haben muss.
                                trailing: v.einwohner == 0
                                    ? null
                                    : Text(
                                        NumberFormat.compact(
                                          locale: Localizations.localeOf(
                                            context,
                                          ).toString(),
                                        ).format(v.einwohner),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                onTap: () => _ortUebernehmen(v),
                              ),
                          ],
                        ),
                      ),
                    ),
                  MiniLocationMap(
                    latitude: asset.latitude,
                    longitude: asset.longitude,
                    onLocationChanged: _setLocation,
                    height: 200,
                    borderRadius: BorderRadius.zero,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Eine Detailzeile im Google-Fotos-Stil: Icon links, Titel + optionaler
/// grauer Untertext in der Mitte, optionales Icon-Button-Symbol rechts
/// (z.B. Stift zum Bearbeiten oder "X" zum Entfernen).
class _IconDetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onEdit;
  final IconData editIcon;
  final String? editTooltip;

  const _IconDetailRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onEdit,
    this.editIcon = Icons.edit_outlined,
    this.editTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: onSurfaceVariant),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              icon: Icon(editIcon, size: 18),
              tooltip: editTooltip ?? AppTexte.of(context).allgBearbeiten,
              visualDensity: VisualDensity.compact,
              onPressed: onEdit,
            ),
        ],
      ),
    );
  }
}

/// Kamera, Objektiv und die Aufnahmewerte als ein Block – dieselbe
/// Gliederung wie in den Informationen von macOS Fotos.
///
/// Die Werte-Zeile bricht um, statt abgeschnitten zu werden: Das Bedienfeld
/// ist schmal, und fünf Werte nebeneinander passen darin nicht immer. Eine
/// abgeschnittene Verschlusszeit wäre schlimmer als eine zweite Zeile.
class _Aufnahmeblock extends StatelessWidget {
  final String? kamera;
  final String? objektiv;
  final List<String> werte;

  const _Aufnahmeblock({
    required this.kamera,
    required this.objektiv,
    required this.werte,
  });

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.camera_alt_outlined,
              size: 20,
              color: farben.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (kamera != null) Text(kamera!),
                if (objektiv != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    objektiv!,
                    style: TextStyle(
                      fontSize: 12,
                      color: farben.onSurfaceVariant,
                    ),
                  ),
                ],
                if (werte.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: farben.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        for (final wert in werte)
                          Text(
                            wert,
                            style: TextStyle(
                              fontSize: 12,
                              color: farben.onSurfaceVariant,
                              // Damit die Werte zweier Fotos untereinander
                              // fluchten, wenn man durch die Bibliothek geht.
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Die KI-Bildunterschrift – anders als früher nicht nur zu lesen.
///
/// Warum überhaupt bearbeitbar: Das Modell trifft den Inhalt oft, aber
/// nicht immer, und die Sätze sind durchsuchbar. Eine Zeile richtigzustellen
/// ist billiger, als ein ganzes Modell besser zu machen. Der Freitext
/// darüber bleibt davon getrennt – der gehört dem Nutzer, diese Zeile ist
/// eine korrigierte Maschinenausgabe.
///
/// Die beiden Sprachknöpfe stehen auch dann da, wenn es die andere Fassung
/// noch nicht gibt: Nur so lässt sich eine deutsche Bildunterschrift von
/// Hand anlegen, ohne erst das Übersetzungsmodell zu bemühen.
/// Der von der Texterkennung gelesene Text – markierbar und kopierbar.
///
/// Bis Schema 60 lag er ausschliesslich in der Datenbank und war
/// ausschliesslich durchsuchbar: 2406 von 7988 Aufnahmen dieser Bibliothek
/// trugen einen Text, den niemand lesen konnte. Das Anzeigen kostet nichts,
/// die Zeichenkette liegt längst da.
class _ErkannterText extends StatelessWidget {
  final String text;

  /// Wie viele Stellen im Bild dazu bekannt sind. Null heisst: Der Text
  /// stammt aus einem Lauf vor Schema 60 und hat noch keine Kästen – dann
  /// steht die Zeile nicht da, statt „0 Stellen" zu behaupten.
  final int stellen;

  /// Gesprochen statt geschrieben: das Transkript eines Videos (siehe
  /// WhisperService) – dieselbe Darstellung, nur mit anderem Titel.
  final bool gesprochen;

  const _ErkannterText({
    required this.text,
    required this.stellen,
    this.gesprochen = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              gesprochen ? Icons.record_voice_over_outlined : Icons.text_fields,
              size: 16,
              color: farben.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _SectionLabel(
                gesprochen ? t.infoGesprochen : t.infoErkannterText,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_all_outlined, size: 18),
              visualDensity: VisualDensity.compact,
              tooltip: t.infoTextKopieren,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                melde.erfolg(t.infoTextKopiert);
              },
            ),
          ],
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: farben.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          // Markierbar und nicht nur lesbar: Der halbe Nutzen einer
          // Texterkennung ist, eine Telefonnummer vom Schild abzunehmen,
          // ohne sie abzutippen.
          child: SelectableText(
            text,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (stellen > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t.infoTextStellen(stellen),
              style: TextStyle(fontSize: 11, color: farben.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _KiBeschreibung extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool deutsch;
  final bool vonHand;
  final void Function(bool deutsch) onSprache;

  /// Kopiert die Fassung in die eigene Beschreibung (#541).
  final VoidCallback onAlsBeschreibung;

  /// Nur zeigen, nicht bearbeiten (gesperrter Ordner, #492).
  final bool nurLesen;

  const _KiBeschreibung({
    required this.controller,
    required this.focusNode,
    required this.deutsch,
    required this.vonHand,
    required this.onSprache,
    required this.onAlsBeschreibung,
    this.nurLesen = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    // Ein Kasten mit Stift statt einer kursiven grauen Zeile über einem
    // Strich (#541): So sah das Feld aus wie ein Hinweis, und dass es sich
    // ändern lässt, fand nur, wer zufällig hineinklickte.
    final rahmen = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: farben.outlineVariant),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                vonHand ? t.infoKiBeschreibungVonHand : t.infoKiBeschreibung,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: farben.onSurfaceVariant,
                ),
              ),
            ),
            for (final istDeutsch in [true, false])
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: _Sprachknopf(
                  beschriftung: istDeutsch ? t.infoSpracheDe : t.infoSpracheEn,
                  aktiv: deutsch == istDeutsch,
                  onTap: () => onSprache(istDeutsch),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          contextMenuBuilder: einfuegbaresMenue,
          controller: controller,
          focusNode: focusNode,
          readOnly: nurLesen,
          maxLines: null,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontStyle: FontStyle.italic,
            color: nurLesen ? farben.onSurfaceVariant : farben.onSurface,
          ),
          decoration: nurLesen
              ? const InputDecoration.collapsed(hintText: null)
              : InputDecoration(
                  hintText: deutsch
                      ? t.infoKiPlatzhalterDe
                      : t.infoKiPlatzhalterEn,
                  isDense: true,
                  filled: true,
                  fillColor: farben.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  border: rahmen,
                  enabledBorder: rahmen,
                  suffixIcon: Tooltip(
                    message: t.infoKiBearbeitbar,
                    child: Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: farben.onSurfaceVariant,
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
        ),
        if (vonHand) ...[
          const SizedBox(height: 4),
          Text(
            t.infoKiVonHandHinweis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: farben.onSurfaceVariant),
          ),
        ],
        if (!nurLesen)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Tooltip(
              message: t.infoKiAlsBeschreibungHinweis,
              child: TextButton.icon(
                onPressed: onAlsBeschreibung,
                icon: const Icon(Icons.subdirectory_arrow_left, size: 16),
                label: Text(t.infoKiAlsBeschreibung),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// „DE"/„EN" als kleiner, flacher Umschalter – ein SegmentedButton wäre für
/// zwei Kürzel neben einer Beschriftung deutlich zu wuchtig.
class _Sprachknopf extends StatelessWidget {
  final String beschriftung;
  final bool aktiv;
  final VoidCallback onTap;
  const _Sprachknopf({
    required this.beschriftung,
    required this.aktiv,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          beschriftung,
          style: TextStyle(
            fontSize: 11,
            fontWeight: aktiv ? FontWeight.w700 : FontWeight.w400,
            color: aktiv ? farben.primary : farben.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
