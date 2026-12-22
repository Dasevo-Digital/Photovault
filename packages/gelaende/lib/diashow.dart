/// **Eine Diashow als Video** – für den Rückblick und den Jahresrückblick
/// am Rechner, für jede Diashow auf dem Telefon (#281).
///
/// Apple, Google und Immich machen aus Erinnerungen kurze Filme, weil man
/// sie so weitergibt: Wer keine Fotoverwaltung mit denselben Bildern hat,
/// braucht eine Datei. Die Ausgabe selbst übernimmt dieselbe Stelle wie
/// beim Überflug (ein [Videoschreiber] bzw. `schreibeFlugvideo` am
/// Rechner); hier steht nur, was in jedem Bild zu sehen ist – darum hier im
/// Paket, das Rechner und Telefon teilen. Der Browser rechnet dieselben
/// Formeln nach (web/app.js, schreibeDiavideo).
///
/// Der Ablauf: eine Titelkarte, dann jedes Foto einige Sekunden mit einem
/// langsamen Schwenk und Zoom (dem „Ken-Burns-Effekt"), und zwischen zwei
/// Fotos eine Überblendung. Die Zeitrechnung ist eine reine Funktion
/// ([diashowTakt]), damit sich prüfen lässt, dass kein Foto verloren geht
/// und keine Überblendung ins Leere läuft.
///
/// Der **Jahresfilm** (#685) gliedert dasselbe in Kapitel: Titelkarte, je
/// Monat eine Monatskarte und seine Fotos, am Ende eine Schlusskarte mit
/// den Zahlen. Gerechnet wird er als Folge von Abschnitten
/// ([jahresfilmAblauf], [diashowMoment]); eine gewöhnliche Diashow ist
/// darin der Ablauf ohne Kapitel ([diashowAblauf]) und taktet genau wie
/// [diashowTakt].
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Wie lange ein Foto steht – die Überblendung eingeschlossen.
const diashowJeBild = Duration(milliseconds: 3500);

/// Wie lange zwei Fotos ineinander übergehen.
const diashowUeberblendung = Duration(milliseconds: 800);

/// Wie lange die Titelkarte steht.
const diashowTitel = Duration(milliseconds: 2500);

/// Breite und Höhe des Videos: Full HD, das spielt jedes Gerät ab.
const diashowBreite = 1920;
const diashowHoehe = 1080;

/// Höchstens so viele Fotos – sonst wird aus einem Rückblick ein Abend.
const diashowHoechstensBilder = 40;

/// Wie lange eine Kapitelkarte (im Jahresfilm: der Monat) steht – die
/// Überblendung ins erste Foto eingeschlossen.
const diashowKapitel = Duration(milliseconds: 2000);

/// Wie lange die Schlusskarte steht. Sie ist das Letzte im Film und
/// blendet in nichts über.
const diashowSchluss = Duration(milliseconds: 3500);

/// Was zu einem Zeitpunkt zu sehen ist.
typedef Diashowtakt = ({
  /// Die Titelkarte statt eines Fotos.
  bool titel,

  /// Das Foto, das steht (bei der Titelkarte das erste, das kommt).
  int index,

  /// Das Foto, in das gerade übergeblendet wird, oder `null`.
  int? naechster,

  /// Wie weit die Überblendung ist, 0 bis 1.
  double ueberblendung,

  /// Wie weit das Foto in seiner Zeit ist, 0 bis 1 – für den Schwenk.
  double fortschritt,
});

/// Wie lang die ganze Diashow mit [anzahl] Fotos ist.
Duration diashowDauer(int anzahl) => diashowTitel + diashowJeBild * anzahl;

