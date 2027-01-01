import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:kern/db/database.dart';
import 'package:kern/services/reverse_geocoder.dart';
import 'package:kern/services/asset_display_path.dart';
import 'package:kern/services/collage.dart';
import 'package:kern/services/zusammenfuegen/zusammenfuegen.dart' show Fuegeart;
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:kern/services/exif_camera.dart' show fruehesteAufnahme;
import '../l10n/app_localizations.dart';
import 'fotokalender_export.dart';
import 'gesichterwahl_dialog.dart';
import 'heikel_hinweis.dart';
import 'namens_dialog.dart' show MitTextsteuerung;
import '../screens/photo_compare_screen.dart';
import '../screens/export_presets_screen.dart';
import '../services/platform/speicherort.dart';
import '../services/export_service.dart';
import '../services/bilddekodierung.dart';
import '../services/native_image_converter.dart';
import '../services/contact_sheet_service.dart';
import '../services/secure_share_service.dart';
import 'pin_dialogs.dart';
import 'progress_dialog.dart';
import 'exportlauf_dialog.dart';
import '../services/exportlauf.dart' show Exportteil, unterordnerNamen;
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'fotobuch_export.dart';
import 'album_picker_dialog.dart';
import 'color_label_picker.dart';
import 'mini_location_map.dart';
import 'star_rating.dart';
import '../services/meldungsdienst.dart';
import '../services/angaben_uebertragen.dart';
import 'einfuegbares_menue.dart';

/// Schwebende Aktionsleiste am unteren Rand, sichtbar sobald in einem
/// Foto-Raster (Timeline, Jahresansicht, Suche, Album) mindestens ein Foto
/// per langem Druck ausgewählt wurde – analog zu Google Fotos/Apple Fotos.
/// Enthält nur die allgemeinen, überall gleichen Sammelaktionen; was
/// "Löschen" im jeweiligen Kontext genau bedeutet (einfaches Verschieben in
/// den Papierkorb vs. zusätzlich Entfernen aus einem Album), entscheidet der
/// Aufrufer über [onDelete] selbst.
class SelectionActionBar extends StatelessWidget {
  final int count;
  final VoidCallback onClear;
  final VoidCallback onFavorite;
  final VoidCallback onAddToAlbum;
  final VoidCallback onTag;
  final VoidCallback onSetRating;
  final VoidCallback onSetColorLabel;
  final VoidCallback onEditMetadata;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  /// Überträgt zuvor kopierte Entwicklungseinstellungen auf die Auswahl.
  /// Optional, weil der Knopf nur dort erscheinen soll, wo tatsächlich
  /// etwas in der Zwischenablage liegt – und weil die übrigen Ansichten,
  /// die diese Leiste benutzen, unverändert bleiben sollen.
  final VoidCallback? onPasteDevelop;

  /// Wendet eine benannte Entwicklungs-Vorgabe an. Anders als
  /// [onPasteDevelop] hängt der Knopf nicht davon ab, ob gerade etwas
  /// kopiert wurde – eine Vorgabe liegt in der Datenbank und ist immer da.
  final VoidCallback? onApplyPreset;

  /// Zwei Fotos nebeneinander stellen. Nur bei genau zwei ausgewählten
  /// gesetzt – bei drei wäre nicht zu erraten, welche zwei gemeint sind.
  final VoidCallback? onCompare;

  /// Fasst mindestens zwei ausgewählte Fassungen derselben Aufnahme unter
  /// einer frei gewählten Hauptversion zusammen.
  final VoidCallback? onCreateVariants;

  /// Zwei bis neun Fotos als Collage (#301) – siehe [collageAktion].
  final VoidCallback? onCollage;

  /// Zu HDR oder Panorama zusammenfügen (#498) – siehe
  /// `zusammenfuegenAktion`.
  final void Function(Fuegeart art)? onZusammenfuegen;

  /// Zurück in die Fotokammer (#337); nur mit einem Server.
  final VoidCallback? onFotokammer;

  /// Ins Archiv oder heraus (#304) – siehe [runBatchArchiv].
  final VoidCallback? onArchive;

  /// Angaben des einen ausgewählten Fotos in die Zwischenablage (#511).
  /// Nur bei genau einem Foto gesetzt.
  final VoidCallback? onAngabenKopieren;

  /// Kopierte Angaben auf die Auswahl übertragen (#511). Nur gesetzt,
  /// wenn etwas kopiert wurde.
  final VoidCallback? onAngabenUebertragen;

