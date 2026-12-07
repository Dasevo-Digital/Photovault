import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/eigene_orte.dart';
import 'package:kern/services/search_filters.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../screens/search_screen.dart';
import '../services/meldungsdienst.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import 'einfuegbares_menue.dart';

/// Eigene Orte mit Radius auf der Karte und im Infoblatt (#542).
///
/// Ob ein Foto in einem Ort liegt, rechnet der Kern (`liegtImOrt`,
/// `Privatzonen`) – dieselbe Rechnung wie beim Teilen auf dem Server.
/// Geschrieben wird über die Befehle `EigenenOrtSpeichern` und
/// `EigenenOrtLoeschen`; sie gehen zu allen Geräten.

/// Der Radius als Text: Meter bis ein Kilometer, darüber Kilometer.
String radiusText(BuildContext context, double meter) {
  final sprache = Localizations.localeOf(context).toLanguageTag();
  if (meter < 1000) return '${meter.round()} m';
  final km = NumberFormat(meter < 10000 ? '0.0' : '0', sprache);
  return '${km.format(meter / 1000)} km';
}

/// Das Symbol eines Ortes: Zuhause, Privatzone oder gewöhnlich.
IconData ortSymbol(EigenerOrtData o) => o.zuhause
    ? Icons.home_outlined
    : o.privatzone
    ? Icons.lock_outline
    : Icons.place_outlined;

/// Legt an der Stelle [punkt] einen eigenen Ort an – nach dem Dialog.
Future<void> eigenenOrtAnlegen(
  BuildContext context,
  AppDatabase db,
  ll.LatLng punkt,
) async {
  final wahl = await showDialog<_Ortswahl>(
    context: context,
    builder: (_) => const EigenerOrtDialog(),
  );
  if (wahl == null || wahl.loeschen) return;
  await db.fuehreAus(
    EigenenOrtSpeichern(
      ortId: const Uuid().v4(),
      name: wahl.name,
      breite: punkt.latitude,
      laenge: punkt.longitude,
      radiusM: wahl.radiusM,
      angelegtAm: DateTime.now(),
      privatzone: wahl.privatzone,
      zuhause: wahl.zuhause,
    ),
  );
}

/// Ändert oder löscht [ort]; beides lässt sich zurücknehmen.
Future<void> eigenenOrtBearbeiten(
  BuildContext context,
  AppDatabase db,
  EigenerOrtData ort,
) async {
  final t = AppTexte.of(context);
  final wahl = await showDialog<_Ortswahl>(
    context: context,
    builder: (_) => EigenerOrtDialog(bestehend: ort),
  );
  if (wahl == null) return;
  final zurueck = EigenenOrtSpeichern.von(ort);
  if (wahl.loeschen) {
    await db.fuehreAus(EigenenOrtLoeschen(ort.id));
    melde.erfolg(
      t.eigenerOrtGeloescht(ort.name),
      aktion: (
        beschriftung: t.allgRueckgaengig,
        beiDruck: () => db.fuehreAus(zurueck),
      ),
    );
    return;
  }
  await db.fuehreAus(
    EigenenOrtSpeichern(
      ortId: ort.id,
      name: wahl.name,
      breite: ort.breite,
      laenge: ort.laenge,
      radiusM: wahl.radiusM,
      angelegtAm: ort.angelegtAm,
      privatzone: wahl.privatzone,
      zuhause: wahl.zuhause,
    ),
  );
}

/// Was der Dialog zurückgibt.
typedef _Ortswahl = ({
  String name,
  double radiusM,
  bool privatzone,
  bool zuhause,
  bool loeschen,
});

/// Name, Radius, Privatzone und Zuhause eines eigenen Ortes.
///
/// Der Radius auf einer logarithmischen Leiste: Zwischen 25 m und 50 km
/// liegen drei Grössenordnungen; linear wären die üblichen Werte (ein
/// Grundstück, ein Viertel) auf den ersten Millimetern zusammengedrängt.
class EigenerOrtDialog extends StatefulWidget {
  const EigenerOrtDialog({super.key, this.bestehend});

  final EigenerOrtData? bestehend;

  @override
  State<EigenerOrtDialog> createState() => _EigenerOrtDialogState();
}

