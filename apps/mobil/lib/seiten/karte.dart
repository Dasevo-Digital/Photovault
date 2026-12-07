import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/kartengruppen.dart';
import 'package:kern/services/kartenstil.dart' show osmKachelUrl;
import 'package:latlong2/latlong.dart';

import '../bilder.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'betrachter.dart';
import 'raster.dart';

/// Die Aufnahmen mit Ort auf der Karte – nahe beieinander liegende zu
/// einem Punkt zusammengefasst, damit die Karte bei tausend Fotos lesbar
/// bleibt. Ein Tipp öffnet die Fotos dieses Punkts.
///
/// **Leistung (#539).** Die Karte lud alle verorteten Aufnahmen als volle
/// Zeilen und rechnete die Punkte bei jedem Bauen neu – 13 bis 37 ms je
/// Zoomstufe im Takt der Oberfläche, mit bis zu 42.000 Markern. Jetzt holt
/// sie nur Kennung und Ort ([AppDatabase.orteKurz]), rechnet die Punkte je
/// Zoomstufe einmal und baut nur die im sichtbaren Ausschnitt; die Zeilen
/// für die Bilder der Punkte und für einen Tipp kommen bei Bedarf.
class Karte extends StatefulWidget {
  const Karte({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<Karte> createState() => _KarteState();
}

/// Ein Punkt der Karte: die Aufnahmen, die er zusammenfasst, und ihr
/// Schwerpunkt.
typedef Kartenpunkt = ({List<String> ids, LatLng mitte});

/// Ein Ausschnitt der Karte in Grad.
typedef Ausschnitt = ({double sued, double nord, double west, double ost});

/// Wofür die Karte ihre Punkte baut: [sichtbar], auf jeder Seite um die
/// Hälfte erweitert – so baut nicht jedes Verschieben neu. `null` heisst
/// „die ganze Welt“: Dann geht der sichtbare Teil um den Globus oder über
/// die Datumsgrenze, und alle Punkte zu bauen ist das Einfachste.
Ausschnitt? bauausschnitt(Ausschnitt sichtbar) {
  final hoehe = sichtbar.nord - sichtbar.sued;
  final breite = sichtbar.ost - sichtbar.west;
  if (breite <= 0 ||
      breite >= 180 ||
      sichtbar.west < -180 ||
      sichtbar.ost > 180) {
    return null;
  }
  return (
    sued: math.max(-90.0, sichtbar.sued - hoehe / 2),
    nord: math.min(90.0, sichtbar.nord + hoehe / 2),
    west: math.max(-180.0, sichtbar.west - breite / 2),
    ost: math.min(180.0, sichtbar.ost + breite / 2),
  );
}

/// Ob [a] ganz in [b] liegt; `null` ist die ganze Welt.
bool liegtIn(Ausschnitt? a, Ausschnitt? b) =>
    b == null ||
    (a != null &&
        a.sued >= b.sued &&
        a.nord <= b.nord &&
        a.west >= b.west &&
        a.ost <= b.ost);

bool _zeigt(Ausschnitt? a, LatLng p) =>
    a == null ||
    (p.latitude >= a.sued &&
        p.latitude <= a.nord &&
        p.longitude >= a.west &&
        p.longitude <= a.ost);

class _KarteState extends State<Karte> {
  List<({String id, double breite, double laenge})>? _orte;
  LatLng? _mitte;
  double _zoom = 4;

  /// Die Punkte je Zoomstufe, jede einmal gerechnet.
  final _punkte = <int, List<Kartenpunkt>>{};

  /// Wofür die Punkte gebaut sind; `null` heisst alles. Bis die Karte
  /// ihren Ausschnitt kennt ([_bereichGilt]), sind es alle.
  Ausschnitt? _bereich;
  var _bereichGilt = false;
  final _steuerung = MapController();

  /// Die Zeilen für die Bilder der Punkte – und welche schon unterwegs
  /// sind.
  final _vorschau = <String, Rasterzeile>{};
  final _angefragt = <String>{};

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void dispose() {
    _steuerung.dispose();
    super.dispose();
  }

  Future<void> _lade() async {
    final db = widget.sitzung.db;
    final orte = await db.orteKurz();
    final s = await db.schwerpunktVerorteterFotos();
    if (!mounted) return;
    setState(() {
      _orte = orte;
      _mitte = s == null ? const LatLng(51, 10) : LatLng(s.breite, s.laenge);
    });
  }

  List<Kartenpunkt> _punkteBei(int stufe) => _punkte.putIfAbsent(stufe, () {
    final orte = _orte!;
    return [
      for (final g in kartengruppenVon(
        orte,
        stufe.toDouble(),
        breite: (o) => o.breite,
        laenge: (o) => o.laenge,
      ))
        (
          ids: [for (final o in g) o.id],
          mitte: LatLng(
            g.map((o) => o.breite).reduce((a, b) => a + b) / g.length,
            g.map((o) => o.laenge).reduce((a, b) => a + b) / g.length,
          ),
        ),
    ];
  });

  void _kameraBewegt(MapCamera kamera) {
    final b = kamera.visibleBounds;
    final sichtbar = b.longitudeWidth >= 360
        ? null
        : (sued: b.south, nord: b.north, west: b.west, ost: b.east);
    final neueStufe = kamera.zoom.round() != _zoom.round();
    if (_bereichGilt && !neueStufe && liegtIn(sichtbar, _bereich)) return;
    setState(() {
      _zoom = kamera.zoom;
      _bereich = sichtbar == null ? null : bauausschnitt(sichtbar);
      _bereichGilt = true;
    });
  }

  /// Holt die Zeilen für die Bilder von [punkte], die noch fehlen.
  Future<void> _holeVorschau(Iterable<Kartenpunkt> punkte) async {
    final fehlen = [
      for (final p in punkte)
        if (!_vorschau.containsKey(p.ids.first) && _angefragt.add(p.ids.first))
          p.ids.first,
    ];
    if (fehlen.isEmpty) return;
    final zeilen = await widget.sitzung.db.rasterzeilenFuer(fehlen);
    if (!mounted) return;
    setState(() {
      for (final z in zeilen) {
        _vorschau[z.id] = z;
      }
    });
  }

  Future<void> _oeffne(Kartenpunkt punkt) async {
    final sitzung = widget.sitzung;
    final sortiert = [...await sitzung.db.rasterzeilenFuer(punkt.ids)]
      ..sort((a, b) => b.fileCreatedAt.compareTo(a.fileCreatedAt));
    if (!mounted || sortiert.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => sortiert.length == 1
            ? Betrachter(sitzung: sitzung, zeilen: sortiert, start: 0)
            : Scaffold(
                appBar: AppBar(
                  title: Text(AppTexte.of(context).karteFotos(sortiert.length)),
                ),
                body: AufnahmenRaster(
                  sitzung: sitzung,
                  zeilen: sortiert,
                  nachTagen: true,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orte = _orte;
    if (orte == null) return const Center(child: CircularProgressIndicator());
    if (orte.isEmpty) {
      return Center(child: Text(AppTexte.of(context).karteLeer));
    }
    final bereich = _bereich;
    final punkte = [
      for (final p in _punkteBei(_zoom.round()))
        if (_zeigt(bereich, p.mitte)) p,
    ];
    unawaited(_holeVorschau(punkte));
    return FlutterMap(
      mapController: _steuerung,
      options: MapOptions(
        initialCenter: _mitte!,
        initialZoom: _zoom,
        maxZoom: 18,
        onPositionChanged: (kamera, _) => _kameraBewegt(kamera),
        // Erst jetzt kennt die Karte ihren Ausschnitt.
        onMapReady: () => _kameraBewegt(_steuerung.camera),
      ),
      children: [
        kartenkacheln(context, widget.sitzung),
        MarkerLayer(
          markers: [
            for (final p in punkte)
              Marker(
                point: p.mitte,
                width: 52,
                height: 52,
                child: GestureDetector(
                  onTap: () => _oeffne(p),
                  child: _Punkt(
                    sitzung: widget.sitzung,
                    vorschau: _vorschau[p.ids.first],
                    anzahl: p.ids.length,
                  ),
                ),
              ),
          ],
        ),
        const SimpleAttributionWidget(
          source: Text('OpenStreetMap contributors'),
        ),
        Kartenhinweis(sitzung: widget.sitzung),
      ],
    );
  }
}

class _Punkt extends StatelessWidget {
  const _Punkt({
    required this.sitzung,
    required this.vorschau,
    required this.anzahl,
  });

  final Sitzung sitzung;

  /// Das Bild des Punkts; `null`, solange seine Zeile noch lädt.
  final Rasterzeile? vorschau;
  final int anzahl;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 2),
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Miniatur(
            paths: sitzung.paths,
            relativ: vorschau?.thumbnailRelativePath,
          ),
        ),
      ),
      if (anzahl > 1)
        Positioned(
          right: -6,
          top: -6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$anzahl',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimary,
                fontSize: 11,
              ),
            ),
          ),
        ),
    ],
  );
}