  const SelectionActionBar({
    super.key,
    required this.count,
    required this.onClear,
    required this.onFavorite,
    required this.onAddToAlbum,
    required this.onTag,
    required this.onSetRating,
    required this.onSetColorLabel,
    required this.onEditMetadata,
    required this.onExport,
    required this.onDelete,
    this.onCompare,
    this.onCreateVariants,
    this.onCollage,
    this.onZusammenfuegen,
    this.onFotokammer,
    this.onArchive,
    this.onPasteDevelop,
    this.onApplyPreset,
    this.onAngabenKopieren,
    this.onAngabenUebertragen,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Material(
        elevation: 8,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: t.auswAufheben,
                  onPressed: onClear,
                ),
                Text(t.auswAnzahl(count)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.favorite_border),
                  tooltip: t.auswFavorisieren,
                  onPressed: onFavorite,
                ),
                IconButton(
                  icon: const Icon(Icons.playlist_add),
                  tooltip: t.auswZuAlbum,
                  onPressed: onAddToAlbum,
                ),
                if (onArchive != null)
                  IconButton(
                    icon: const Icon(Icons.archive_outlined),
                    tooltip: t.auswArchiv,
                    onPressed: onArchive,
                  ),
                IconButton(
                  icon: const Icon(Icons.label_outline),
                  tooltip: t.auswTagHinzufuegen,
                  onPressed: onTag,
                ),
                IconButton(
                  icon: const Icon(Icons.star_outline),
                  tooltip: t.auswBewertungSetzen,
                  onPressed: onSetRating,
                ),
                IconButton(
                  icon: const Icon(Icons.circle_outlined),
                  tooltip: t.auswFarbeSetzen,
                  onPressed: onSetColorLabel,
                ),
                IconButton(
                  icon: const Icon(Icons.edit_note_outlined),
                  tooltip: t.auswMetadaten,
                  onPressed: onEditMetadata,
                ),
                if (onAngabenKopieren != null || onAngabenUebertragen != null)
                  PopupMenuButton<bool>(
                    icon: const Icon(Icons.content_paste_go_outlined),
                    tooltip: t.angabenMenue,
                    onSelected: (uebertragen) =>
                        (uebertragen ? onAngabenUebertragen : onAngabenKopieren)
                            ?.call(),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: false,
                        enabled: onAngabenKopieren != null,
                        child: Text(t.angabenKopieren),
                      ),
                      PopupMenuItem(
                        value: true,
                        enabled: onAngabenUebertragen != null,
                        child: Text(t.angabenEinfuegenMenue),
                      ),
                    ],
                  ),
                if (onPasteDevelop != null)
                  IconButton(
                    icon: const Icon(Icons.auto_fix_high_outlined),
                    tooltip: t.auswEntwicklungUebertragen,
                    onPressed: onPasteDevelop,
                  ),
                if (onApplyPreset != null)
                  IconButton(
                    icon: const Icon(Icons.bookmarks_outlined),
                    tooltip: t.auswVorgabeAnwenden,
                    onPressed: onApplyPreset,
                  ),
                if (onCompare != null)
                  IconButton(
                    icon: const Icon(Icons.compare_outlined),
                    tooltip: t.auswVergleichen,
                    onPressed: onCompare,
                  ),
                if (onCreateVariants != null)
                  IconButton(
                    icon: const Icon(Icons.photo_library_outlined),
                    tooltip: t.auswVariantenBilden,
                    onPressed: onCreateVariants,
                  ),
                if (onCollage != null)
                  IconButton(
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    tooltip: teilenTexte(context).collage,
                    onPressed: onCollage,
                  ),
                if (onZusammenfuegen case final zusammenfuegen?)
                  PopupMenuButton<Fuegeart>(
                    icon: const Icon(Icons.layers_outlined),
                    tooltip: t.zusfMenue,
                    onSelected: zusammenfuegen,
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: Fuegeart.hdr,
                        child: Text(AppTexte.of(context).zusfHdr),
                      ),
                      PopupMenuItem(
                        value: Fuegeart.panorama,
                        child: Text(AppTexte.of(context).zusfPanorama),
                      ),
                      PopupMenuItem(
                        value: Fuegeart.fokus,
                        child: Text(AppTexte.of(context).zusfFokus),
                      ),
                      PopupMenuItem(
                        value: Fuegeart.mittelwert,
                        child: Text(AppTexte.of(context).zusfMittelwert),
                      ),
                    ],
                  ),
                IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: t.auswExportieren,
                  onPressed: onExport,
                ),
                if (onFotokammer != null)
                  IconButton(
                    icon: const Icon(Icons.move_to_inbox_outlined),
                    tooltip: t.auswInDieKammer,
                    onPressed: onFotokammer,
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: t.allgLoeschen,
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Einfacher Ja/Nein-Bestätigungsdialog für Sammelaktionen, die sich nicht
/// (leicht) rückgängig machen lassen.
/// [vorschau] steht ueber dem Text, wenn es etwas zu sehen gibt.
///
/// Bei der Integritaetspruefung geht es um Dateien, die unwiderruflich
/// von der Platte verschwinden – und deren Pfad allein nicht verraet, was
/// darin steckt. Wer sehen kann, was er loescht, entscheidet anders.
/// [bestaetigen] beschriftet den Ja-Knopf. Ohne Angabe steht dort
/// „Löschen" – der Regelfall. Wo etwas anderes geschieht, muss dort
/// etwas anderes stehen: „Original wiederherstellen" mit einem Knopf
/// „Löschen" daneben liest sich, als werde das Original gelöscht.
/// Rückgängig machbare Gruppierungen und Ergänzungen verwenden mit
/// [destruktiv] false die normale Aktionsfarbe statt einer Löschwarnung.
Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String message, {
  Widget? vorschau,
  String? bestaetigen,
  bool destruktiv = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: vorschau == null
          ? Text(message)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [vorschau, const SizedBox(height: 16), Text(message)],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
        // Die Farbe des Themas für Fehler und nicht `Colors.red`: Weiss
        // auf `Colors.red` ergibt 3,68:1, wo Knopfschrift 4,5:1 braucht –
        // ausgerechnet an dem Knopf, bei dem man sicher sein muss, was
        // man drückt. `onError` auf `error` sind 6,46:1. Und beide Farben
        // gehören zusammen: Wer nur den Grund austauscht, lässt die
        // Schrift auf der Vorgabe stehen.
        FilledButton(
          style: destruktiv
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            bestaetigen ??
                (destruktiv
                    ? AppTexte.of(context).allgLoeschen
                    : AppTexte.of(context).allgUebernehmen),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Markiert alle übergebenen Fotos als Favorit. Bewusst kein Toggle – bei
/// gemischter Auswahl (manche schon favorisiert, manche nicht) wäre ein
/// Umschalten mehrdeutig; "als Favorit markieren" ist wie in Google Fotos
/// die einzige Sammelaktion.
/// Öffnet den Vergleich für genau zwei ausgewählte Fotos.
///
/// Als gemeinsame Funktion, weil vier Bildschirme dieselbe Auswahlleiste
/// benutzen (Zeitleiste, Album, Suche, Kalender) und der Weg dorthin
/// überall derselbe sein muss.
///
/// Gibt `null` zurück, wenn nicht genau zwei ausgewählt sind – der Knopf
/// wird dann gar nicht erst angeboten.
VoidCallback? vergleichsAktion(
  BuildContext context,
  LibraryState library,
  List<String> ausgewaehlt,
) {
  if (ausgewaehlt.length != 2) return null;
  return () async {
    final assets = await library.db.assetsByIds(ausgewaehlt);
    if (assets.length != 2 || !context.mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => PhotoCompareScreen(
          links: assets[0],
          rechts: assets[1],
          paths: library.paths,
        ),
      ),
    );
  };
}

/// Eine Collage aus der Auswahl (#301): nur für zwei bis neun Fotos. Am
/// Server zeichnet und speichert er sie; ohne Server rechnet der Rechner
/// selbst und liest sie ein. [danach] hebt etwa die Auswahl auf.
VoidCallback? collageAktion(
  BuildContext context,
  LibraryState library,
  List<String> ausgewaehlt, {
  VoidCallback? danach,
}) {
  if (ausgewaehlt.length < collageMindestens ||
      ausgewaehlt.length > collageHoechstens) {
    return null;
  }
  return () async {
    final bote = ScaffoldMessenger.of(context);
    final t = teilenTexte(context);
    final assets = [...await library.db.assetsByIds(ausgewaehlt)]
      ..sort((a, b) => a.fileCreatedAt.compareTo(b.fileCreatedAt));
    if (!context.mounted) return;
    if (assets.length != ausgewaehlt.length ||
        assets.any((a) => a.type != 'IMAGE')) {
      bote.showSnackBar(SnackBar(content: Text(t.collageZweiBisNeun)));
      return;
    }
    if (await oeffneCollageseite(context, library, assets)) {
      danach?.call();
      bote.showSnackBar(SnackBar(content: Text(t.collageGespeichert)));
    }
  };
}

/// Öffnet die Collage-Seite für [assets] und sagt, ob gespeichert wurde.
///
/// Verbunden zeichnet und speichert der Server, sonst rechnet der Rechner
/// selbst und liest die Collage ein. [anfang] gibt die erste Wahl vor –
/// die Jahrescollage „12 Monate“ (#687) beginnt mit den Monatsbesten, der
/// Vorlage [jahrescollageVorlageId] und ihrem Jahr; sie steht dann am
/// 31.12. ([jahrescollageZeit]) statt beim jüngsten Foto.
Future<bool> oeffneCollageseite(
  BuildContext context,
  LibraryState library,
  List<AssetData> assets, {
  Collagewahl? anfang,
}) async {
  final nachId = {for (final a in assets) a.id: a};
  final juengstes = assets
      .map((a) => a.fileCreatedAt)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  DateTime zeitVon(Collagewahl w) =>
      w.jahr == null ? juengstes : jahrescollageZeit(w.jahr!);
  final v = library.verbunden ? library.abgleich?.verbindung : null;
  final Collagezeichner zeichne;
  final Future<void> Function(Collagewahl) speichere;
  if (v != null) {
    zeichne = collageAmServer(v);
    speichere = (w) => collageAmServerSpeichern(v, w);
  } else {
    // Quellbilder je Kante nur einmal wandeln – die Vorschau zeichnet
    // bei jedem Regler neu.
    final vorrat = <String, Uint8List>{};
    Future<Collageauftrag> auftrag(
      Collagewahl w, {
      required bool vorschau,
    }) async {
      final teiler = vorschau ? 4 : 1;
      final probe = Collageauftrag(
        bilder: const [],
        vorlage: collagevorlage(w.ids.length, w.vorlage, format: w.format),
        breite: w.format.breite ~/ teiler,
        hoehe: w.format.hoehe ~/ teiler,
      );
      final kante = probe.kante;
      final bilder = <Uint8List>[];
      for (final id in w.ids) {
        final a = nachId[id]!;
        final schluessel = '$id@$kante';
        final b = vorrat[schluessel] ??=
            await NativeImageConverter.convertToJpegBytes(
              // Ein Feld kann grösser sein als ein Ansichtsbild (#333).
              library.paths.absolute(
                displayRelativePath(a, mitAnsichtsbild: false),
              ),
              maxDimension: kante,
              quality: 0.92,
            ) ??
            (throw StateError(a.originalFileName));
        bilder.add(b);
      }
      return Collageauftrag(
        bilder: bilder,
        vorlage: probe.vorlage,
        breite: probe.breite,
        hoehe: probe.hoehe,
        abstand: w.abstand,
        ecken: w.ecken,
        hintergrund: w.hintergrund,
        qualitaet: vorschau ? 80 : 92,
        zeit: zeitVon(w),
      );
    }

    zeichne = (w, {required vorschau}) async =>
        zeichneCollage(await auftrag(w, vorschau: vorschau));
    speichere = (w) async {
      final jpeg = await zeichneCollage(await auftrag(w, vorschau: false));
      await library.sichereNeuesFoto(jpeg, collageDateiname(zeitVon(w)));
    };
  }
  if (!context.mounted) return false;
  final gespeichert = await Navigator.of(context, rootNavigator: true)
      .push<bool>(
        MaterialPageRoute(
          builder: (_) => Collageseite(
            ids: [for (final a in assets) a.id],
            anfang: anfang,
            zeichne: zeichne,
            speichere: speichere,
            miniatur: (id) => switch (nachId[id]?.thumbnailRelativePath) {
              final String r => begrenztesBild(
                library.paths.absolute(r),
                kante: 160,
              ),
              null => null,
            },
          ),
        ),
      );
  return gespeichert ?? false;
}

/// Lässt aus einer Auswahl einen Variantenstapel entstehen. Bereits
/// gestapelte Aufnahmen werden abgewiesen: Ein Foto darf nicht zugleich
/// Mitglied einer Serie und einer Variantenfamilie sein.
Future<bool> runBatchCreateVariantsDialog(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  if (assetIds.length < 2) return false;
  final assets = await library.db.assetsByIds(assetIds);
  if (!context.mounted || assets.length < 2) return false;
  final t = AppTexte.of(context);
  if (assets.any((a) => a.stackId != null)) {
    melde.warnung(t.variantenSchonGestapelt);
    return false;
  }

  var hauptId = assets.first.id;
  final gewaehlt = await showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(t.variantenDialogTitel),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.variantenDialogText),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final asset in assets)
                      ListTile(
                        leading: Icon(
                          asset.id == hauptId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        title: Text(asset.originalFileName),
                        selected: asset.id == hauptId,
                        onTap: () => setDialogState(() => hauptId = asset.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, hauptId),
            child: Text(t.allgSpeichern),
          ),
        ],
      ),
    ),
  );
  if (gewaehlt == null || !context.mounted) return false;

  final variantenId = const Uuid().v4();
  final stackId = variantenstapelId(variantenId);
  await library.db.fuehreAus(VariantenBilden(variantenId, assetIds, gewaehlt));
  _rueckgaengigAnbieten(
    t,
    t.variantenGebildet(assetIds.length),
    () => library.db.fuehreAus(VariantenAufloesen(stackId)),
  );
  return true;
}