/// Was nach [vergangen] zu sehen ist.
Diashowtakt diashowTakt(Duration vergangen, int anzahl) {
  if (vergangen < diashowTitel || anzahl == 0) {
    // Gegen Ende der Titelkarte blendet das erste Foto schon ein.
    final rest = diashowTitel - vergangen;
    final ein = anzahl == 0 || rest > diashowUeberblendung
        ? 0.0
        : 1 - rest.inMicroseconds / diashowUeberblendung.inMicroseconds;
    return (
      titel: true,
      index: 0,
      naechster: ein > 0 ? 0 : null,
      ueberblendung: ein,
      fortschritt: 0,
    );
  }
  final imFoto = vergangen - diashowTitel;
  final index = math.min(
    imFoto.inMicroseconds ~/ diashowJeBild.inMicroseconds,
    anzahl - 1,
  );
  final inDiesem = imFoto - diashowJeBild * index;
  final fortschritt = (inDiesem.inMicroseconds / diashowJeBild.inMicroseconds)
      .clamp(0.0, 1.0);
  final bisEnde = diashowJeBild - inDiesem;
  final letztes = index == anzahl - 1;
  if (!letztes && bisEnde < diashowUeberblendung) {
    return (
      titel: false,
      index: index,
      naechster: index + 1,
      ueberblendung:
          1 - bisEnde.inMicroseconds / diashowUeberblendung.inMicroseconds,
      fortschritt: fortschritt,
    );
  }
  return (
    titel: false,
    index: index,
    naechster: null,
    ueberblendung: 0,
    fortschritt: fortschritt,
  );
}

// ---------------------------------------------------------------------------
// Ablauf in Abschnitten – für den Jahresfilm mit Kapiteln (#685)
// ---------------------------------------------------------------------------

/// Was ein Abschnitt zeigt.
enum Diashowteil {
  /// Die Titelkarte (am Anfang).
  titel,

  /// Eine Kapitelkarte, im Jahresfilm der Monat.
  kapitel,

  /// Ein Foto mit Zoom und Schwenk.
  foto,

  /// Die Schlusskarte (am Ende).
  schluss,
}

/// Ein Abschnitt im Ablauf: was steht, und wie lange – die Überblendung in
/// den nächsten Abschnitt eingeschlossen.
typedef Diashowabschnitt = ({
  Diashowteil teil,

  /// Bei [Diashowteil.foto] das Foto, über alle Kapitel gezählt (0, 1, …),
  /// bei [Diashowteil.kapitel] das Kapitel, wie es [jahresfilmAblauf]
  /// übergeben wurde; sonst 0.
  int nummer,

  Duration dauer,
});

/// Der Ablauf einer gewöhnlichen Diashow: Titelkarte, dann [anzahl] Fotos.
List<Diashowabschnitt> diashowAblauf(int anzahl) => [
  (teil: Diashowteil.titel, nummer: 0, dauer: diashowTitel),
  for (var i = 0; i < anzahl; i++)
    (teil: Diashowteil.foto, nummer: i, dauer: diashowJeBild),
];

/// Der Ablauf des Jahresfilms: Titelkarte, je Kapitel seine Karte und
/// seine Fotos (so viele, wie [fotosJeKapitel] an dieser Stelle sagt), mit
/// [schlusskarte] am Ende die Schlusskarte. Ein Kapitel ohne Fotos fällt
/// samt Karte weg; die übrigen behalten ihre Nummer.
List<Diashowabschnitt> jahresfilmAblauf(
  List<int> fotosJeKapitel, {
  bool schlusskarte = true,
}) {
  var foto = 0;
  return [
    (teil: Diashowteil.titel, nummer: 0, dauer: diashowTitel),
    for (var k = 0; k < fotosJeKapitel.length; k++)
      if (fotosJeKapitel[k] > 0) ...[
        (teil: Diashowteil.kapitel, nummer: k, dauer: diashowKapitel),
        for (var i = 0; i < fotosJeKapitel[k]; i++)
          (teil: Diashowteil.foto, nummer: foto++, dauer: diashowJeBild),
      ],
    if (schlusskarte)
      (teil: Diashowteil.schluss, nummer: 0, dauer: diashowSchluss),
  ];
}

/// Wie lang ein Ablauf ist.
Duration diashowAblaufDauer(List<Diashowabschnitt> ablauf) =>
    ablauf.fold(Duration.zero, (s, a) => s + a.dauer);

