import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:kern/services/kalendertermine.dart' show Tagestitel;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:kern/db/database.dart' show AlbumData;
import 'package:kern/db/listenangaben.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/bildreihen.dart';
import 'package:kern/services/groessentext.dart';
import 'package:kern/services/listengliederung.dart';
import 'package:kern/services/listenspalten.dart';
import 'package:kern/services/rasterstufen.dart';
import 'package:teilen_ui/geteilte_alben.dart';

import '../bilder.dart';
import '../formate.dart' show datierungstext;
import '../l10n/app_localizations.dart';
import '../lokal/lokalbetrachter.dart';
import '../lokal/ungesichert.dart';
import '../partnerfotos.dart';
import '../sitzung.dart';
import 'auswahl.dart';
import 'betrachter.dart';
import 'geteilt_handy.dart';
import 'listenvorrat.dart';
import 'markieren.dart';

/// Aufnahmen als Raster – auf Wunsch nach Monaten und Tagen gegliedert,
/// wie in der Zeitleiste. Ein Tipp öffnet den Betrachter mit genau dieser
/// Liste.
///
/// Ausgewählt wird wie in Immich: langes Drücken wählt eine Aufnahme, und
/// wer danach den Finger weiterzieht, nimmt alles bis dorthin mit. Ein
/// Tipp auf das Datum wählt den ganzen Tag. Solange etwas gewählt ist,
/// sammelt jeder Tipp weitere ein, und unten erscheint das Blatt mit den
/// Aktionen (Issue #128).
/// Was die Liste statt der Kacheln zeigt (Issue #195): die Angaben je
/// Aufnahme, wonach gegliedert und welche Spalten.
class Listenansicht {
  const Listenansicht({
    required this.angaben,
    required this.gliederung,
    required this.spalten,
    this.kameras = const {},
  });

  /// Die Angaben je Zeile, geholt erst für die, die zu sehen sind (#653).
  final Listenvorrat angaben;
  final ListenGruppierung gliederung;
  final Listenspaltenwahl spalten;

  /// Das Kameramodell aller Zeilen – nur für die Gliederung nach Kamera,
  /// die es für jede braucht (`kameramodelle` im Kern).
  final Map<String, String> kameras;
}

class AufnahmenRaster extends StatefulWidget {
  const AufnahmenRaster({
    super.key,
    required this.sitzung,
    required this.zeilen,
    this.nachTagen = false,
    this.kopf,
    this.lokal = const {},
    this.partner = const {},
    this.papierkorb = false,
    this.liste,
    this.nachOben,
    this.album,
    this.tagestitel,
  });

  /// Die Namen der Tage aus dem Familienkalender (#763), hinter dem Datum
  /// im Tageskopf – in der Zeitleiste, nicht in einem Album.
  final ValueListenable<Tagestitel>? tagestitel;

  /// Das Album, das dieses Raster zeigt (#538) – das Auswahlblatt nimmt
  /// dann auch daraus und setzt das Titelbild.
  final AlbumData? album;

  /// Meldet sich, wenn das Raster an den Anfang zurück soll (ein Tipp auf
  /// „Fotos“) – sanft, wie am Rechner.
  final Listenable? nachOben;

  /// Statt Kacheln eine Liste (Issue #195) – wie am Rechner und im
  /// Browser. Auswahl, Ziehen und Betrachter bleiben dieselben.
  final Listenansicht? liste;

  /// Die Aufnahmen liegen im Papierkorb: Das Blatt holt zurück, statt
  /// wegzuwerfen, und der Betrachter ebenso.
  final bool papierkorb;

  final Sitzung sitzung;
  final List<Rasterzeile> zeilen;
  final bool nachTagen;

  /// Zeilen aus [zeilen], die nur auf dem Telefon liegen (Issue #127),
  /// nach ihrer Kennung – sie zeigen die Fotomediathek, nicht die
  /// Bibliothek, und lassen sich nicht auswählen.
  final Map<String, LokaleAufnahme> lokal;

  /// Zeilen aus [zeilen] aus der Bibliothek eines Partners (#299) – nur
  /// zum Ansehen, nicht wählbar, geöffnet im Betrachter der geteilten
  /// Alben.
  final Map<String, Partnerfoto> partner;

  /// Etwas über dem Raster (z. B. das Suchfeld), das mitscrollt.
  final Widget? kopf;

  @override
  State<AufnahmenRaster> createState() => _AufnahmenRasterState();
}

/// Die Marke an jeder Kachel: Über sie findet das Ziehen heraus, welche
/// Kachel gerade unter dem Finger liegt.
class _Kachelmarke {
  const _Kachelmarke(this.index);
  final int index;
}

class _AufnahmenRasterState extends State<AufnahmenRaster> {
  /// Zwei Finger auseinander: weniger, grössere Kacheln; zusammen: mehr.
  /// Die Zahl gilt für dieses Gerät und bleibt (siehe Sitzung) – gemeint
  /// für ein Telefon hochkant; wie viele es bei der Breite gerade sind,
  /// sagt [_spalten].
  late var _gewaehlt = widget.sitzung.rasterspalten;
  static const _wenigsteSpalten = 2, _meisteSpalten = 6;

  /// Die Spalten bei der Breite, mit der zuletzt gebaut wurde (#539).
  late var _spalten = _gewaehlt;

  // Form und Gliederung wie in der Ansichtsleiste gewählt (Issue #194) –
  // für jedes Raster dieses Geräts, wie im Browser.
  late var _reihen = widget.sitzung.form == Zeitleistenform.reihen;
  late var _nurMonate = widget.sitzung.nurMonate;

  void _sitzungGeaendert() {
    final s = widget.sitzung;
    final reihen = s.form == Zeitleistenform.reihen;
    if (reihen != _reihen || s.nurMonate != _nurMonate) {
      setState(() {
        _reihen = reihen;
        _nurMonate = s.nurMonate;
      });
    }
    // Die Knöpfe der Leiste; während zwei Finger ziehen, gilt das Ziehen.
    if (s.rasterspalten != _gewaehlt && _kneifer.length < 2) {
      _setzeSpalten(s.rasterspalten);
    }
  }

  final _kneifer = <int, Offset>{};
  double? _startAbstand;
  var _startSpalten = Sitzung.spaltenVorgabe;

  // Die Bildlaufleiste rechts: erscheint beim Rollen, verschwindet nach
  // einer Pause; beim Ziehen zeigt sie den Monat oben im Bild. Eigene
  // Benachrichtiger statt setState – siehe [_auswahlStand].
  final _leisteSichtbar = ValueNotifier(false);
  final _leisteGezogen = ValueNotifier(false);
  Timer? _leisteAus;
  final _leisteText = ValueNotifier<String?>(null);

  /// Ob sich das Raster rollen lässt – für den Regler der Bedienhilfe; der
  /// Controller meldet nur Bewegungen, nicht die erste Länge.
  final _rollbar = ValueNotifier(false);

  /// Wo im Raster jeder Monat beginnt, gemessen ab dem Anfang der Liste
  /// unter [AufnahmenRaster.kopf] (#278): für die Jahreszahlen an der
  /// Leiste und den Monat beim Ziehen. Die Höhen stehen fest (siehe
  /// [_baue]), die Stellen sind also genau. Leer ohne Monatsköpfe – dann
  /// sucht [_monatOben] wie bisher.
  List<({double ab, DateTime monat})> _monatsmarken = const [];
  Object? _markenFuer;
  final _kopf = GlobalKey();