/// Bietet nach einer Stapelaktion an, sie zurückzunehmen.
///
/// **Je Foto, nicht ein gemeinsamer Wert.** Wer 200 Fotos markiert und
/// ihnen drei Sterne gibt, hatte vorher vielleicht dreissig mit fünf;
/// „Rückgängig“ muss diese dreissig wieder auf fünf setzen und nicht alle
/// 200 auf null. Deshalb merkt sich jede Aktion vorher den Zustand.
void _rueckgaengigAnbieten(
  AppTexte? t,
  String text,
  Future<void> Function() zurueck,
) {
  if (t == null) return;
  melde.erfolg(
    text,
    aktion: (beschriftung: t.allgRueckgaengig, beiDruck: () => zurueck()),
  );
}

/// Legt die Angaben eines Fotos in die Zwischenablage (#511).
Future<void> angabenKopieren(
  BuildContext context,
  LibraryState library,
  String assetId,
) async {
  final t = AppTexte.of(context);
  if (!await library.kopiereAngabenVon(assetId)) return;
  final datei = library.kopierteAngaben?.dateiname ?? '';
  melde.erfolg(t.angabenKopiert(datei));
}

/// Fragt, welche der kopierten Angaben auf [assetIds] übergehen, und
/// überträgt sie (#511). Liefert, ob übertragen wurde.
Future<bool> runAngabenUebertragen(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final angaben = library.kopierteAngaben;
  if (angaben == null || assetIds.isEmpty) return false;
  final auswahl = await showDialog<Set<Angabe>>(
    context: context,
    builder: (context) =>
        AngabenDialog(angaben: angaben, anzahl: assetIds.length),
  );
  if (auswahl == null || auswahl.isEmpty || !context.mounted) return false;
  final t = AppTexte.of(context);
  final zurueck = await uebertrageAngaben(library, angaben, assetIds, auswahl);
  _rueckgaengigAnbieten(t, t.angabenRueck(assetIds.length), zurueck);
  return true;
}

/// Die Angaben des kopierten Fotos mit je einem Häkchen. Was das Foto
/// nicht hat, steht ausgegraut da – so sieht man, warum es fehlt.
@visibleForTesting
class AngabenDialog extends StatefulWidget {
  const AngabenDialog({super.key, required this.angaben, required this.anzahl});

  final KopierteAngaben angaben;
  final int anzahl;

  @override
  State<AngabenDialog> createState() => _AngabenDialogState();
}

class _AngabenDialogState extends State<AngabenDialog> {
  late final Set<Angabe> _auswahl = widget.angaben.vorauswahl;

  String _wert(BuildContext context, Angabe angabe) {
    final t = AppTexte.of(context);
    final a = widget.angaben;
    final sprache = Localizations.localeOf(context).toString();
    return switch (angabe) {
      Angabe.bewertung => a.bewertung == 0 ? t.angabenKeine : '★' * a.bewertung,
      Angabe.farbe => a.farbe ?? t.angabenKeine,
      Angabe.favorit => a.favorit ? t.angabenJa : t.angabenNein,
      Angabe.schlagwoerter =>
        a.schlagwoerter.isEmpty ? t.angabenKeine : a.schlagwoerter.join(', '),
      Angabe.beschreibung => a.beschreibung ?? t.angabenKeine,
      Angabe.datum => DateFormat.yMd(sprache).add_Hm().format(a.zeitpunkt),
      Angabe.ort =>
        !a.hatOrt
            ? t.angabenKeine
            : [a.stadt, a.land].whereType<String>().join(', ').isNotEmpty
            ? [a.stadt, a.land].whereType<String>().join(', ')
            : '${a.breite!.toStringAsFixed(5)}, ${a.laenge!.toStringAsFixed(5)}',
    };
  }