/// Was zu einem Zeitpunkt eines Ablaufs zu sehen ist.
typedef Diashowmoment = ({
  /// Der Abschnitt, der steht (Index in den Ablauf).
  int abschnitt,

  /// Der Abschnitt, in den gerade übergeblendet wird, oder `null`.
  int? naechster,

  /// Wie weit die Überblendung ist, 0 bis 1.
  double ueberblendung,

  /// Wie weit der Abschnitt in seiner Zeit ist, 0 bis 1 – für den
  /// Schwenk eines Fotos. Der übergeblendete beginnt bei 0.
  double fortschritt,
});

/// Was nach [vergangen] im [ablauf] zu sehen ist (nicht leer).
///
/// Dieselben Formeln wie [diashowTakt]: Jeder Abschnitt blendet in seinen
/// letzten [diashowUeberblendung] in den nächsten über, der letzte in
/// nichts; nach dem Ende bleibt der letzte stehen. Der Browser rechnet das
/// in web/app.js (`diavideoMoment`) Zeile für Zeile nach.
Diashowmoment diashowMoment(Duration vergangen, List<Diashowabschnitt> ablauf) {
  assert(ablauf.isNotEmpty);
  var beginn = Duration.zero;
  var i = 0;
  while (i < ablauf.length - 1 && vergangen >= beginn + ablauf[i].dauer) {
    beginn += ablauf[i].dauer;
    i++;
  }
  final dauer = ablauf[i].dauer;
  final inDiesem = vergangen - beginn;
  final fortschritt = (inDiesem.inMicroseconds / dauer.inMicroseconds).clamp(
    0.0,
    1.0,
  );
  final bisEnde = dauer - inDiesem;
  if (i < ablauf.length - 1 && bisEnde < diashowUeberblendung) {
    return (
      abschnitt: i,
      naechster: i + 1,
      ueberblendung:
          1 - bisEnde.inMicroseconds / diashowUeberblendung.inMicroseconds,
      fortschritt: fortschritt,
    );
  }
  return (
    abschnitt: i,
    naechster: null,
    ueberblendung: 0,
    fortschritt: fortschritt,
  );
}

/// Malt ein Foto bildfüllend mit langsamem Zoom und Schwenk. Gerade und
/// ungerade Fotos laufen in entgegengesetzte Richtungen, sonst wirkt die
/// Folge wie ein einziges Gleiten.
void maleDiashowFoto(
  Canvas leinwand,
  Size flaeche,
  ui.Image bild,
  int index,
  double fortschritt, {
  double deckkraft = 1,
}) {
  final b = bild.width.toDouble(), h = bild.height.toDouble();
  final deckend = math.max(flaeche.width / b, flaeche.height / h);
  final zoom = 1.0 + 0.08 * (index.isEven ? fortschritt : 1 - fortschritt);
  final massstab = deckend * zoom;
  final ausschnitt = Size(flaeche.width / massstab, flaeche.height / massstab);
  final spielX = b - ausschnitt.width, spielY = h - ausschnitt.height;
  final richtung = index.isEven ? fortschritt : 1 - fortschritt;
  final quelle = Rect.fromLTWH(
    spielX * (0.3 + 0.4 * richtung),
    spielY * 0.5,
    ausschnitt.width,
    ausschnitt.height,
  );
  leinwand.drawImageRect(
    bild,
    quelle,
    Offset.zero & flaeche,
    Paint()
      ..filterQuality = FilterQuality.high
      ..color = Color.fromRGBO(0, 0, 0, deckkraft),
  );
}

