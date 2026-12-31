import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/listenangaben.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/listengliederung.dart';
import 'package:kern/services/sortierung.dart';
import 'package:teilen_ui/geteilte_alben.dart';

import '../l10n/app_localizations.dart';
import '../lokal/ungesichert.dart';
import '../partnerfotos.dart';
import '../sicherung/dienst.dart';
import '../sitzung.dart';
import 'ansichtsleiste.dart';
import 'erinnerungen.dart';
import 'jahresende.dart';
import 'listenvorrat.dart';
import 'raster.dart';
import 'sicherung.dart';

/// Die Zeilen der Zeitleiste samt denen vom Telefon und der Partner
/// (siehe [_ZeitleisteState._mische]).
typedef _Mischung = ({
  ({List<Rasterzeile> zeilen, Map<String, LokaleAufnahme> lokal}) gemischt,
  ({List<Rasterzeile> zeilen, Map<String, Partnerfoto> partner}) mitPartnern,
});

/// Alle Aufnahmen, neueste zuerst, nach Tagen – die vom Server und
/// dazwischen die, die nur auf dem Telefon liegen (Issue #127). Darüber
/// die Ansichtsleiste (Issue #194): andere Reihenfolgen, Form, Grösse.
class Zeitleiste extends StatefulWidget {
  const Zeitleiste({super.key, required this.sitzung, this.nachOben});

  final Sitzung sitzung;

  /// Zählt hoch, wenn die Zeitleiste zu den neuesten zurück soll.
  final Listenable? nachOben;

  @override
  State<Zeitleiste> createState() => _ZeitleisteState();
}

class _ZeitleisteState extends State<Zeitleiste> {
  Sitzung get sitzung => widget.sitzung;

  // Der Strom bleibt, bis sich die Reihenfolge ändert – nicht bei jedem
  // Aufbau ein neues Abo.
  late var _sortierung = sitzung.sortierung;
  late var _strom = _neuerStrom();

  Stream<List<Rasterzeile>> _neuerStrom() =>
      sitzung.db.watchRasterzeilen(sortierung: _sortierung);

  // Die Liste (Issue #195): Ansicht, Gliederung und Spalten, wie zuletzt
  // gebaut – ein Neubau nur, wenn sich eins davon ändert.
  late var _alsListe = sitzung.alsListe;
  late var _gliederung = sitzung.gliederung;
  late var _spalten = sitzung.listenspalten.alsText();

  // Die Angaben, die die Liste über die Rasterzeile hinaus zeigt – nur für
  // die Zeilen, die sie gerade zeigt (#653).
  late final _vorrat = Listenvorrat((ids) => sitzung.db.listenangaben(ids));

  // Die Kameramodelle für die Gliederung nach Kamera – für genau die
  // Liste, für die sie geholt wurden.
  Map<String, String> _kameras = const {};
  List<Rasterzeile>? _kamerasFuer;
  List<Rasterzeile>? _kamerasHolt;

  void _sitzungGeaendert() {
    final s = sitzung;
    final spalten = s.listenspalten.alsText();
    final sortierung = s.sortierung != _sortierung;
    if (!sortierung &&
        s.alsListe == _alsListe &&
        s.gliederung == _gliederung &&
        spalten == _spalten) {
      return;
    }
    setState(() {
      _alsListe = s.alsListe;
      _gliederung = s.gliederung;
      _spalten = spalten;
      if (sortierung) {
        _sortierung = s.sortierung;
        _strom = _neuerStrom();
      }
    });
  }

  /// Nach Kamera braucht die Liste das Modell jeder Zeile: eine schmale
  /// Abfrage nur dieser Spalte, einmal je Liste (#653).
  void _holeKameras(List<Rasterzeile> zeilen) {
    if (identical(zeilen, _kamerasFuer) || identical(zeilen, _kamerasHolt)) {
      return;
    }
    _kamerasHolt = zeilen;
    sitzung.db.kameramodelle().then((k) {
      if (!mounted || !identical(_kamerasHolt, zeilen)) return;
      setState(() {
        _kameras = k;
        _kamerasFuer = zeilen;
      });
    });
  }