  String _name(AppTexte t, Angabe angabe) => switch (angabe) {
    Angabe.bewertung => t.angabenBewertung,
    Angabe.farbe => t.angabenFarbe,
    Angabe.favorit => t.angabenFavorit,
    Angabe.schlagwoerter => t.angabenSchlagwoerter,
    Angabe.beschreibung => t.angabenBeschreibung,
    Angabe.datum => t.angabenDatum,
    Angabe.ort => t.angabenOrt,
  };

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final verfuegbar = widget.angaben.verfuegbar;
    return AlertDialog(
      title: Text(t.angabenTitel),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.angabenUntertitel(widget.angaben.dateiname, widget.anzahl),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final angabe in Angabe.values)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: _auswahl.contains(angabe),
                  onChanged: verfuegbar.contains(angabe)
                      ? (an) => setState(
                          () => an == true
                              ? _auswahl.add(angabe)
                              : _auswahl.remove(angabe),
                        )
                      : null,
                  title: Text(_name(t, angabe)),
                  subtitle: Text(
                    angabe == Angabe.datum
                        ? '${_wert(context, angabe)} – ${t.angabenDatumHinweis}'
                        : _wert(context, angabe),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: _auswahl.isEmpty
              ? null
              : () => Navigator.pop(context, Set.of(_auswahl)),
          child: Text(t.angabenUebertragen),
        ),
      ],
    );
  }
}

/// Legt die Auswahl ins Archiv – oder holt sie heraus, wenn schon alles
/// darin liegt (#304). Wie beim Favoriten entscheidet die Auswahl selbst.
Future<void> runBatchArchiv(
  LibraryState library,
  List<String> assetIds, {
  AppTexte? texte,
}) async {
  if (assetIds.isEmpty) return;
  final alle = (await library.db.assetsByIds(
    assetIds,
  )).every((a) => a.isArchived);
  await library.db.fuehreAus(ArchivSetzen(assetIds, !alle));
  _rueckgaengigAnbieten(
    texte,
    alle
        ? texte?.auswRueckAusArchiv(assetIds.length) ?? ''
        : texte?.auswRueckArchiviert(assetIds.length) ?? '',
    () => library.db.fuehreAus(ArchivSetzen(assetIds, alle)),
  );
}

Future<void> runBatchFavorite(
  LibraryState library,
  List<String> assetIds, {
  AppTexte? texte,
}) async {
  final vorher = await library.db.markierungen(assetIds);
  await library.db.fuehreAus(FavoritSetzen(assetIds, true));
  _rueckgaengigAnbieten(
    texte,
    texte?.auswRueckFavorit(assetIds.length) ?? '',
    () => library.db.fuehreAus(MarkierungenSetzen(vorher)),
  );
}

/// Zeigt eine Sternereihe zur Auswahl einer gemeinsamen Bewertung für alle
/// übergebenen Fotos ("Keine Bewertung" setzt explizit auf 0 zurück statt
/// den Dialog nur abzubrechen).
Future<void> runBatchSetRating(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final rating = await showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppTexte.of(context).auswBewertungTitel(assetIds.length)),
      content: StarRating(
        value: 0,
        size: 32,
        onChanged: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, 0),
          child: Text(AppTexte.of(context).auswKeineBewertung),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
      ],
    ),
  );
  if (rating == null || !context.mounted) return;
  final t = AppTexte.of(context);
  final vorher = await library.db.markierungen(assetIds);
  await library.db.fuehreAus(BewertungSetzen(assetIds, rating));
  _rueckgaengigAnbieten(
    t,
    t.auswRueckBewertung(assetIds.length),
    () => library.db.fuehreAus(MarkierungenSetzen(vorher)),
  );
}

/// Zeigt die Farbmarkierungs-Palette zur Auswahl einer gemeinsamen
/// Farbmarkierung für alle übergebenen Fotos. Der leere String dient als
/// Sentinel für "Keine Farbe" (die eigentliche Spalte ist `null`) – so lässt
/// sich der Abbrechen-Fall (`null` vom Dialog-Barrier) vom bewussten
/// Löschen der Markierung unterscheiden.
Future<void> runBatchSetColorLabel(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppTexte.of(context).auswFarbeTitel(assetIds.length)),
      content: ColorLabelPicker(
        value: null,
        size: 32,
        onChanged: (c) => Navigator.pop(context, c ?? ''),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, ''),
          child: Text(AppTexte.of(context).auswKeineFarbe),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
      ],
    ),
  );
  if (result == null || !context.mounted) return;
  final t = AppTexte.of(context);
  final vorher = await library.db.markierungen(assetIds);
  await library.db.fuehreAus(
    FarbmarkeSetzen(assetIds, result.isEmpty ? null : result),
  );
  _rueckgaengigAnbieten(
    t,
    t.auswRueckFarbe(assetIds.length),
    () => library.db.fuehreAus(MarkierungenSetzen(vorher)),
  );
}

/// Dialog mit drei optionalen Feldern (Beschreibung, Datum, Ort) – nur
/// tatsächlich ausgefüllte/geänderte Felder werden geschrieben, damit die
/// Sammelbearbeitung keine bestehenden Werte der einzelnen Fotos mit
/// Leerwerten überschreibt.
Future<void> runBatchEditMetadataDialog(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final result = await showDialog<_BatchMetadataResult>(
    context: context,
    builder: (context) => _BatchMetadataDialog(
      count: assetIds.length,
      geocoder: library.geocoder,
    ),
  );
  if (result == null) return;
  final t = context.mounted ? AppTexte.of(context) : null;
  // Für „Rückgängig“ je Foto, wie bei den übrigen Stapelaktionen (#511).
  // Bis dahin liessen sich Beschreibung, Datum und Ort einer Auswahl nicht
  // zurücknehmen – gerade ein falsch gesetzter Ort für 300 Fotos tut weh.
  final vorher = await library.db.assetsByIds(assetIds);
  final zurueck = <Future<void> Function()>[];
  if (result.description != null) {
    await library.db.fuehreAus(
      BeschreibungSetzen(assetIds, result.description!),
    );
    final nachText = <String, List<String>>{};
    for (final a in vorher) {
      (nachText[a.description ?? ''] ??= []).add(a.id);
    }
    zurueck.add(() async {
      for (final MapEntry(key: text, value: ids) in nachText.entries) {
        await library.db.fuehreAus(BeschreibungSetzen(ids, text));
      }
    });
  }
  if (result.date != null) {
    // Über LibraryState und nicht über die Datenbankschicht: Das Datum
    // bestimmt den Ablageort, und die Datei muss mit (siehe
    // [LibraryState.setzeAufnahmedatumVonHand]).
    await library.setzeAufnahmedatumVonHand(assetIds, result.date!);
    final alt = [
      for (final a in vorher)
        (id: a.id, zeitpunkt: a.fileCreatedAt, geschaetzt: a.datumGeschaetzt),
    ];
    zurueck.add(() => library.uebernimmAufnahmedaten(alt));
  }
  int? uebernommen;
  if (result.kiUebernehmen) {
    final deutsch =
        context.mounted && Localizations.localeOf(context).languageCode == 'de';
    final n = await library.db.fuehreAus(
      KiBeschreibungUebernehmen(assetIds, deutsch: deutsch),
    );
    uebernommen = n;
    if (n == 0) {
      // Nichts zurückzunehmen – aber sagen, warum sich nichts tat.
      if (t != null) melde.hinweis(t.auswKiUebernommen(0));
    } else {
      // Nur die Fotos, die etwas bekommen haben können: Die übrigen
      // (eigener Text, gesperrt) hat der Befehl nicht angefasst.
      final nachText = <String, List<String>>{};
      for (final a in vorher) {
        if (a.isLocked || (a.description?.trim().isNotEmpty ?? false)) {
          continue;
        }
        (nachText[a.description ?? ''] ??= []).add(a.id);
      }
      zurueck.add(() async {
        for (final MapEntry(key: text, value: ids) in nachText.entries) {
          await library.db.fuehreAus(BeschreibungSetzen(ids, text));
        }
      });
    }
  }
  final ortGeaendert =
      result.ortEntfernen ||
      (result.latitude != null && result.longitude != null);
  if (result.ortEntfernen) {
    await library.setzeOrtVonHand(assetIds, null, null);
  } else if (result.latitude != null && result.longitude != null) {
    await library.setzeOrtVonHand(assetIds, result.latitude, result.longitude);
  }
  if (ortGeaendert) zurueck.add(() => stelleOrteWiederHer(library.db, vorher));
  if (zurueck.isEmpty) return;
  _rueckgaengigAnbieten(
    t,
    (zurueck.length == 1 && uebernommen != null
            ? t?.auswKiUebernommen(uebernommen)
            : t?.auswRueckMetadaten(assetIds.length)) ??
        '',
    () async {
      for (final schritt in zurueck.reversed) {
        await schritt();
      }
    },
  );
}