class _EigenerOrtDialogState extends State<EigenerOrtDialog> {
  late final _name = TextEditingController(text: widget.bestehend?.name);
  late double _radius = widget.bestehend?.radiusM ?? eigenerOrtRadiusVorgabe;
  late bool _privat = widget.bestehend?.privatzone ?? false;
  late bool _zuhause = widget.bestehend?.zuhause ?? false;

  static final _spanne = math.log(eigenerOrtRadiusMax / eigenerOrtRadiusMin);

  double get _leiste =>
      (math.log(_radius / eigenerOrtRadiusMin) / _spanne).clamp(0.0, 1.0);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _fertig({bool loeschen = false}) {
    final name = _name.text.trim();
    if (name.isEmpty && !loeschen) return;
    Navigator.pop<_Ortswahl>(context, (
      name: name,
      radiusM: _radius,
      privatzone: _privat,
      zuhause: _zuhause,
      loeschen: loeschen,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final bestehend = widget.bestehend;
    return AlertDialog(
      title: Text(bestehend == null ? t.eigenerOrtNeu : t.eigenerOrtBearbeiten),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                contextMenuBuilder: einfuegbaresMenue,
                decoration: InputDecoration(labelText: t.eigenerOrtName),
                onSubmitted: (_) => _fertig(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(t.eigenerOrtRadius(radiusText(context, _radius))),
              Slider(
                value: _leiste,
                label: radiusText(context, _radius),
                onChanged: (v) => setState(() {
                  final roh = eigenerOrtRadiusMin * math.exp(v * _spanne);
                  // Glatte Werte: auf zwei geltende Stellen gerundet.
                  final stelle = math
                      .pow(10, (math.log(roh) / math.ln10).floor() - 1)
                      .toDouble();
                  _radius = ((roh / stelle).round() * stelle).clamp(
                    eigenerOrtRadiusMin,
                    eigenerOrtRadiusMax,
                  );
                }),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _privat,
                onChanged: (v) => setState(() => _privat = v),
                secondary: const Icon(Icons.lock_outline),
                title: Text(t.eigenerOrtPrivatzone),
                subtitle: Text(t.eigenerOrtPrivatzoneHinweis),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _zuhause,
                onChanged: (v) => setState(() => _zuhause = v),
                secondary: const Icon(Icons.home_outlined),
                title: Text(t.eigenerOrtZuhause),
                subtitle: Text(t.eigenerOrtZuhauseHinweis),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (bestehend != null)
          TextButton(
            onPressed: () => _fertig(loeschen: true),
            child: Text(t.eigenerOrtLoeschen),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: _fertig,
          child: Text(bestehend == null ? t.allgErstellen : t.allgUebernehmen),
        ),
      ],
    );
  }
}

/// Die eigenen Orte als Kreise auf der flachen Karte, mit Namen; ein Tipp
/// auf den Namen bearbeitet den Ort.
class EigeneOrteEbene extends StatefulWidget {
  const EigeneOrteEbene({super.key, required this.db});

  final AppDatabase db;

  @override
  State<EigeneOrteEbene> createState() => _EigeneOrteEbeneState();
}

class _EigeneOrteEbeneState extends State<EigeneOrteEbene> {
  /// Einmal geholt: Die Karte baut bei jedem Verschieben neu.
  late final _orte = widget.db.watchEigeneOrte();

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return StreamBuilder<List<EigenerOrtData>>(
      stream: _orte,
      builder: (context, schnappschuss) {
        final orte = schnappschuss.data ?? const <EigenerOrtData>[];
        if (orte.isEmpty) return const SizedBox.shrink();
        Color farbe(EigenerOrtData o) =>
            o.privatzone ? farben.error : farben.primary;
        return Stack(
          children: [
            CircleLayer(
              circles: [
                for (final o in orte)
                  CircleMarker(
                    point: ll.LatLng(o.breite, o.laenge),
                    radius: o.radiusM,
                    useRadiusInMeter: true,
                    color: farbe(o).withValues(alpha: 0.12),
                    borderColor: farbe(o),
                    borderStrokeWidth: 2,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final o in orte)
                  Marker(
                    point: ll.LatLng(o.breite, o.laenge),
                    width: 160,
                    height: 32,
                    child: Center(
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(ortSymbol(o), size: 16, color: farbe(o)),
                        label: Text(o.name, overflow: TextOverflow.ellipsis),
                        tooltip: AppTexte.of(context).eigenerOrtBearbeiten,
                        onPressed: () =>
                            eigenenOrtBearbeiten(context, widget.db, o),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Der Knopf über der Karte: die Liste der eigenen Orte – hinfahren,
/// bearbeiten, die Fotos darin suchen.
class EigeneOrteKnopf extends StatelessWidget {
  const EigeneOrteKnopf({super.key, required this.library, this.karte});

  final LibraryState library;

  /// Die flache Karte, zu der „hinfahren“ führt; `null` auf dem Globus.
  final MapController? karte;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppTexte.of(context).eigeneOrte,
    icon: const Icon(Icons.bookmark_border),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => _EigeneOrteListe(library: library, karte: karte),
    ),
  );
}

class _EigeneOrteListe extends StatelessWidget {
  const _EigeneOrteListe({required this.library, this.karte});

  final LibraryState library;
  final MapController? karte;

  void _hinfahren(BuildContext context, EigenerOrtData o) {
    final u = ortsumriss(o);
    karte?.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds(
          ll.LatLng(u.breiteMin, u.laengeMin),
          ll.LatLng(u.breiteMax, u.laengeMax),
        ),
        padding: const EdgeInsets.all(48),
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return AlertDialog(
      title: Text(t.eigeneOrte),
      content: SizedBox(
        width: 440,
        child: StreamBuilder<List<EigenerOrtData>>(
          stream: library.db.watchEigeneOrte(),
          builder: (context, schnappschuss) {
            final orte = schnappschuss.data ?? const <EigenerOrtData>[];
            if (orte.isEmpty) return Text(t.eigeneOrteLeer);
            return ListView(
              shrinkWrap: true,
              children: [
                for (final o in orte)
                  ListTile(
                    leading: Icon(ortSymbol(o)),
                    title: Text(o.name),
                    subtitle: Text(
                      [
                        radiusText(context, o.radiusM),
                        if (o.privatzone) t.eigenerOrtPrivatzone,
                        if (o.zuhause) t.eigenerOrtZuhause,
                      ].join(' · '),
                    ),
                    onTap: karte == null ? null : () => _hinfahren(context, o),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: t.eigenerOrtFotos,
                          icon: const Icon(Icons.photo_library_outlined),
                          onPressed: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SearchScreen(
                                  library: library,
                                  startFilter: SearchFilters(
                                    eigenerOrtId: o.id,
                                  ),
                                  titel: o.name,
                                ),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: t.eigenerOrtBearbeiten,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              eigenenOrtBearbeiten(context, library.db, o),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgSchliessen),
        ),
      ],
    );
  }
}

/// Im Infoblatt: in welchen eigenen Orten das Foto liegt – der kleinste
/// zuerst – und ob einer davon eine Privatzone ist.
class EigeneOrteZeile extends StatefulWidget {
  const EigeneOrteZeile({super.key, required this.db, required this.asset});

  final AppDatabase db;
  final AssetData asset;

  @override
  State<EigeneOrteZeile> createState() => _EigeneOrteZeileState();
}

class _EigeneOrteZeileState extends State<EigeneOrteZeile> {
  /// Einmal geholt, wie die übrigen Angaben des Infoblatts: Die Orte
  /// ändern sich nicht, während es offen ist – das Foto schon, etwa nach
  /// „Ort suchen“; gefiltert wird deshalb erst beim Bauen.
  List<EigenerOrtData> _alle = const [];

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    final alle = await widget.db.alleEigenenOrte();
    if (mounted) setState(() => _alle = alle);
  }

  @override
  Widget build(BuildContext context) {
    final orte = orteBei(_alle, widget.asset.latitude, widget.asset.longitude);
    if (orte.isEmpty) return const SizedBox.shrink();
    final t = AppTexte.of(context);
    final grau = Theme.of(context).colorScheme.onSurfaceVariant;
    final privat = orte.any((o) => o.privatzone);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(ortSymbol(orte.first), size: 20, color: grau),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(orte.map((o) => o.name).join(', ')),
                const SizedBox(height: 2),
                Text(
                  [
                    t.eigenerOrtImInfo,
                    if (privat) t.eigenerOrtPrivatzone,
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: grau),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