  /// Nach Kamera: die Gruppen alphabetisch, ohne Angabe am Ende, darin die
  /// Reihenfolge wie geholt – dieselbe Regel wie am Rechner.
  List<Rasterzeile> _nachKamera(List<Rasterzeile> zeilen) {
    final gruppen = <String, List<Rasterzeile>>{};
    for (final z in zeilen) {
      final k = kamerabezeichnungAus(z.cameraMake, _kameras[z.id]) ?? '';
      gruppen.putIfAbsent(k, () => []).add(z);
    }
    final schluessel = gruppen.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty) return 1;
        if (b.isEmpty) return -1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    return [for (final k in schluessel) ...gruppen[k]!];
  }

  List<Rasterzeile>? _kameraVon;
  Map<String, String>? _kameraMit;
  List<Rasterzeile> _kameraListe = const [];

  /// Die Zeilen vom Server, dazwischen die nur auf dem Telefon und die der
  /// Partner – neu gemischt nur, wenn eine der drei Listen neu ist (#637).
  ///
  /// **Warum.** Die Sicherung meldet beim Hochladen bis zu fünfmal je
  /// Sekunde, ohne dass sich an den Aufnahmen etwas ändert. Jedes Mal
  /// entstand sonst eine neue Liste, und das Raster erkennt eine neue
  /// Liste an ihrer Identität: Es rechnete seine Tage, die Liste ihre
  /// Köpfe und Zeilen jedes Mal ganz neu.
  _Mischung _mische(
    List<Rasterzeile> server,
    List<LokaleAufnahme> lokal,
    List<Partnerfoto> partner,
  ) {
    final alt = _mischung;
    if (alt != null &&
        identical(server, _mischungServer) &&
        identical(lokal, _mischungLokal) &&
        identical(partner, _mischungPartner)) {
      return alt;
    }
    final gemischt = mischeMitServer(server, lokal);
    _mischungServer = server;
    _mischungLokal = lokal;
    _mischungPartner = partner;
    return _mischung = (
      gemischt: gemischt,
      mitPartnern: mischeMitPartnern(gemischt.zeilen, partner),
    );
  }

  List<Rasterzeile>? _mischungServer;
  List<LokaleAufnahme>? _mischungLokal;
  List<Partnerfoto>? _mischungPartner;
  _Mischung? _mischung;

  @override
  void initState() {
    super.initState();
    sitzung.addListener(_sitzungGeaendert);
  }

  @override
  void dispose() {
    sitzung.removeListener(_sitzungGeaendert);
    _vorrat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Rasterzeile>>(
    stream: _strom,
    builder: (context, snap) {
      final server = snap.data;
      if (server == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final d = sitzung.sicherung;
      return ListenableBuilder(
        listenable: Listenable.merge([?d, sitzung.partnerfotos]),
        builder: (context, _) {
          final t = AppTexte.of(context);
          // Was nur auf dem Telefon liegt, steht nach seinem Datum
          // dazwischen – das geht nur in der gewohnten Reihenfolge. Ebenso
          // die Fotos von Partnern (#299).
          final mischen = _sortierung == rastersortierungVorgabe;
          final lokal = mischen
              ? d?.ungesichert ?? const <LokaleAufnahme>[]
              : const <LokaleAufnahme>[];
          final (:gemischt, :mitPartnern) = _mische(
            server,
            lokal,
            mischen ? sitzung.partnerfotos.value : const <Partnerfoto>[],
          );
          var zeilen = mitPartnern.zeilen;
          final nachDatum = nachAufnahmedatum(_sortierung);
          final gliederung = nachDatum ? _gliederung : ListenGruppierung.keine;
          if (_alsListe) {
            _vorrat.neueListe(server);
            if (gliederung == ListenGruppierung.kamera) {
              _holeKameras(server);
              if (!identical(_kameraVon, zeilen) ||
                  !identical(_kameraMit, _kameras)) {
                _kameraListe = _nachKamera(zeilen);
                _kameraVon = zeilen;
                _kameraMit = _kameras;
              }
              zeilen = _kameraListe;
            }
          }
          return RefreshIndicator(
            onRefresh: () async {
              try {
                await sitzung.gleicheAb();
              } on Exception {
                // Was nicht klappt – kein Netz, abgemeldet –, sagt die
                // Leiste oben. Der Fehler ging hier sonst ungefangen
                // verloren.
              }
              await d?.zaehleUngesicherte();
            },
            child: zeilen.isEmpty
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          t.zeitleisteLeer,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  )
                : AufnahmenRaster(
                    sitzung: sitzung,
                    zeilen: zeilen,
                    tagestitel: sitzung.tagestitel,
                    lokal: gemischt.lokal,
                    partner: mitPartnern.partner,
                    nachTagen: nachDatum,
                    nachOben: widget.nachOben,
                    liste: _alsListe
                        ? Listenansicht(
                            angaben: _vorrat,
                            kameras: _kameras,
                            gliederung: gliederung,
                            spalten: sitzung.listenspalten,
                          )
                        : null,
                    kopf: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (lokal.isNotEmpty && d != null)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.cloud_off_outlined),
                            title: Text(t.lokalAnzahl(lokal.length)),
                            // Was gerade geschieht oder worauf es wartet –
                            // sonst sah ein Tipp auf „Jetzt sichern“ aus,
                            // als täte er nichts (#204).
                            subtitle: switch ((d.laeuft, d.wartegrund)) {
                              (true, _) => Text(
                                switch (d.fortschritt?.datei) {
                                  final f? => t.sicherungLaedt(f),
                                  null => t.sicherungLaeuft,
                                },
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              (_, Wartegrund.wlan) => Text(
                                t.sicherungWartetWlan,
                              ),
                              (_, Wartegrund.netz) => Text(
                                t.sicherungWartetNetz,
                              ),
                              (_, Wartegrund.hintergrund) => Text(
                                t.sicherungImHintergrund,
                              ),
                              (_, Wartegrund.serverVoll) => Text(
                                t.sicherungServerVoll,
                              ),
                              (_, Wartegrund.kontingentVoll) => Text(
                                t.sicherungKontingentVoll,
                              ),
                              (_, Wartegrund.server) => Text(
                                t.sicherungServerWeg,
                              ),
                              _ => null,
                            },
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    Sicherungsseite(dienst: d, db: sitzung.db),
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: d.laeuft
                                  ? null
                                  : () => jetztSichern(
                                      context,
                                      d,
                                      db: sitzung.db,
                                    ),
                              child: Text(t.lokalJetztSichern),
                            ),
                          ),
                        // Wer Zugang zur Bibliothek verlangt (#300).
                        if (sitzung.abgleich?.verbindung case final v?)
                          NachlassHinweis(
                            verbindung: v,
                            imHintergrundAnhalten: true,
                          ),
                        // Zum Jahresende das Jahr (#684), darunter die
                        // Erinnerungen von heute.
                        JahresendKarte(sitzung: sitzung),
                        Erinnerungsstreifen(
                          sitzung: sitzung,
                          stand: server.length,
                        ),
                        Ansichtsleiste(sitzung: sitzung),
                      ],
                    ),
                  ),
          );
        },
      );
    },
  );
}