class _BatchMetadataResult {
  final String? description;
  final DateTime? date;
  final double? latitude;
  final double? longitude;

  /// Den Ort ganz wegnehmen statt einen neuen zu setzen.
  ///
  /// Einzeln ging das im Infoblatt seit jeher, für eine Auswahl gar nicht –
  /// und für eine Auswahl braucht man es: Eine Kamera mit verrutschtem
  /// Empfänger vergibt einen falschen Ort nicht einmal, sondern an alles,
  /// was in dieser Woche entstand.
  final bool ortEntfernen;

  /// Wo keine eigene Beschreibung steht, die der KI übernehmen (#541) –
  /// statt einen Text für alle zu setzen.
  final bool kiUebernehmen;

  const _BatchMetadataResult({
    this.description,
    this.date,
    this.latitude,
    this.longitude,
    this.ortEntfernen = false,
    this.kiUebernehmen = false,
  });
}

class _BatchMetadataDialog extends StatefulWidget {
  final int count;

  /// Für die Ortssuche; ohne eingespieltes Ortsverzeichnis `null`.
  final ReverseGeocoder? geocoder;
  const _BatchMetadataDialog({required this.count, this.geocoder});

  @override
  State<_BatchMetadataDialog> createState() => _BatchMetadataDialogState();
}

class _BatchMetadataDialogState extends State<_BatchMetadataDialog> {
  final _descriptionCtrl = TextEditingController();
  final _ortCtrl = TextEditingController();
  DateTime? _date;
  double? _latitude;
  double? _longitude;
  bool _ortEntfernen = false;
  bool _kiUebernehmen = false;
  List<OrtsTreffer> _vorschlaege = const [];

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    _ortCtrl.dispose();
    super.dispose();
  }

  /// Wie die Ortssuche im Infoblatt: Vorschläge bei jedem Tastendruck aus
  /// dem Ortsverzeichnis im Speicher, ausgewählt wird von Hand (#511).
  void _ortEingabe(String eingabe) {
    final geo = widget.geocoder;
    final text = eingabe.trim();
    setState(
      () => _vorschlaege = geo == null || text.length < 2
          ? const []
          : geo.vorschlaege(text).take(6).toList(),
    );
  }

  void _ortUebernehmen(OrtsTreffer treffer) => setState(() {
    _latitude = treffer.breite;
    _longitude = treffer.laenge;
    _ortEntfernen = false;
    _vorschlaege = const [];
    _ortCtrl.text = treffer.herkunft.isEmpty
        ? treffer.name
        : '${treffer.name}, ${treffer.herkunft}';
  });

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: fruehesteAufnahme, // auch alte Scans (#407)
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _save() {
    Navigator.pop(
      context,
      _BatchMetadataResult(
        description: _kiUebernehmen || _descriptionCtrl.text.trim().isEmpty
            ? null
            : _descriptionCtrl.text.trim(),
        kiUebernehmen: _kiUebernehmen,
        date: _date,
        latitude: _latitude,
        longitude: _longitude,
        ortEntfernen: _ortEntfernen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppTexte.of(context).auswMetadatenTitel(widget.count)),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                contextMenuBuilder: einfuegbaresMenue,
                controller: _descriptionCtrl,
                enabled: !_kiUebernehmen,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: AppTexte.of(context).auswBeschreibungFeld,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              // Entweder ein Text für alle oder die KI-Beschreibung je Foto,
              // dort wo noch nichts steht – beides zugleich widerspräche sich.
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: _kiUebernehmen,
                onChanged: _descriptionCtrl.text.trim().isEmpty
                    ? (an) => setState(() => _kiUebernehmen = an ?? false)
                    : null,
                title: Text(AppTexte.of(context).auswKiUebernehmen),
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _date == null
                      ? AppTexte.of(context).auswDatumUnveraendert
                      : AppTexte.of(context).auswDatumGesetzt(
                          DateFormat.yMd(
                            Localizations.localeOf(context).toString(),
                          ).format(_date!),
                        ),
                ),
                trailing: TextButton(
                  onPressed: _pickDate,
                  child: Text(AppTexte.of(context).allgWaehlen),
                ),
              ),
              const SizedBox(height: 12),
              Text(AppTexte.of(context).auswOrtHinweis),
              const SizedBox(height: 8),
              if (widget.geocoder != null) ...[
                TextField(
                  contextMenuBuilder: einfuegbaresMenue,
                  controller: _ortCtrl,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: AppTexte.of(context).infoOrtSuchen,
                    hintText: AppTexte.of(context).infoOrtSuchenBeispiel,
                    prefixIcon: const Icon(Icons.travel_explore, size: 20),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: _ortEingabe,
                  onSubmitted: (_) {
                    if (_vorschlaege.isNotEmpty) {
                      _ortUebernehmen(_vorschlaege.first);
                    }
                  },
                ),
                for (final v in _vorschlaege)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.place_outlined, size: 20),
                    title: Text(v.name),
                    subtitle: v.herkunft.isEmpty ? null : Text(v.herkunft),
                    onTap: () => _ortUebernehmen(v),
                  ),
                const SizedBox(height: 8),
              ],
              MiniLocationMap(
                height: 260,
                latitude: _ortEntfernen ? null : _latitude,
                longitude: _ortEntfernen ? null : _longitude,
                onLocationChanged: (lat, lon) => setState(() {
                  _latitude = lat;
                  _longitude = lon;
                  // Wer auf die Karte tippt, meint einen Ort und nicht
                  // dessen Abwesenheit.
                  _ortEntfernen = false;
                }),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: _ortEntfernen,
                onChanged: (an) => setState(() => _ortEntfernen = an ?? false),
                title: Text(AppTexte.of(context).auswOrtEntfernen),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(AppTexte.of(context).allgSpeichern),
        ),
      ],
    );
  }
}