/// Umkehren (invert) und Farbton um 180° drehen, in einer Matrix: Die
/// Helligkeit kippt, die Farben bleiben, wo sie waren.
/// Die Kacheln von OpenStreetMap – im dunklen Erscheinungsbild umgekehrt
/// und im Farbton zurückgedreht, so bleibt Wasser blau und Grün grün, nur
/// hell wird dunkel. Kein zweiter Kartendienst, kein Schlüssel.
///
/// Geholt nur über den eigenen Server (#180, #469, siehe
/// [Sitzung.kachelnetz]); liefert er keine, bleibt die Karte leer bis auf
/// das, was schon auf dem Telefon liegt ([Kartenhinweis]). Die Adresse
/// bleibt die von OpenStreetMap: So gilt der Kachelspeicher des Telefons
/// auch ohne Netz.
///
/// Liefert der Server wieder Kacheln, wird die Schicht neu gebaut und lädt
/// gleich, was vorher abgewiesen wurde – sonst blieben diese Stellen leer,
/// bis man die Karte verschiebt.
Widget kartenkacheln(BuildContext context, Sitzung sitzung) =>
    ListenableBuilder(
      listenable: sitzung,
      builder: (context, _) {
        final kacheln = TileLayer(
          key: ValueKey(sitzung.kartenUeberServer),
          urlTemplate: osmKachelUrl,
          userAgentPackageName: 'de.dasevo.photovault',
          tileProvider: NetworkTileProvider(httpClient: sitzung.kachelnetz),
        );
        return Theme.of(context).brightness == Brightness.dark
            ? ColorFiltered(
                colorFilter: const ColorFilter.matrix(_dunkleKarte),
                child: kacheln,
              )
            : kacheln;
      },
    );

/// Ein Satz oben auf der Karte, solange der Server keine Kacheln liefert
/// (#469) – sonst sähe die leere Karte kaputt aus. Gehört in jede Karte,
/// die [kartenkacheln] zeigt.
class Kartenhinweis extends StatelessWidget {
  const Kartenhinweis({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sitzung,
    builder: (context, _) => sitzung.kartenUeberServer
        ? const SizedBox.shrink()
        : Hinweisband(AppTexte.of(context).karteNurUeberServer),
  );
}

/// Ein kurzer Hinweis oben mittig über einer Karte oder Landschaft. Er
/// nimmt keine Berührung an, damit die Karte darunter bedienbar bleibt.
class Hinweisband extends StatelessWidget {
  const Hinweisband(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final farben = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Material(
            color: farben.surface.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 16,
                    color: farben.onSurface,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      text,
                      style: TextStyle(fontSize: 12, color: farben.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _dunkleKarte = <double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0, //
];