/// Die Titelkarte: dunkler Grund, Titel und Untertitel in der Mitte. So
/// sehen auch die Kapitel- und die Schlusskarte des Jahresfilms aus; mit
/// [deckkraft] unter 1 blendet eine Karte über das, was schon steht.
void maleDiashowTitel(
  Canvas leinwand,
  Size flaeche,
  String titel,
  String? untertitel, {
  String? schrift,
  double deckkraft = 1,
}) {
  final halb = deckkraft < 1;
  if (halb) {
    leinwand.saveLayer(
      Offset.zero & flaeche,
      Paint()..color = Color.fromRGBO(0, 0, 0, deckkraft.clamp(0, 1)),
    );
  }
  leinwand.drawRect(
    Offset.zero & flaeche,
    Paint()..color = const Color(0xFF141414),
  );
  final gross = TextPainter(
    text: TextSpan(
      text: titel,
      style: TextStyle(
        fontFamily: schrift,
        fontSize: flaeche.height * 0.075,
        color: const Color(0xFFF5F0E6),
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: flaeche.width * 0.8);
  final klein = untertitel == null
      ? null
      : (TextPainter(
          text: TextSpan(
            text: untertitel,
            style: TextStyle(
              fontFamily: schrift,
              fontSize: flaeche.height * 0.035,
              color: const Color(0xB3F5F0E6),
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 2,
          ellipsis: '…',
        )..layout(maxWidth: flaeche.width * 0.8));
  final hoehe = gross.height + (klein == null ? 0 : klein.height + 16);
  var y = (flaeche.height - hoehe) / 2;
  gross.paint(leinwand, Offset((flaeche.width - gross.width) / 2, y));
  y += gross.height + 16;
  klein?.paint(leinwand, Offset((flaeche.width - klein.width) / 2, y));
  gross.dispose();
  klein?.dispose();
  if (halb) leinwand.restore();
}

/// Eine Karte im Film: Titel und Untertitel, wie [maleDiashowTitel] sie
/// malt.
typedef Diashowkarte = ({String titel, String? untertitel});

/// Ein Kapitel für [Diashowbilder.jahresfilm]: seine Karte (im Jahresfilm
/// der Monat, etwa „März“) und seine Fotos in der Reihenfolge des Films.
typedef Diashowkapitel = ({
  String titel,
  String? untertitel,
  List<File> dateien,
});

/// Was ein Video für eine Diashow aus [dateien] braucht: wie lang es wird,
/// was vor jedem Bild zu laden und was zu malen ist.
///
/// Die Fotos werden erst geladen, wenn sie dran sind, und gleich wieder
/// freigegeben: Vierzig Fotos in Full HD wären sonst über 300 MB im
/// Speicher, bevor das erste Bild kodiert ist. Ein Foto, das sich nicht
/// lesen lässt, steht als schwarzes Bild da und nimmt das Video nicht mit.
/// Nach dem Schreiben [freigeben].
class Diashowbilder {
  Diashowbilder({
    required List<File> dateien,
    required this.titel,
    this.untertitel,
    this.schrift,
    this.breite = diashowBreite,
    this.hoehe = diashowHoehe,
  }) : _fotos = dateien.take(diashowHoechstensBilder).toList(),
       _kapitel = const [],
       schluss = null {
    _ablauf = diashowAblauf(_fotos.length);
  }

  /// Der Jahresfilm (#685): Titelkarte ([titel], [untertitel]), dann je
  /// Kapitel seine Karte und seine Fotos, am Ende [schluss] (ohne: keine
  /// Schlusskarte). Mehr als [diashowHoechstensBilder] Fotos werden von
  /// hinten gekürzt; ein Kapitel ohne Fotos fällt samt Karte weg.
  Diashowbilder.jahresfilm({
    required List<Diashowkapitel> kapitel,
    required this.titel,
    this.untertitel,
    this.schluss,
    this.schrift,
    this.breite = diashowBreite,
    this.hoehe = diashowHoehe,
  }) : _fotos = [],
       _kapitel = kapitel {
    final jeKapitel = <int>[];
    for (final k in kapitel) {
      final frei = diashowHoechstensBilder - _fotos.length;
      final dazu = k.dateien.take(frei > 0 ? frei : 0).toList();
      _fotos.addAll(dazu);
      jeKapitel.add(dazu.length);
    }
    _ablauf = jahresfilmAblauf(jeKapitel, schlusskarte: schluss != null);
  }

  final List<File> _fotos;
  final List<Diashowkapitel> _kapitel;
  late final List<Diashowabschnitt> _ablauf;
  final String titel;
  final String? untertitel;

  /// Die Schlusskarte des Jahresfilms, sonst `null`.
  final Diashowkarte? schluss;
  final String? schrift;
  final int breite;
  final int hoehe;
  final _geladen = <int, ui.Image?>{};

  /// Wie viele Fotos tatsächlich in das Video kommen.
  int get anzahl => _fotos.length;

  /// Der Ablauf, nach dem gemalt wird.
  List<Diashowabschnitt> get ablauf => List.unmodifiable(_ablauf);

  Duration get dauer => diashowAblaufDauer(_ablauf);

  Future<ui.Image?> _lade(int i) async {
    try {
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(await _fotos[i].readAsBytes()),
        getTargetSize: (b, h) {
          // So gross, dass es das Video füllt – nicht grösser.
          final m = math.max(breite / b, hoehe / h) * 1.1;
          if (m >= 1) return ui.TargetImageSize(width: b, height: h);
          return ui.TargetImageSize(
            width: (b * m).round(),
            height: (h * m).round(),
          );
        },
      );
      final bild = (await codec.getNextFrame()).image;
      codec.dispose();
      return bild;
    } on Object {
      return null;
    }
  }

  /// Die Fotos, die zum Zeitpunkt [t] (0 bis 1) gebraucht werden.
  Set<int> _fotosBei(double t) {
    final m = diashowMoment(dauer * t, _ablauf);
    return {
      for (final a in [m.abschnitt, ?m.naechster])
        if (_ablauf[a].teil == Diashowteil.foto) _ablauf[a].nummer,
    };
  }

  Future<void> vorBild(double t) async {
    if (_fotos.isEmpty) return;
    final brauche = _fotosBei(t);
    for (final i in brauche) {
      if (!_geladen.containsKey(i)) _geladen[i] = await _lade(i);
    }
    for (final i in _geladen.keys.toList()) {
      if (!brauche.contains(i)) _geladen.remove(i)?.dispose();
    }
  }

  void _male(
    Canvas leinwand,
    Size flaeche,
    Diashowabschnitt a,
    double fortschritt,
    double deckkraft,
  ) {
    switch (a.teil) {
      case Diashowteil.titel:
        maleDiashowTitel(
          leinwand,
          flaeche,
          titel,
          untertitel,
          schrift: schrift,
          deckkraft: deckkraft,
        );
      case Diashowteil.kapitel:
        final k = _kapitel[a.nummer];
        maleDiashowTitel(
          leinwand,
          flaeche,
          k.titel,
          k.untertitel,
          schrift: schrift,
          deckkraft: deckkraft,
        );
      case Diashowteil.schluss:
        final s = schluss;
        if (s != null) {
          maleDiashowTitel(
            leinwand,
            flaeche,
            s.titel,
            s.untertitel,
            schrift: schrift,
            deckkraft: deckkraft,
          );
        }
      case Diashowteil.foto:
        if (_geladen[a.nummer] case final bild?) {
          maleDiashowFoto(
            leinwand,
            flaeche,
            bild,
            a.nummer,
            fortschritt,
            deckkraft: deckkraft,
          );
        }
    }
  }

  void maleBild(Canvas leinwand, Size flaeche, double t) {
    final m = diashowMoment(dauer * t, _ablauf);
    leinwand.drawRect(
      Offset.zero & flaeche,
      Paint()..color = const Color(0xFF000000),
    );
    _male(leinwand, flaeche, _ablauf[m.abschnitt], m.fortschritt, 1);
    if (m.naechster case final n?) {
      _male(leinwand, flaeche, _ablauf[n], 0, m.ueberblendung);
    }
  }

  void freigeben() {
    for (final b in _geladen.values) {
      b?.dispose();
    }
    _geladen.clear();
  }
}