/// Fragt einen einzelnen Tag-Namen ab und fügt ihn allen übergebenen Fotos
/// hinzu.
Future<void> runBatchTagDialog(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final tag = await showDialog<String>(
    context: context,
    builder: (context) => MitTextsteuerung(
      builder: (context, ctrl) => AlertDialog(
        title: Text(AppTexte.of(context).auswTagTitel(assetIds.length)),
        content: TextField(
          contextMenuBuilder: einfuegbaresMenue,
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: AppTexte.of(context).auswTagFeld,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppTexte.of(context).allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: Text(AppTexte.of(context).allgHinzufuegen),
          ),
        ],
      ),
    ),
  );
  if (tag == null || tag.isEmpty || !context.mounted) return;
  final t = AppTexte.of(context);
  final schon = await library.db.tragenSchlagwort(assetIds, tag);
  await library.db.fuehreAus(SchlagwortAnheften(assetIds, tag));
  final neu = [
    for (final id in assetIds)
      if (!schon.contains(id)) id,
  ];
  if (neu.isEmpty) return;
  _rueckgaengigAnbieten(
    t,
    t.auswRueckSchlagwort(tag, neu.length),
    () => library.db.fuehreAus(SchlagwortAbnehmen(neu, tag)),
  );
}

/// Zeigt den Album-Auswahl-Dialog und fügt die übergebenen Fotos danach dem
/// gewählten (oder neu angelegten) Album hinzu.
Future<void> runBatchAddToAlbumDialog(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final existingAlbums = await library.db.watchAlbums().first;
  if (!context.mounted) return;
  final choice = await showAlbumPickerDialog(context, existingAlbums);
  if (choice == null) return;

  final String albumId;
  final neuesAlbum = choice.newName != null;
  if (choice.newName != null) {
    albumId = const Uuid().v4();
    await library.db.fuehreAus(
      AlbumAnlegen(albumId, choice.newName!, DateTime.now()),
    );
  } else {
    albumId = choice.existingAlbumId!;
  }
  final schon = await library.db.imAlbum(albumId, assetIds);
  await library.db.fuehreAus(AlbumFuellen(albumId, assetIds));
  if (!context.mounted) return;
  final t = AppTexte.of(context);
  final neu = [
    for (final id in assetIds)
      if (!schon.contains(id)) id,
  ];
  if (neu.isEmpty) return;
  _rueckgaengigAnbieten(
    t,
    t.auswRueckAlbum(neu.length),
    () => library.db.fuehreAus(
      AusAlbumNehmen(albumId, neu, albumLoeschen: neuesAlbum),
    ),
  );
}

/// Exportiert alle übergebenen Fotos in einen vom Nutzer gewählten Ordner,
/// mit Fortschrittsanzeige – dieselbe Logik wie der bisherige, nur an ein
/// Album gebundene "Album exportieren"-Button in AlbumDetailScreen, jetzt
/// für eine beliebige Auswahl nutzbar.
/// Was der Export-Dialog zurückgibt: entweder eine fertige Vorgabe oder der
/// Wunsch, erst die Voreinstellungen zu verwalten.
///
/// Ein eigener Typ statt `Exportvorgabe?`, weil „abgebrochen" und „zeig mir
/// die Verwaltung" sonst beide als `null` zurückkämen und der Aufrufer sie
/// nicht auseinanderhalten könnte.
sealed class _Exportwahl {
  const _Exportwahl();
}

class _WahlVorgabe extends _Exportwahl {
  final Exportvorgabe vorgabe;
  const _WahlVorgabe(this.vorgabe);
}

class _WahlVerwalten extends _Exportwahl {
  const _WahlVerwalten();
}

/// In mehreren Vorgaben auf einmal (#616); welche, fragt
/// [frageMehrereVorgaben].
class _WahlMehrere extends _Exportwahl {
  const _WahlMehrere();
}

class _WahlSicherTeilen extends _Exportwahl {
  const _WahlSicherTeilen();
}

class _WahlKontaktblatt extends _Exportwahl {
  const _WahlKontaktblatt();
}

class _WahlFotobuch extends _Exportwahl {
  const _WahlFotobuch();
}

class _WahlFotokalender extends _Exportwahl {
  const _WahlFotokalender();
}

/// Fragt die Ausgabe ab: die vier festen Grössen und, sofern angelegt, die
/// eigenen Voreinstellungen. `null` bedeutet Abbruch.
/// Ob sich [v] auf diesem System ausführen lässt – eine Vorgabe mit
/// 16-Bit-TIFF nur, wo Core Image rechnet (#788).
bool _vorgabeHierAusfuehrbar(ExportPresetData v) =>
    !(v.nachJpeg && v.format == exportformatTiff16) ||
    tiff16MitEntwicklungMoeglich;

/// Fragt, in welchen Vorgaben auf einmal exportiert wird (#616): die
/// festen Grössen und die eigenen Voreinstellungen, die hier laufen. Jede
/// bekommt einen Unterordner mit ihrem Namen ([unterordnerNamen]). `null`
/// bei Abbruch.
///
/// Der Datenschutzexport steht nicht zur Wahl: Er fragt vorher, welche
/// Gesichter er verdeckt, und gehört ohnehin nicht neben dieselben Fotos
/// mit allen Angaben.
@visibleForTesting
Future<List<Exportteil>?> frageMehrereVorgaben(
  BuildContext context,
  LibraryState library,
) async {
  final vorgaben = await library.db.alleExportPresets();
  if (!context.mounted) return null;
  final t = AppTexte.of(context);
  final moeglich = <({String name, String text, Exportvorgabe vorgabe})>[
    for (final g in Exportgroesse.values)
      if (g != Exportgroesse.tiff16 || tiff16MitEntwicklungMoeglich)
        (
          name: exportgroesseBezeichnung(t, g),
          text: g == Exportgroesse.tiff16
              ? t.exportTiff16Text
              : g.maxKante == null
              ? t.exportUnveraendert
              : t.exportJpegKante(g.maxKante!),
          vorgabe: Exportvorgabe.ausGroesse(g),
        ),
    for (final v in vorgaben)
      if (_vorgabeHierAusfuehrbar(v))
        (
          name: v.name,
          text: vorgabeZusammenfassung(t, v),
          vorgabe: Exportvorgabe.ausPreset(v),
        ),
  ];
  final gewaehlt = <int>{};
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(t.exportMehrfachTitel),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.exportMehrfachHinweis),
                const SizedBox(height: AppSpacing.sm),
                for (final (i, m) in moeglich.indexed)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(i),
                    title: Text(m.name),
                    subtitle: Text(m.text),
                    onChanged: (an) => setState(
                      () => an == true ? gewaehlt.add(i) : gewaehlt.remove(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: gewaehlt.isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: Text(t.auswExportieren),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  final wahl = [
    for (final (i, m) in moeglich.indexed)
      if (gewaehlt.contains(i)) m,
  ];
  final ordner = unterordnerNamen([for (final m in wahl) m.name]);
  return [
    for (final (i, m) in wahl.indexed) (ordner: ordner[i], vorgabe: m.vorgabe),
  ];
}

Future<_Exportwahl?> _frageExportgroesse(
  BuildContext context,
  LibraryState library,
  int anzahl,
) async {
  final vorgaben = await library.db.alleExportPresets();
  // „HDR erhalten“ (#669) nur, wo der Wandler eine Gain Map schreiben kann.
  final kannHdr = await NativeImageConverter.kannGainMapSchreiben();
  if (!context.mounted) return null;
  final hdr = ValueNotifier(false);

  return showDialog<_Exportwahl>(
    context: context,
    builder: (context) {
      final t = AppTexte.of(context);
      return SimpleDialog(
        title: Text(t.auswExportTitel(anzahl)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlSicherTeilen()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.enhanced_encryption_outlined),
              title: Text(t.sicherTeilenTitel),
              subtitle: Text(t.sicherTeilenText),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlKontaktblatt()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.grid_view_outlined),
              title: Text(t.kontaktblattTitel),
              subtitle: Text(t.kontaktblattText),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlFotobuch()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(t.fotobuchTitel),
              subtitle: Text(t.fotobuchText),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlFotokalender()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(t.kalenderTitel),
              subtitle: Text(t.kalenderText),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(
              context,
              _WahlVorgabe(Exportvorgabe.datenschutz()),
            ),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(t.datenschutzExportTitel),
              subtitle: Text(t.datenschutzExportText),
            ),
          ),
          const Divider(),
          if (kannHdr)
            ValueListenableBuilder<bool>(
              valueListenable: hdr,
              builder: (context, an, _) => SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                secondary: const Icon(Icons.hdr_on_outlined),
                title: Text(t.exportHdrTitel),
                subtitle: Text(t.exportHdrText),
                value: an,
                onChanged: (wert) => hdr.value = wert,
              ),
            ),
          for (final g in Exportgroesse.values)
            // Das 16-Bit-TIFF mit Entwicklung rechnet nur Core Image (#788).
            if (g != Exportgroesse.tiff16 || tiff16MitEntwicklungMoeglich)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(
                  context,
                  _WahlVorgabe(Exportvorgabe.ausGroesse(g, mitHdr: hdr.value)),
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(exportgroesseBezeichnung(t, g)),
                  subtitle: Text(
                    g == Exportgroesse.tiff16
                        ? t.exportTiff16Text
                        : g.maxKante == null
                        ? t.exportUnveraendert
                        : t.exportJpegKante(g.maxKante!),
                  ),
                ),
              ),
          if (vorgaben.isNotEmpty) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Text(
                t.exportEigeneVorgaben,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            for (final v in vorgaben)
              if (_vorgabeHierAusfuehrbar(v))
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(
                    context,
                    _WahlVorgabe(Exportvorgabe.ausPreset(v, mitHdr: hdr.value)),
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(v.name),
                    subtitle: Text(vorgabeZusammenfassung(t, v)),
                  ),
                )
              else
                // Über ein anderes Gerät gekommen: sichtbar, mit Grund.
                SimpleDialogOption(
                  child: ListTile(
                    enabled: false,
                    contentPadding: EdgeInsets.zero,
                    title: Text(v.name),
                    subtitle: Text(t.exportTiff16NurMac),
                  ),
                ),
          ],
          const Divider(),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlMehrere()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.library_add_check_outlined),
              title: Text(t.exportMehrfach),
              subtitle: Text(t.exportMehrfachText),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, const _WahlVerwalten()),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune_outlined),
              title: Text(t.exportVorgabenVerwalten),
            ),
          ),
        ],
      );
    },
  ).whenComplete(hdr.dispose);
}