  /// Der Monat, über dem der Finger zuletzt stand – an jeder Grenze tippt
  /// es einmal spürbar.
  DateTime? _gezogenerMonat;

  /// Wie nah am oberen oder unteren Rand der Finger beim Ziehen stehen
  /// muss, damit das Raster von selbst weiterrollt.
  static const _rollrand = 72.0;

  final _auswahl = <String>{};

  /// Zählt jede Änderung an [_auswahl]. Kacheln, Tagesköpfe und das Blatt
  /// hören darauf; neu gebaut wird nur, was gerade zu sehen ist.
  ///
  /// **Vorher baute jede Änderung das ganze Raster.** Ein Tipp auf einen
  /// Tag, jeder Schritt beim Ziehen und jedes Ein- und Ausblenden der
  /// Bildlaufleiste gruppierte alle Aufnahmen neu nach Tagen und legte für
  /// jeden Tag einen Kopf an – bei 8000 Aufnahmen im Test gut eine halbe
  /// Sekunde je Tipp.
  final _auswahlStand = ValueNotifier(0);

  /// Die Tage von [AufnahmenRaster.zeilen], einmal je Liste gerechnet –
  /// erkannt an der Liste selbst und ihrer Länge.
  List<_Tag> _tageCache = const [];
  List<Rasterzeile>? _tageFuer;
  var _tageLaenge = -1;
  bool? _tageJeMonat;

  List<_Tag> _tageVon(List<Rasterzeile> zeilen) {
    // Ohne Gliederung (bündige Reihen ausserhalb der Zeitleiste) ist die
    // ganze Liste eine Gruppe.
    final jeMonat = widget.nachTagen ? _nurMonate : null;
    if (!identical(zeilen, _tageFuer) ||
        zeilen.length != _tageLaenge ||
        jeMonat != _tageJeMonat) {
      _tageCache = jeMonat == null
          ? [
              if (zeilen.isNotEmpty)
                (tag: DateTime(0), von: 0, bis: zeilen.length),
            ]
          : _tage(zeilen, jeMonat: jeMonat);
      _tageFuer = zeilen;
      _tageLaenge = zeilen.length;
      _tageJeMonat = jeMonat;
    }
    return _tageCache;
  }

  /// Die Zeilen der Liste nach Tagen – Monatsköpfe, Tagesköpfe und
  /// Kachelreihen –, neu nur für neue Tage oder eine andere Spaltenzahl.
  List<_Eintrag> _eintraege = const [];
  List<_Tag>? _eintraegeFuer;
  Object? _eintraegeSchluessel;

  /// [breite] zählt nur bei bündigen Reihen: Dort hängt die Aufteilung an
  /// ihr, bei Quadraten nur die Höhe.
  List<_Eintrag> _eintraegeVon(List<_Tag> tage, double breite) {
    final schluessel = (
      _spalten,
      _reihen,
      _nurMonate,
      widget.nachTagen,
      _reihen ? breite : 0.0,
    );
    if (!identical(tage, _eintraegeFuer) ||
        schluessel != _eintraegeSchluessel) {
      final liste = <_Eintrag>[];
      DateTime? monat;
      // Die Reihenhöhe: so hoch, wie eine quadratische Kachel breit wäre –
      // Grösser und Kleiner wirken in beiden Formen gleich (wie am Rechner).
      final zielhoehe = (breite - 2 * (_spalten - 1)) / _spalten;
      for (var t = 0; t < tage.length; t++) {
        final (:tag, :von, :bis) = tage[t];
        if (widget.nachTagen) {
          // Ein Monatskopf über dem ersten Tag jedes Monats, wie in Immich –
          // die Tage darunter brauchen dann kein Jahr mehr.
          final dieserMonat = DateTime(tag.year, tag.month);
          if (dieserMonat != monat) {
            monat = dieserMonat;
            liste.add((art: _Art.monat, tag: t, von: von, reihe: null));
          }
          if (!_nurMonate) {
            liste.add((art: _Art.tag, tag: t, von: von, reihe: null));
          }
        }
        if (_reihen) {
          for (final r in bildreihen(
            seitenverhaeltnisse: [
              for (var i = von; i < bis; i++)
                seitenverhaeltnisVon(widget.zeilen[i]),
            ],
            breite: breite,
            zielhoehe: zielhoehe,
            abstand: 2,
          )) {
            liste.add((art: _Art.reihe, tag: t, von: von, reihe: r));
          }
        } else {
          for (var i = von; i < bis; i += _spalten) {
            liste.add((art: _Art.reihe, tag: t, von: i, reihe: null));
          }
        }
      }
      _eintraege = liste;
      _eintraegeFuer = tage;
      _eintraegeSchluessel = schluessel;
    }
    return _eintraege;
  }

  final _scroll = ScrollController();
  final _flaeche = GlobalKey();

  // Das Ziehen nach langem Druck: von der ersten Kachel bis zu der unter
  // dem Finger wird gewählt – oder abgewählt, wenn die erste schon gewählt
  // war. Was vorher gewählt war, bleibt davon unberührt.
  int? _anker;
  int? _letzter;
  var _ziehWaehlt = true;
  var _vorDemZiehen = const <String>{};
  Offset? _finger;
  Timer? _rollen;

  bool get _waehlt => _auswahl.isNotEmpty;