/// Wendet eine benannte Entwicklungs-Vorgabe auf [assetIds] an.
///
/// Läuft durch denselben Weg wie das Übertragen aus der Zwischenablage
/// (siehe [runBatchPasteDevelop]) – der Unterschied ist nur, woher die
/// Werte kommen. Zwei Übertragungswege nebeneinander wären die
/// naheliegendste Art, dass einer beim nächsten neuen Regler etwas
/// vergisst.
Future<void> runBatchApplyPreset(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final t = AppTexte.of(context);
  final vorgaben = await library.db.alleDevelopPresets();
  if (!context.mounted) return;
  if (vorgaben.isEmpty) {
    melde.hinweis(t.entwKeineVorgaben);
    return;
  }

  final gewaehlt = await showDialog<DevelopPresetData>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(
        AppTexte.of(context).auswVorgabeAnwendenTitel(assetIds.length),
      ),
      children: [
        for (final v in vorgaben)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, v),
            child: Text(v.name),
          ),
      ],
    ),
  );
  if (gewaehlt == null || !context.mounted) return;

  final werte = await library.werteAusVorgabe(gewaehlt);
  if (!context.mounted) return;

  // Die Texte sind schon oben aufgelöst: Der Verlauf unten läuft lange
  // nachdem dieser Kontext gültig war. Der Strom entsteht vor dem Dialog:
  // Dessen Builder läuft bei jedem Neuaufbau der App erneut (#423).
  final verlauf = _uebertragungsverlauf(
    library.uebertrageEntwicklung(assetIds, vorgabe: werte),
    t,
  );
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) =>
        ProgressDialog(title: t.auswUebertrageLaeuft, stream: verlauf),
  );
}

/// Der Text des Fortschrittsfensters beim Übertragen einer Entwicklung.
///
/// Gezählt wird, was gelang: Ein Foto, dessen Original fehlt, ist nicht
/// erledigt (BEA-058). Was scheiterte, steht unter dem Zähler und kommt am
/// Ende als Meldung – vorher stand es nur im Protokoll.
Stream<String> _uebertragungsverlauf(
  Stream<ImportProgress> verlauf,
  AppTexte t,
) async* {
  final gescheitert = <String>[];
  String nichtUebertragen() =>
      t.auswUebertragenGescheitert(gescheitert.length, gescheitert.join(', '));
  await for (final p in verlauf) {
    if (p.total == 0) {
      yield t.auswKeineGeeigneten;
      continue;
    }
    if (p.gescheitert) gescheitert.add(p.currentFile ?? '?');
    final zaehler =
        '${p.done - gescheitert.length} / ${p.total}'
        '${p.currentFile != null ? ' — ${p.currentFile}' : ''}';
    yield gescheitert.isEmpty ? zaehler : '$zaehler\n${nichtUebertragen()}';
  }
  if (gescheitert.isNotEmpty) melde.warnung(nichtUebertragen());
}

/// Überträgt die zuvor kopierten Entwicklungseinstellungen auf [assets].
///
/// Als gemeinsame Funktion neben [runBatchExport], damit alle Ansichten mit
/// Mehrfachauswahl dasselbe tun – die erste Fassung hatte das nur in der
/// Übersicht, und dort suchte es niemand (Fehlerbericht).
Future<void> runBatchPasteDevelop(
  BuildContext context,
  LibraryState library,
  List<String> assetIds,
) async {
  final quelle = library.kopierteEntwicklung;
  if (quelle == null) return;

  final bestaetigt = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppTexte.of(context).auswUebertragenTitel(assetIds.length)),
      content: Text(AppTexte.of(context).auswUebertragenText),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppTexte.of(context).allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(AppTexte.of(context).auswUebertragen),
        ),
      ],
    ),
  );
  if (bestaetigt != true || !context.mounted) return;

  // Vor dem Dialog auflösen: Der Verlauf unten läuft bei jedem Ereignis,
  // also lange nachdem dieser Kontext gültig war. Auch der Strom entsteht
  // vorher: Der Builder des Dialogs läuft bei jedem Neuaufbau der App
  // erneut (#423).
  final t = AppTexte.of(context);
  final verlauf = _uebertragungsverlauf(
    library.uebertrageEntwicklung(assetIds),
    t,
  );
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) =>
        ProgressDialog(title: t.auswUebertrageLaeuft, stream: verlauf),
  );
}