  /// Ändert die Auswahl. Ein ganzer Neubau nur, wenn das Wählen damit
  /// beginnt oder endet (Kreise an den Kacheln, das Blatt unten).
  void _aendereAuswahl(VoidCallback aenderung) {
    final vorher = _waehlt;
    aenderung();
    _auswahlStand.value++;
    if (_waehlt != vorher) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_gerollt);
    widget.sitzung.addListener(_sitzungGeaendert);
    widget.nachOben?.addListener(_nachOben);
  }

  void _nachOben() {
    if (!mounted || !_scroll.hasClients || _scroll.offset <= 0) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    widget.sitzung.removeListener(_sitzungGeaendert);
    widget.nachOben?.removeListener(_nachOben);
    _rollen?.cancel();
    _leisteAus?.cancel();
    _scroll.dispose();
    _auswahlStand.dispose();
    _leisteSichtbar.dispose();
    _leisteGezogen.dispose();
    _leisteText.dispose();
    _rollbar.dispose();
    super.dispose();
  }

  // --- Zwei Finger ---------------------------------------------------------

  double _abstand() {
    final f = _kneifer.values.toList();
    return (f[0] - f[1]).distance;
  }

  void _fingerAb(PointerDownEvent e) {
    _kneifer[e.pointer] = e.position;
    if (_kneifer.length == 2) {
      _startAbstand = _abstand();
      _startSpalten = _gewaehlt;
    }
  }

  void _fingerZug(PointerMoveEvent e) {
    if (!_kneifer.containsKey(e.pointer)) return;
    _kneifer[e.pointer] = e.position;
    final start = _startAbstand;
    if (_kneifer.length != 2 || start == null || start < 30) return;
    final ziel = (_startSpalten / (_abstand() / start)).round().clamp(
      _wenigsteSpalten,
      _meisteSpalten,
    );
    if (ziel != _gewaehlt) {
      HapticFeedback.selectionClick();
      _setzeSpalten(ziel);
    }
  }

  void _fingerWeg(PointerEvent e) {
    _kneifer.remove(e.pointer);
    if (_kneifer.length < 2 && _startAbstand != null) {
      _startAbstand = null;
      unawaited(widget.sitzung.setzeRasterspalten(_gewaehlt));
    }
  }

  /// Neue Spaltenzahl – und ungefähr dieselbe Stelle im Raster danach.
  void _setzeSpalten(int n) {
    final pos = _scroll.hasClients ? _scroll.position : null;
    final anteil = pos == null || pos.maxScrollExtent <= 0
        ? 0.0
        : pos.pixels / pos.maxScrollExtent;
    setState(() => _gewaehlt = n);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      _scroll.jumpTo(
        (anteil * p.maxScrollExtent).clamp(
          p.minScrollExtent,
          p.maxScrollExtent,
        ),
      );
    });
  }

  // --- Bildlaufleiste ------------------------------------------------------

  void _gerollt() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    // Kurze Listen brauchen keine.
    if (pos.maxScrollExtent < pos.viewportDimension * 2) return;
    _leisteSichtbar.value = true;
    _leisteAus?.cancel();
    if (!_leisteGezogen.value) {
      _leisteAus = Timer(const Duration(milliseconds: 1500), () {
        if (mounted && !_leisteGezogen.value) _leisteSichtbar.value = false;
      });
    }
  }

  double _kopfHoehe() {
    final box = _kopf.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0;
  }

  /// Der Monat ganz oben bei [pixel] nach [_monatsmarken], oder `null`.
  DateTime? _monatBei(double pixel) {
    final marken = _monatsmarken;
    if (marken.isEmpty) return null;
    final y = pixel - _kopfHoehe() + 1;
    var unten = 0, oben = marken.length - 1;
    if (y < marken.first.ab) return marken.first.monat;
    while (unten < oben) {
      final mitte = (unten + oben + 1) >> 1;
      if (marken[mitte].ab <= y) {
        unten = mitte;
      } else {
        oben = mitte - 1;
      }
    }
    return marken[unten].monat;
  }

  /// Der Monat der obersten sichtbaren Kachel.
  String? _monatOben() {
    final box = _flaeche.currentContext?.findRenderObject();
    if (box is! RenderBox) return null;
    for (var y = 8.0; y < 240; y += 24) {
      final i = _indexBei(box.localToGlobal(Offset(24, y)));
      if (i != null) {
        final sprache = Localizations.localeOf(context).toLanguageTag();
        return DateFormat.yMMMM(
          sprache,
        ).format(widget.zeilen[i].fileCreatedAt.toLocal());
      }
    }
    return null;
  }

  /// Der Monat bei [pixel], für die Ansage. Ohne Monatsköpfe geschätzt
  /// aus dem Anteil am Raster: [_monatOben] prüft Treffer und darf beim
  /// Bauen nicht laufen.
  String? _monatText(ScrollPosition pos, double pixel) {
    var m = _monatBei(pixel);
    final n = widget.zeilen.length;
    if (m == null && n > 0) {
      final gesamt = pos.maxScrollExtent + pos.viewportDimension;
      final i = (pixel / gesamt * n).floor().clamp(0, n - 1);
      m = widget.zeilen[i].fileCreatedAt.toLocal();
    }
    if (m == null) return null;
    final sprache = Localizations.localeOf(context).toLanguageTag();
    return DateFormat.yMMMM(sprache).format(m);
  }

  /// Wohin ein Monat weiter ([richtung] 1) oder zurück (-1) führt – ohne
  /// Monatsköpfe eine Bildschirmhöhe.
  double _sprungziel(ScrollPosition pos, int richtung) {
    final kopf = _kopfHoehe();
    final y = pos.pixels - kopf;
    double? ziel;
    final marken = _monatsmarken;
    if (marken.isNotEmpty) {
      if (richtung > 0) {
        ziel = marken.where((m) => m.ab > y + 1).firstOrNull?.ab;
      } else {
        ziel = marken
            .lastWhere(
              (m) => m.ab < y - 1,
              orElse: () => (ab: -kopf, monat: marken.first.monat),
            )
            .ab;
      }
      if (ziel != null) ziel += kopf;
    }
    ziel ??= pos.pixels + richtung * pos.viewportDimension * 0.9;
    return ziel.clamp(pos.minScrollExtent, pos.maxScrollExtent);
  }

  void _springe(int richtung) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_sprungziel(_scroll.position, richtung));
    _gerollt();
  }

  Widget _leistenregler() => ListenableBuilder(
    listenable: Listenable.merge([_scroll, _rollbar]),
    builder: (context, _) {
      final pos = _scroll.hasClients ? _scroll.position : null;
      if (!_rollbar.value ||
          pos == null ||
          !pos.hasContentDimensions ||
          pos.maxScrollExtent <= 0) {
        return const SizedBox.shrink();
      }
      final jetzt = _monatText(pos, pos.pixels) ?? '';
      final weiter = pos.pixels < pos.maxScrollExtent;
      final zurueck = pos.pixels > pos.minScrollExtent;
      // Der Monat nach dem Sprung – leer darf er neben einem Wert nicht
      // sein.
      String nach(int r) => _monatText(pos, _sprungziel(pos, r)) ?? jetzt;
      return Semantics(
        container: true,
        slider: true,
        label: AppTexte.of(context).bildlaufleiste,
        value: jetzt,
        increasedValue: weiter ? nach(1) : null,
        decreasedValue: zurueck ? nach(-1) : null,
        onIncrease: weiter ? () => _springe(1) : null,
        onDecrease: zurueck ? () => _springe(-1) : null,
        child: const SizedBox.expand(),
      );
    },
  );

  Widget _bildlaufleiste() => ListenableBuilder(
    listenable: Listenable.merge([
      _scroll,
      _leisteSichtbar,
      _leisteGezogen,
      _leisteText,
    ]),
    builder: (context, _) => LayoutBuilder(
      builder: (context, c) {
        const griff = 44.0;
        final farben = Theme.of(context).colorScheme;
        final pos = _scroll.hasClients ? _scroll.position : null;
        final max = pos?.maxScrollExtent ?? 0;
        final spielraum = c.maxHeight - griff;
        final anteil = pos == null || max <= 0
            ? 0.0
            : (pos.pixels / max).clamp(0.0, 1.0);
        final oben = anteil * spielraum;
        final sprache = Localizations.localeOf(context).toLanguageTag();
        void ziehe(Offset global) {
          final box = context.findRenderObject();
          if (box is! RenderBox || pos == null || max <= 0) return;
          final y = box.globalToLocal(global).dy;
          final a = ((y - griff / 2) / spielraum).clamp(0.0, 1.0);
          _scroll.jumpTo(a * max);
          final monat = _monatBei(a * max);
          if (monat == null) {
            _leisteText.value = _monatOben();
            return;
          }
          if (monat != _gezogenerMonat) {
            if (_gezogenerMonat != null) HapticFeedback.selectionClick();
            _gezogenerMonat = monat;
          }
          _leisteText.value = DateFormat.yMMMM(sprache).format(monat);
        }

        // Beim Ziehen die Jahre an ihrer Stelle auf der Leiste – wie am
        // Rechner (timeline_scrubber.dart), nur ohne Monatspunkte: Auf
        // dem Telefon trifft man sie mit dem Daumen ohnehin nicht. Nah am
        // Griff steht keine, dort steht schon der Monat.
        final jahre = <Widget>[];
        if (_leisteGezogen.value && max > 0) {
          final kopf = _kopfHoehe();
          final griffMitte = oben + griff / 2;
          double? zuletzt;
          int? jahr;
          for (final m in _monatsmarken) {
            if (m.monat.year == jahr) continue;
            jahr = m.monat.year;
            final y =
                ((kopf + m.ab) / max).clamp(0.0, 1.0) * spielraum + griff / 2;
            if (zuletzt != null && (y - zuletzt).abs() < 20) continue;
            if ((y - griffMitte).abs() < 26) continue;
            zuletzt = y;
            jahre.add(
              Positioned(
                key: ValueKey('jahr$jahr'),
                right: 46,
                top: y - 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: farben.surfaceContainerHighest.withValues(
                      alpha: 0.9,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$jahr',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: farben.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            );
          }
        }

        final text = _leisteText.value;
        final sichtbar = _leisteSichtbar.value || _leisteGezogen.value;
        return IgnorePointer(
          ignoring: !sichtbar,
          child: AnimatedOpacity(
            opacity: sichtbar ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Stack(
              children: [
                ...jahre,
                if (_leisteGezogen.value && text != null)
                  Positioned(
                    right: 52,
                    top: oben + 6,
                    child: Material(
                      color: farben.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          text,
                          style: TextStyle(
                            color: farben.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                // Mit Schlüssel: Erscheinen davor Blase und Jahre, rückt der
                // Griff in der Liste nach hinten. Ohne Schlüssel baute
                // Flutter ihn dann neu – und der laufende Zug riss ab.
                Positioned(
                  key: const ValueKey('griff'),
                  right: 0,
                  top: oben,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (d) {
                      _leisteAus?.cancel();
                      HapticFeedback.selectionClick();
                      _leisteGezogen.value = true;
                      ziehe(d.globalPosition);
                    },
                    onVerticalDragUpdate: (d) => ziehe(d.globalPosition),
                    onVerticalDragEnd: (_) {
                      _leisteGezogen.value = false;
                      _leisteText.value = null;
                      _gezogenerMonat = null;
                      _gerollt();
                    },
                    child: Container(
                      key: const ValueKey('bildlaufleiste'),
                      width: 40,
                      height: griff,
                      decoration: BoxDecoration(
                        color: farben.surfaceContainerHighest,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(22),
                        ),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4),
                        ],
                      ),
                      child: Icon(
                        Icons.unfold_more,
                        size: 20,
                        color: farben.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  void didUpdateWidget(AufnahmenRaster alt) {
    super.didUpdateWidget(alt);
    if (alt.nachOben != widget.nachOben) {
      alt.nachOben?.removeListener(_nachOben);
      widget.nachOben?.addListener(_nachOben);
    }
    // Was aus der Liste verschwand (Papierkorb, anderer Filter), ist auch
    // nicht mehr ausgewählt.
    final da = {for (final z in widget.zeilen) z.id};
    _auswahl.removeWhere((id) => !da.contains(id));
    if (_anker != null && _anker! >= widget.zeilen.length) _ziehEnde();
  }

  void _oeffne(int index) {
    final z = widget.zeilen[index];
    final l = widget.lokal[z.id];
    final f = widget.partner[z.id];
    final zugang = f == null ? null : teilungszugang(widget.sitzung);
    if (f != null) {
      if (zugang == null) return;
      // Nur die desselben Partners, in der Reihenfolge des Rasters.
      final seine = [
        for (final x in widget.zeilen)
          if (widget.partner[x.id] case final g?
              when g.bibliothek.partner == f.bibliothek.partner)
            g,
      ];
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GeteilterBetrachter(
            zugang: zugang,
            album: f.bibliothek,
            aufnahmen: [for (final g in seine) g.aufnahme],
            start: seine.indexOf(f),
          ),
        ),
      );
      return;
    }
    final Widget seite;
    if (l != null) {
      // Nur die vom Telefon, in der Reihenfolge des Rasters.
      final lokale = [for (final x in widget.zeilen) ?widget.lokal[x.id]];
      seite = Lokalbetrachter(
        sitzung: widget.sitzung,
        aufnahmen: lokale,
        start: lokale.indexOf(l),
      );
    } else {
      final server = [
        for (final x in widget.zeilen)
          if (!widget.lokal.containsKey(x.id) &&
              !widget.partner.containsKey(x.id))
            x,
      ];
      seite = Betrachter(
        sitzung: widget.sitzung,
        zeilen: server,
        start: server.indexWhere((x) => x.id == z.id),
        imPapierkorb: widget.papierkorb,
      );
    }
    Navigator.of(context).push(
      l != null
          ? MaterialPageRoute<void>(builder: (_) => seite)
          : betrachterWeg(seite),
    );
  }

  /// Was nur auf dem Telefon liegt, lässt sich nicht wählen – es gibt
  /// dafür keinen Befehl.
  bool _waehlbar(Rasterzeile z) =>
      !widget.lokal.containsKey(z.id) && !widget.partner.containsKey(z.id);

  void _schalte(String id) {
    if (widget.lokal.containsKey(id) || widget.partner.containsKey(id)) return;
    _aendereAuswahl(() {
      if (!_auswahl.remove(id)) _auswahl.add(id);
    });
  }

  List<String> _waehlbareIds(int von, int bis) => [
    for (var i = von; i < bis; i++)
      if (_waehlbar(widget.zeilen[i])) widget.zeilen[i].id,
  ];

  /// Der ganze Tag – sind schon alle gewählt, fallen sie wieder heraus.
  void _schalteTag(int von, int bis) {
    final ids = _waehlbareIds(von, bis);
    if (ids.isEmpty) return;
    HapticFeedback.selectionClick();
    _aendereAuswahl(() {
      if (ids.every(_auswahl.contains)) {
        _auswahl.removeAll(ids);
      } else {
        _auswahl.addAll(ids);
      }
    });
  }

  int? _indexBei(Offset global) {
    final box = _flaeche.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final ergebnis = BoxHitTestResult();
    box.hitTest(ergebnis, position: box.globalToLocal(global));
    for (final e in ergebnis.path) {
      final ziel = e.target;
      if (ziel is RenderMetaData && ziel.metaData is _Kachelmarke) {
        return (ziel.metaData as _Kachelmarke).index;
      }
    }
    return null;
  }

  void _ziehBeginn(int index) {
    final z = widget.zeilen[index];
    if (!_waehlbar(z)) return;
    HapticFeedback.selectionClick();
    _anker = index;
    _letzter = index;
    _ziehWaehlt = !_auswahl.contains(z.id);
    _vorDemZiehen = {..._auswahl};
    _wendeAn(index);
  }

  void _ziehWeiter(Offset global) {
    if (_anker == null) return;
    _finger = global;
    _folge(global);
    _pruefeRand();
  }

  void _folge(Offset global) {
    final i = _indexBei(global);
    if (i == null || i == _letzter) return;
    _letzter = i;
    HapticFeedback.selectionClick();
    _wendeAn(i);
  }

  void _wendeAn(int bis) {
    final anker = _anker!;
    final von = anker <= bis ? anker : bis;
    final zu = anker <= bis ? bis : anker;
    _aendereAuswahl(() {
      _auswahl
        ..clear()
        ..addAll(_vorDemZiehen);
      for (var i = von; i <= zu; i++) {
        final z = widget.zeilen[i];
        if (!_waehlbar(z)) continue;
        if (_ziehWaehlt) {
          _auswahl.add(z.id);
        } else {
          _auswahl.remove(z.id);
        }
      }
    });
  }

  void _ziehEnde() {
    _anker = null;
    _letzter = null;
    _finger = null;
    _rollen?.cancel();
    _rollen = null;
  }

  /// -1 oben am Rand, 1 unten, sonst 0.
  int _randRichtung() {
    final box = _flaeche.currentContext?.findRenderObject();
    final f = _finger;
    if (box is! RenderBox || f == null) return 0;
    final y = box.globalToLocal(f).dy;
    if (y < _rollrand) return -1;
    if (y > box.size.height - _rollrand) return 1;
    return 0;
  }

  /// Am Rand rollt das Raster weiter, solange der Finger dort steht, und
  /// die Auswahl wächst mit.
  void _pruefeRand() {
    if (_randRichtung() == 0) {
      _rollen?.cancel();
      _rollen = null;
      return;
    }
    _rollen ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final r = _randRichtung();
      final f = _finger;
      if (r == 0 || f == null || !_scroll.hasClients) {
        _rollen?.cancel();
        _rollen = null;
        return;
      }
      final pos = _scroll.position;
      final ziel = (pos.pixels + r * 14).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      if (ziel == pos.pixels) return;
      _scroll.jumpTo(ziel);
      _folge(f);
    });
  }

  /// Die Miniatur eines Fotos, das nicht in der Kopie liegt: vom Telefon
  /// oder von einem Partner.
  ImageProvider? _fremdesBild(Rasterzeile z) {
    if (widget.lokal[z.id] case final l?) return l.bild;
    final f = widget.partner[z.id];
    final v = widget.sitzung.abgleich?.verbindung;
    if (f == null || v == null) return null;
    return f.miniatur(v, widget.sitzung.paths.geteiltDir);
  }

  Widget _kachel(int i) {
    final z = widget.zeilen[i];
    final l = widget.lokal[z.id];
    final f = widget.partner[z.id];
    final farben = Theme.of(context).colorScheme;
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    void tippe() => _waehlt && _waehlbar(z) ? _schalte(z.id) : _oeffne(i);
    // Für VoiceOver und TalkBack (#540): eine Kachel ist ein Knopf mit
    // dem, was sie zeigt – vorher las die Bedienhilfe nichts oder nur die
    // Videolänge. Die Marken darin (Herz, Kreis, Ort) stehen im Text.
    final beschreibung = kachelbeschreibung(
      t,
      sprache,
      z,
      nurHier: l != null,
      von: f?.name,
    );
    return MetaData(
      metaData: _Kachelmarke(i),
      behavior: HitTestBehavior.opaque,
      child: ListenableBuilder(
        listenable: _auswahlStand,
        builder: (context, kind) => Semantics(
          container: true,
          excludeSemantics: true,
          button: true,
          image: true,
          label: beschreibung,
          selected: _waehlt && _waehlbar(z) ? _auswahl.contains(z.id) : null,
          onTap: tippe,
          // Lange drücken wählt – auch mit der Bedienhilfe.
          onLongPress: _waehlbar(z) && !_auswahl.contains(z.id)
              ? () => _schalte(z.id)
              : null,
          onLongPressHint: t.kachelWaehlen,
          child: kind,
        ),
        child: _kachelBild(i, z, l, f, farben, tippe),
      ),
    );
  }

  Widget _kachelBild(
    int i,
    Rasterzeile z,
    LokaleAufnahme? l,
    Partnerfoto? f,
    ColorScheme farben,
    VoidCallback tippe,
  ) {
    return GestureDetector(
      onTap: tippe,
      onLongPressStart: (_) => _ziehBeginn(i),
      onLongPressMoveUpdate: (d) => _ziehWeiter(d.globalPosition),
      onLongPressEnd: (_) => _ziehEnde(),
      child: ListenableBuilder(
        listenable: _auswahlStand,
        // Das Bild selbst bleibt beim Wählen, wie es ist.
        child: Miniatur(
          paths: widget.sitzung.paths,
          relativ: z.thumbnailRelativePath,
          bild: _fremdesBild(z),
          zeile: z,
          format: l == null,
          herz: !_waehlt,
          schaerfer: (kante) => schaerfereKachel(
            widget.sitzung.paths,
            widget.sitzung.abgleich?.verbindung,
            z,
            kante,
          ),
        ),
        builder: (context, bild) {
          final gewaehlt = _auswahl.contains(z.id);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Gewählt rückt die Kachel ein und rundet sich – wie in Immich.
              AnimatedPadding(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                padding: EdgeInsets.all(gewaehlt ? 10 : 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(gewaehlt ? 12 : 0),
                  child: bild,
                ),
              ),
              if (l != null)
                const Positioned(
                  right: 4,
                  top: 4,
                  child: Icon(
                    Icons.cloud_off_outlined,
                    color: Colors.white,
                    size: 18,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                  ),
                ),
              // Aus der Bibliothek eines Partners: sein Anfangsbuchstabe
              // oben links, wo sonst das Herz sitzt – wie im Browser.
              if (f != null && !_waehlt)
                Positioned(left: 4, top: 4, child: _Partnermarke(f.name)),
              if (_waehlt && _waehlbar(z))
                Positioned(
                  left: 4,
                  top: 4,
                  child: gewaehlt
                      ? DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_circle,
                            color: farben.primary,
                            size: 22,
                          ),
                        )
                      : const Icon(
                          Icons.circle_outlined,
                          color: Colors.white,
                          size: 22,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 4),
                          ],
                        ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Der Kopf eines Tages: das Datum und der Kreis, der den ganzen Tag
  /// wählt. Antippen lässt sich die ganze Zeile, nicht nur der Kreis.
  Widget _tageskopf(String datum, int von, int bis, {DateTime? tag}) =>
      ListenableBuilder(
        listenable: Listenable.merge([_auswahlStand, ?widget.tagestitel]),
        builder: (context, _) => _tageskopfInhalt(
          [
            datum,
            if (tag != null) ?widget.tagestitel?.value.fuer(tag),
          ].join(' · '),
          von,
          bis,
        ),
      );

  Widget _tageskopfInhalt(String datum, int von, int bis) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final ids = _waehlbareIds(von, bis);
    final alle = ids.isNotEmpty && ids.every(_auswahl.contains);
    // Datum und Kreis sind zusammen ein Knopf – die Bedienhilfe liest das
    // Datum und sagt dazu, was ein Tipp tut.
    return Semantics(
      button: ids.isNotEmpty,
      selected: alle,
      hint: ids.isEmpty
          ? null
          : alle
          ? t.auswahlTagAbwaehlen
          : t.auswahlTagWaehlen,
      child: InkWell(
        onTap: ids.isEmpty ? null : () => _schalteTag(von, bis),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  datum,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (ids.isNotEmpty)
                Icon(
                  alle ? Icons.check_circle : Icons.circle_outlined,
                  size: 22,
                  color: alle ? farben.primary : farben.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Eine Reihe Kacheln eines Tages, von [von] bis höchstens [bis] – so
  /// breit und mit denselben Abständen wie im [SliverGrid] von [_gitter].
  Widget _reihe(int von, int bis, bool letzte) => Padding(
    padding: EdgeInsets.only(bottom: letzte ? 0 : 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var c = 0; c < _spalten; c++) ...[
          if (c > 0) const SizedBox(width: 2),
          Expanded(
            child: von + c < bis ? _kachel(von + c) : const SizedBox.shrink(),
          ),
        ],
      ],
    ),
  );

  // --- Liste (Issue #195) --------------------------------------------------

  /// Die Köpfe und Zeilen der Liste ([listenEintraege]), einmal je Liste
  /// gerechnet (#637) – erkannt wie die Tage ([_tageVon]) an der Liste
  /// selbst und ihrer Länge, dazu an Gliederung und Sprache und, nach
  /// Kamera, an den Angaben.
  ///
  /// **Vorher rechnete jeder Neubau alle Zeilen durch**, je Aufnahme mit
  /// `toLocal()` und `DateFormat.format()` für den Kopf: beim Beginnen und
  /// Beenden einer Auswahl, beim Eintreffen der Angaben und bei jeder
  /// Meldung der Sicherung (beim Hochladen bis zu fünfmal je Sekunde). Bei
  /// 150.000 Aufnahmen ruckelte die Liste dabei.
  List<({String? kopf, int index})> _listeCache = const [];
  List<Rasterzeile>? _listeFuer;
  Object? _listeSchluessel;

  List<({String? kopf, int index})> _listenEintraegeVon(
    Listenansicht l,
    String sprache,
    AppTexte t,
  ) {
    final zeilen = widget.zeilen;
    final schluessel = (
      zeilen.length,
      l.gliederung,
      sprache,
      // Nur die Köpfe nach Kamera hängen an den Modellen; eine Map
      // vergleicht sich über ihre Identität, wie die Zeitleiste sie hält.
      l.gliederung == ListenGruppierung.kamera ? l.kameras : null,
    );
    if (identical(zeilen, _listeFuer) && schluessel == _listeSchluessel) {
      return _listeCache;
    }
    final monat = DateFormat.yMMMM(sprache);
    final tag = DateFormat.yMMMMEEEEd(sprache);
    _listeCache = switch (l.gliederung) {
      ListenGruppierung.monat => listenEintraege(
        zeilen,
        kopf: (z) => z.datierung != null
            ? datierungstext(z.datierung!, sprache)
            : monat.format(z.fileCreatedAt.toLocal()),
        schluessel: (z) {
          if (z.datierung != null) return null;
          final d = z.fileCreatedAt.toLocal();
          return d.year * 100 + d.month;
        },
      ),
      // Die Liste kennt keine Monatsköpfe darüber; der Tag nennt das
      // ganze Datum (wie am Rechner).
      ListenGruppierung.tag => listenEintraege(
        zeilen,
        kopf: (z) => z.datierung != null
            ? datierungstext(z.datierung!, sprache)
            : tag.format(z.fileCreatedAt.toLocal()),
        schluessel: (z) {
          if (z.datierung != null) return null;
          final d = z.fileCreatedAt.toLocal();
          return (d.year * 100 + d.month) * 100 + d.day;
        },
      ),
      ListenGruppierung.kamera => listenEintraege(
        zeilen,
        kopf: (z) =>
            kamerabezeichnungAus(z.cameraMake, l.kameras[z.id]) ??
            t.listeOhneKamera,
      ),
      ListenGruppierung.keine => listenEintraege(zeilen),
    };
    _listeFuer = zeilen;
    _listeSchluessel = schluessel;
    return _listeCache;
  }

  /// Eine Zeile der Liste: das Bild, der Name und darunter die übrigen
  /// gewählten Spalten – schmal wie im Browser auf dem Telefon.
  Widget _listenzeile(int i, Listenansicht l, double hoehe) {
    final z = widget.zeilen[i];
    final a = l.angaben.fuer(z.id) ?? const Listenangaben();
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final leise = TextStyle(color: farben.onSurfaceVariant);
    final teile = <InlineSpan>[];
    void dazu(InlineSpan s) {
      if (teile.isNotEmpty) teile.add(const TextSpan(text: ' · '));
      teile.add(s);
    }

    for (final s in l.spalten.spalten) {
      final text = switch (s) {
        Listenspalte.dateiname => '',
        // Die Uhrzeit weicht dem Vermerk, wenn das Datum geschätzt ist.
        Listenspalte.datum =>
          z.datierung != null
              ? datierungstext(z.datierung!, sprache)
              : a.geschaetzt
              ? '${DateFormat.yMd(sprache).format(z.fileCreatedAt.toLocal())} '
                    '(${t.listeGeschaetzt})'
              : DateFormat.yMd(
                  sprache,
                ).add_Hm().format(z.fileCreatedAt.toLocal()),
        Listenspalte.kamera =>
          kamerabezeichnungAus(z.cameraMake, a.kameramodell) ?? '',
        Listenspalte.objektiv => a.objektiv ?? '',
        Listenspalte.belichtung => belichtungstext(
          brennweite: a.brennweite,
          blende: a.blende,
          zeit: a.zeit,
          iso: a.iso,
        ),
        Listenspalte.bewertung => z.rating > 0 ? '★' * z.rating : '',
        Listenspalte.farbe => '',
        Listenspalte.masse =>
          z.widthPx == null || z.heightPx == null
              ? ''
              : '${z.widthPx} × ${z.heightPx}',
        Listenspalte.groesse => a.bytes > 0 ? groessentext(a.bytes) : '',
        Listenspalte.art => z.type == 'VIDEO' ? t.listeVideo : t.listeFoto,
        Listenspalte.ort => ortstext(a.stadt, a.land),
      };
      if (s == Listenspalte.farbe && z.colorLabel != null) {
        dazu(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: farbmarken[z.colorLabel] ?? farben.outlineVariant,
              ),
            ),
          ),
        );
      } else if (text.isNotEmpty) {
        dazu(
          TextSpan(
            text: text,
            style: s == Listenspalte.bewertung
                ? TextStyle(color: farben.primary)
                : null,
          ),
        );
      }
    }
    final mitName = l.spalten.zeigt(Listenspalte.dateiname);
    return MetaData(
      metaData: _Kachelmarke(i),
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        onTap: () => _waehlt && _waehlbar(z) ? _schalte(z.id) : _oeffne(i),
        onLongPressStart: (_) => _ziehBeginn(i),
        onLongPressMoveUpdate: (d) => _ziehWeiter(d.globalPosition),
        onLongPressEnd: (_) => _ziehEnde(),
        child: ListenableBuilder(
          listenable: _auswahlStand,
          builder: (context, _) {
            final gewaehlt = _auswahl.contains(z.id);
            return ColoredBox(
              color: gewaehlt ? farben.primaryContainer : Colors.transparent,
              child: SizedBox(
                height: hoehe,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        height: hoehe - 12,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Miniatur(
                            paths: widget.sitzung.paths,
                            relativ: z.thumbnailRelativePath,
                            bild: _fremdesBild(z),
                            zeile: z,
                            format: false,
                            herz: false,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (mitName)
                              Text(
                                z.originalFileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (teile.isNotEmpty)
                              Text.rich(
                                TextSpan(children: teile),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.merge(leise),
                              ),
                          ],
                        ),
                      ),
                      if (_waehlt && _waehlbar(z))
                        Icon(
                          gewaehlt ? Icons.check_circle : Icons.circle_outlined,
                          color: gewaehlt
                              ? farben.primary
                              : farben.onSurfaceVariant,
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Eine bündige Reihe: jedes Foto in seinem Format, alle gleich hoch.
  /// [basis] ist der erste Index der Gruppe; die Plätze zählen ab ihm.
  Widget _buendig(int basis, Bildreihe r, bool letzte) => Padding(
    padding: EdgeInsets.only(bottom: letzte ? 0 : 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (k, p) in r.plaetze.indexed) ...[
          if (k > 0) const SizedBox(width: 2),
          SizedBox(width: p.breite, child: _kachel(basis + p.index)),
        ],
      ],
    ),
  );

  SliverGrid _gitter(int von, int bis) => SliverGrid(
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: _spalten,
      mainAxisSpacing: 2,
      crossAxisSpacing: 2,
    ),
    delegate: SliverChildBuilderDelegate(
      (context, i) => _kachel(von + i),
      childCount: bis - von,
    ),
  );

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, c) => _baue(context, c.maxWidth));

  Widget _baue(BuildContext context, double breite) {
    _spalten = spaltenFuerBreite(_gewaehlt, breite);
    final zeilen = widget.zeilen;
    var mitMarken = false;
    final slivers = <Widget>[
      if (widget.kopf != null)
        SliverToBoxAdapter(
          child: KeyedSubtree(key: _kopf, child: widget.kopf!),
        ),
    ];
    final l = widget.liste;
    if (l != null) {
      final sprache = Localizations.localeOf(context).toLanguageTag();
      final t = AppTexte.of(context);
      final themen = Theme.of(context).textTheme;
      final skala = MediaQuery.textScalerOf(context);
      double zeile(TextStyle? stil) {
        final maler = TextPainter(
          text: TextSpan(text: 'Ág', style: stil),
          textDirection: TextDirection.ltr,
          textScaler: skala,
        )..layout();
        final h = maler.height;
        maler.dispose();
        return h;
      }

      final eintraege = _listenEintraegeVon(l, sprache, t);
      final kopfStil = themen.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      );
      final kopfHoehe = 22 + zeile(kopfStil);
      final zeilenHoehe = math.max(
        56.0,
        16 + zeile(themen.bodyMedium) + zeile(themen.bodySmall),
      );
      slivers.add(
        SliverVariedExtentList.builder(
          itemCount: eintraege.length,
          itemExtentBuilder: (i, _) => i >= eintraege.length
              ? null
              : eintraege[i].kopf != null
              ? kopfHoehe
              : zeilenHoehe,
          itemBuilder: (context, i) {
            final e = eintraege[i];
            final k = e.kopf;
            return k != null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
                    child: Text(
                      k,
                      style: kopfStil,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                // Zeichnet neu, sobald ihre Angaben da sind (#653).
                : ListenableBuilder(
                    listenable: l.angaben,
                    builder: (context, _) =>
                        _listenzeile(e.index, l, zeilenHoehe),
                  );
          },
        ),
      );
    } else if (!widget.nachTagen && !_reihen) {
      slivers.add(_gitter(0, zeilen.length));
    } else {
      // **Eine einzige Liste, gebaut wird nur, was zu sehen ist.** Vorher
      // war jeder Tag ein eigener Abschnitt mit eigenem Kopf, und Köpfe
      // baut Flutter sofort, auch weit ausserhalb des Bildes: bei 8000
      // Aufnahmen gut 2000 Tagesköpfe bei jedem Neubau, und jeder davon
      // hörte auf die Auswahl. Die Höhen stehen fest (die Köpfe aus ihrer
      // Schrift gerechnet), deshalb kennt die Liste ihre Länge genau und
      // die Bildlaufleiste springt dorthin, wo sie soll.
      final sprache = Localizations.localeOf(context).toLanguageTag();
      final monatFormat = DateFormat.yMMMM(sprache);
      final tagFormat = DateFormat.MMMMEEEEd(sprache);
      final themen = Theme.of(context).textTheme;
      final monatStil = themen.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
      );
      final skala = MediaQuery.textScalerOf(context);
      double zeilenhoehe(TextStyle? stil) {
        final maler = TextPainter(
          text: TextSpan(text: 'Ág', style: stil),
          textDirection: TextDirection.ltr,
          textScaler: skala,
        )..layout();
        final h = maler.height;
        maler.dispose();
        return h;
      }

      final double monatHoehe = 20 + zeilenhoehe(monatStil);
      final double tagHoehe =
          18 + math.max(22.0, zeilenhoehe(themen.titleSmall));
      final tage = _tageVon(zeilen);
      final eintraege = _eintraegeVon(tage, breite);
      final spalten = _spalten;
      bool letzteReihe(_Eintrag e) {
        final r = e.reihe;
        return r == null
            ? e.von + spalten >= tage[e.tag].bis
            : e.von + r.letzterIndex >= tage[e.tag].bis - 1;
      }

      double hoehe(_Eintrag e, double quer) => switch (e.art) {
        _Art.monat => monatHoehe,
        _Art.tag => tagHoehe,
        _Art.reihe =>
          (e.reihe?.hoehe ?? (quer - 2 * (spalten - 1)) / spalten) +
              (letzteReihe(e) ? 0.0 : 2.0),
      };
      final markenSchluessel = (eintraege, monatHoehe, tagHoehe, breite);
      if (markenSchluessel != _markenFuer) {
        _markenFuer = markenSchluessel;
        final marken = <({double ab, DateTime monat})>[];
        var y = 0.0;
        for (final e in eintraege) {
          if (e.art == _Art.monat) {
            final t = tage[e.tag].tag;
            marken.add((ab: y, monat: DateTime(t.year, t.month)));
          }
          y += hoehe(e, breite);
        }
        _monatsmarken = marken;
      }
      mitMarken = true;

      slivers.add(
        SliverVariedExtentList.builder(
          itemCount: eintraege.length,
          itemExtentBuilder: (i, masse) => i >= eintraege.length
              ? null
              : hoehe(eintraege[i], masse.crossAxisExtent),
          itemBuilder: (context, i) {
            final e = eintraege[i];
            final (:tag, :von, :bis) = tage[e.tag];
            return switch (e.art) {
              _Art.monat => Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
                child: Text(
                  zeilen[von].datierung != null
                      ? datierungstext(zeilen[von].datierung!, sprache)
                      : monatFormat.format(tag),
                  style: monatStil,
                ),
              ),
              _Art.tag => _tageskopf(
                zeilen[von].datierung != null
                    ? datierungstext(zeilen[von].datierung!, sprache)
                    : tagFormat.format(tag),
                von,
                bis,
                // Nur ein Tag, der wirklich einer ist, hat einen Termin.
                tag: zeilen[von].datierung == null ? tag : null,
              ),
              _Art.reihe =>
                e.reihe == null
                    ? _reihe(e.von, bis, letzteReihe(e))
                    : _buendig(e.von, e.reihe!, letzteReihe(e)),
            };
          },
        ),
      );
    }
    if (!mitMarken && _markenFuer != null) {
      _markenFuer = null;
      _monatsmarken = const [];
    }
    // Unter dem letzten Rand bleibt Platz für die Leiste.
    slivers.add(
      SliverToBoxAdapter(child: SizedBox(height: _waehlt ? 300 : 24)),
    );
    return Stack(
      children: [
        Listener(
          onPointerDown: _fingerAb,
          onPointerMove: _fingerZug,
          onPointerUp: _fingerWeg,
          onPointerCancel: _fingerWeg,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) {
              _rollbar.value = n.metrics.maxScrollExtent > 0;
              return false;
            },
            child: CustomScrollView(
              key: _flaeche,
              controller: _scroll,
              slivers: slivers,
            ),
          ),
        ),
        // Die Leiste für die Bedienhilfe (#540): ein Regler, der monatsweise
        // vor und zurück springt und den Monat oben ansagt. Die sichtbare
        // Leiste ist meist ausgeblendet und hatte keine Aktionen.
        Positioned(
          top: 0,
          right: 0,
          bottom: _waehlt ? 300 : 0,
          width: 32,
          child: _leistenregler(),
        ),
        Positioned(
          top: 0,
          right: 0,
          bottom: _waehlt ? 300 : 0,
          width: 240,
          child: _bildlaufleiste(),
        ),
        if (_waehlt)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ListenableBuilder(
              listenable: _auswahlStand,
              builder: (context, _) => Auswahlleiste(
                sitzung: widget.sitzung,
                papierkorb: widget.papierkorb,
                album: widget.album,
                zeilen: [
                  for (final z in zeilen)
                    if (_auswahl.contains(z.id)) z,
                ],
                aufheben: () => _aendereAuswahl(_auswahl.clear),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ein Tag im Raster: die Aufnahmen [von] bis ausschliesslich [bis].
typedef _Tag = ({DateTime tag, int von, int bis});

enum _Art { monat, tag, reihe }

/// Eine Zeile der Liste nach Tagen: zum Tag Nummer [tag] in den Tagen, bei
/// einer Reihe ab der Aufnahme [von].
typedef _Eintrag = ({_Art art, int tag, int von, Bildreihe? reihe});

/// Die Köpfe und Zeilen der Liste (Issue #195): vor jeder Gruppe ein Kopf
/// mit dem Text aus [kopf], dann je Aufnahme eine Zeile; ohne [kopf] (keine
/// Gliederung) nur die Zeilen. Nach Kamera kommen die Zeilen schon
/// geordnet an (siehe Zeitleiste); hier wird nur abgeteilt.
///
/// **Formatiert wird nur, wo eine Gruppe beginnen kann (#637).**
/// [schluessel] gibt je Zeile eine Zahl, die bei gleichem Wert denselben
/// Kopf verspricht (Monat, Tag); `null` heisst, dass es nur der Text sagt
/// (geschätzte Datierung, Kamera). Hat eine Zeile dieselbe Zahl wie die
/// davor, gehört sie zu deren Gruppe, ohne dass ihr Kopf entsteht. Vorher
/// lief `DateFormat.format` für jede Zeile.
@visibleForTesting
List<({String? kopf, int index})> listenEintraege(
  List<Rasterzeile> zeilen, {
  String Function(Rasterzeile z)? kopf,
  int? Function(Rasterzeile z)? schluessel,
}) {
  final aus = <({String? kopf, int index})>[];
  String? letzterKopf;
  int? letzterSchluessel;
  for (var i = 0; i < zeilen.length; i++) {
    if (kopf != null) {
      final z = zeilen[i];
      final s = schluessel?.call(z);
      if (s == null || s != letzterSchluessel) {
        final k = kopf(z);
        if (k != letzterKopf) {
          letzterKopf = k;
          aus.add((kopf: k, index: i));
        }
      }
      letzterSchluessel = s;
    }
    aus.add((kopf: null, index: i));
  }
  return aus;
}

/// Die Tage der nach Zeit geordneten [zeilen], in der Ortszeit des Geräts.
List<_Tag> _tage(List<Rasterzeile> zeilen, {bool jeMonat = false}) {
  // Nur nach Monaten (Issue #194): eine Gruppe je Monat statt je Tag.
  DateTime gruppe(Rasterzeile z) {
    final d = z.fileCreatedAt.toLocal();
    return jeMonat ? DateTime(d.year, d.month) : DateUtils.dateOnly(d);
  }

  final tage = <_Tag>[];
  var von = 0;
  while (von < zeilen.length) {
    final tag = gruppe(zeilen[von]);
    var bis = von + 1;
    while (bis < zeilen.length &&
        gruppe(zeilen[bis]) == tag &&
        (zeilen[bis].datierung?.alsJson().toString() ?? '') ==
            (zeilen[von].datierung?.alsJson().toString() ?? '')) {
      bis++;
    }
    tage.add((tag: tag, von: von, bis: bis));
    von = bis;
  }
  return tage;
}

/// Der Anfangsbuchstabe eines Partners auf seinen Kacheln (#299).
class _Partnermarke extends StatelessWidget {
  const _Partnermarke(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: name,
    child: Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.black54,
        shape: BoxShape.circle,
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

/// So breit ist ein Telefon hochkant höchstens (in Punkten): Bis dahin
/// zeigt das Raster genau die gewählten Spalten.
const telefonbreite = 440.0;

/// Die meisten Spalten, die das Raster zeigt – auf dem iPad quer.
const meisteSpaltenBreit = 12;

/// Wie viele Spalten das Raster bei [breite] Punkten zeigt, wenn für ein
/// Telefon hochkant [gewaehlt] gewählt sind (#539).
///
/// **Warum.** Die Zahl galt für jede Breite. Quer oder auf dem iPad wurden
/// die Kacheln so zwei- bis dreimal so gross wie hochkant, und die
/// Miniatur mit ihren 400 Punkten sah weich aus. Jetzt bleibt die Grösse
/// einer Kachel ungefähr gleich, und es kommen Spalten dazu.
int spaltenFuerBreite(int gewaehlt, double breite) {
  if (!breite.isFinite || breite <= telefonbreite) return gewaehlt;
  return (gewaehlt * breite / telefonbreite).round().clamp(
    gewaehlt,
    math.max(gewaehlt, meisteSpaltenBreit),
  );
}

/// Was eine Kachel zeigt, als Satz für die Bedienhilfe (#540) – etwa
/// „Video 0:32, 3. Mai 2024, Favorit, 4 Sterne“.
String kachelbeschreibung(
  AppTexte t,
  String sprache,
  Rasterzeile z, {
  bool nurHier = false,
  String? von,
}) {
  final serie = z.isStackCover ? (z.stackSize ?? 0) : 0;
  return [
    switch (z.type) {
      'VIDEO' when z.durationSeconds != null =>
        '${t.kachelVideo} ${videodauer(z.durationSeconds!)}',
      'VIDEO' => t.kachelVideo,
      _ when z.linkedAssetId != null => t.kachelLive,
      _ => t.kachelFoto,
    },
    if (z.datierung != null)
      datierungstext(z.datierung!, sprache)
    else
      DateFormat.yMMMMd(sprache).format(z.fileCreatedAt.toLocal()),
    if (z.isFavorite) t.kachelFavorit,
    if (z.rating > 0) t.kachelSterne(z.rating),
    if (z.colorLabel case final c?) t.kachelFarbe(farbname(t, c)),
    if (serie > 1) t.kachelSerie(serie),
    if (z.verortet) t.kachelOrt,
    if (nurHier) t.kachelNurHier,
    if (von != null) t.kachelVon(von),
  ].join(', ');
}