Future<void> runBatchExport(
  BuildContext context,
  LibraryState library,
  List<AssetData> assets,
) async {
  final wahl = await _frageExportgroesse(context, library, assets.length);
  if (wahl == null || !context.mounted) return;

  // „Verwalten" führt in die Verwaltung und danach zurück in die Auswahl.
  // Ohne das zweite Öffnen stünde jemand, der gerade eine Voreinstellung
  // angelegt hat, wieder vor der Übersicht – und müsste den Export neu
  // anstossen, um sie zu benutzen.
  if (wahl is _WahlVerwalten) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExportPresetsScreen(library: library)),
    );
    if (!context.mounted) return;
    return runBatchExport(context, library, assets);
  }
  if (wahl is _WahlMehrere) {
    final teile = await frageMehrereVorgaben(context, library);
    if (teile == null || !context.mounted) return;
    final destination = await FilePicker.getDirectoryPath(
      dialogTitle: AppTexte.of(context).auswZielordner(assets.length),
    );
    if (destination == null || !context.mounted) return;
    await exportiereMitFortschritt(
      context,
      library,
      assets,
      destination,
      teile: teile,
    );
    return;
  }
  if (wahl is _WahlSicherTeilen) {
    // Heikle Fotos (#727): erst fragen, „Weglassen“ nimmt sie aus dem Paket.
    final zuTeilen = await heikleVorDemTeilen(context, library, assets);
    if (zuTeilen == null || !context.mounted) return;
    if (zuTeilen.assets.isEmpty) {
      melde.warnung(AppTexte.of(context).heikelNichtsUebrig);
      return;
    }
    assets = zuTeilen.assets;
    final t = AppTexte.of(context);
    final passphrase = await showSetPassphraseDialog(
      context,
      titel: t.sicherTeilenPassphraseTitel,
      warnung: t.sicherTeilenPassphraseWarnung,
      mindestens: SecureShareService.mindestlaenge,
    );
    if (passphrase == null || !context.mounted) return;
    final begrenzen = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppTexte.of(dialogContext).sicherTeilenAblaufTitel),
        content: Text(AppTexte.of(dialogContext).sicherTeilenAblaufText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppTexte.of(dialogContext).allgAbbrechen),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppTexte.of(dialogContext).sicherTeilenOhneAblauf),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppTexte.of(dialogContext).sicherTeilenAblaufSetzen),
          ),
        ],
      ),
    );
    if (begrenzen == null || !context.mounted) return;
    DateTime? expiresAt;
    if (begrenzen) {
      final datum = await showDatePicker(
        context: context,
        firstDate: DateTime.now().add(const Duration(days: 1)),
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        initialDate: DateTime.now().add(const Duration(days: 30)),
        helpText: AppTexte.of(context).sicherTeilenAblaufDatum,
      );
      if (datum == null || !context.mounted) return;
      // Die Freigabe bleibt am ausgewählten Tag bis Mitternacht UTC gültig.
      expiresAt = DateTime.utc(datum.year, datum.month, datum.day + 1);
    }
    final texte = AppTexte.of(context);
    final defaultName = texte.sicherTeilenDateiname;
    final extension = p.extension(defaultName);
    final path = await waehleSpeicherort(
      dialogTitel: texte.sicherTeilenZiel,
      dateiname: defaultName,
      mitEndung: (pfad) => mitDateiendung(pfad, extension.substring(1)),
    );
    if (path == null || !context.mounted) return;
    try {
      final privat = await SecureShareService(
        ExportService(library.paths, library: library),
      ).createPackage(assets, File(path), passphrase, expiresAt: expiresAt);
      // „Trotzdem teilen“ erst jetzt, wo das Paket steht (#727).
      await zuTeilen.geteilt();
      if (context.mounted) {
        melde.erfolg(AppTexte.of(context).sicherTeilenFertig(path));
        if (privat > 0) {
          melde.warnung(AppTexte.of(context).privatzoneAusgelassen(privat));
        }
      }
    } on OrtNichtEntfernbar {
      // Nur Videos aus einer Privatzone gewählt: kein Paket.
      leerenPlatzhalterEntfernen(path);
      if (context.mounted) {
        melde.warnung(
          AppTexte.of(context).privatzoneAusgelassen(assets.length),
        );
      }
    } catch (error) {
      leerenPlatzhalterEntfernen(path);
      if (context.mounted) {
        melde.fehler(AppTexte.of(context).sicherTeilenFehler('$error'));
      }
    }
    return;
  }
  if (wahl is _WahlFotobuch) {
    await fotobuchExportieren(
      context,
      library,
      assets,
      dateiname: AppTexte.of(context).fotobuchDateiname,
    );
    return;
  }
  if (wahl is _WahlFotokalender) {
    await fotokalenderExportieren(context, library, assets);
    return;
  }
  if (wahl is _WahlKontaktblatt) {
    // Über `p.setExtension` statt zusammengesetzt: Das hängt die Endung
    // nicht ein zweites Mal an, wenn der Dialog sie schon gesetzt hat,
    // und behandelt einen Namen, der selbst einen Punkt enthält, richtig.
    final ziel = await waehleSpeicherort(
      dialogTitel: AppTexte.of(context).kontaktblattZiel,
      dateiname: AppTexte.of(context).kontaktblattDateiname,
      mitEndung: (pfad) => p.extension(pfad).toLowerCase() == kontaktblattEndung
          ? pfad
          : p.setExtension(pfad, kontaktblattEndung),
    );
    if (ziel == null || !context.mounted) return;
    try {
      final result = await ContactSheetService(
        library.paths,
        ExportService(library.paths, library: library),
      ).create(assets);
      if (result.included == 0) {
        // Kein Blatt, also auch keine leere Datei am Ziel (BEA-120).
        leerenPlatzhalterEntfernen(ziel);
        if (context.mounted) {
          melde.warnung(AppTexte.of(context).kontaktblattLeer);
        }
        return;
      }
      await File(ziel).writeAsBytes(result.bytes, flush: true);
      if (context.mounted) {
        melde.erfolg(
          AppTexte.of(
            context,
          ).kontaktblattFertig(result.included, result.skipped),
        );
      }
    } catch (error) {
      leerenPlatzhalterEntfernen(ziel);
      if (context.mounted) {
        melde.fehler(AppTexte.of(context).kontaktblattFehler('$error'));
      }
    }
    return;
  }
  var vorgabe = (wahl as _WahlVorgabe).vorgabe;
  // Beim Datenschutzexport: welche Gesichter (#604). Die Personen auf den
  // gewählten Fotos stehen zur Wahl.
  if (vorgabe.gesichterVerdecken) {
    // Eine Abfrage je 500 Fotos, nur Foto und Person – nicht je Foto
    // die ganzen Gesichtszeilen samt Einbettung (#617).
    final ids = {
      for (final ps in (await library.db.personenJeAufnahme([
        for (final a in assets) a.id,
      ])).values)
        ...ps,
    }.toList();
    final personen =
        ids.isEmpty
              ? const <PersonData>[]
              : (await (library.db.select(
                  library.db.people,
                )..where((t) => t.id.isIn(ids))).get())
          ..sort((a, b) => a.name.compareTo(b.name));
    if (!context.mounted) return;
    final gesichter = await frageGesichterwahl(context, personen);
    if (gesichter == null || !context.mounted) return;
    vorgabe = Exportvorgabe.datenschutz(gesichter: gesichter);
  }

  final destination = await FilePicker.getDirectoryPath(
    dialogTitle: AppTexte.of(context).auswZielordner(assets.length),
  );
  if (destination == null || !context.mounted) return;

  await exportiereMitFortschritt(
    context,
    library,
    assets,
    destination,
    vorgabe: vorgabe,
  );
}
