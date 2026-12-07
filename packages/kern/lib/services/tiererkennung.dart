/// Tiere auf Fotos finden und wiedererkennen (#542).
///
/// **Zwei Modelle, beide Apache-2.0.** YOLOX-S aus OpenCV Zoo findet
/// Hunde, Katzen und Pferde (drei der 80 COCO-Klassen); DINOv2-small
/// rechnet aus dem Ausschnitt eines Tieres 384 Zahlen, an denen sich
/// dasselbe Tier auf einem anderen Foto wiederfinden lässt. Dazu kommt
/// als Vorauswahl die schon vorhandene CLIP-Einbettung des ganzen Bildes
/// ([Tierschranke]) – sie kostet nichts, und der Erkenner läuft damit nur
/// auf den wenigen Fotos, auf denen überhaupt ein Tier sein kann.
///
/// **Warum nicht CLIP für die Ausschnitte**, wie es näher läge: Gemessen
/// an freien Bildern von vier bekannten Tieren (zwei Katzen, zwei
/// schwarze Hunde derselben Rasse) und 35 fremden ähnlichen trennte CLIP
/// die Paare „dasselbe Tier / ein anderes“ mit einer Fläche unter der
/// ROC-Kurve von 0,76, DINOv2 mit 0,86. An einer Schwelle, die nur jedes
/// zwanzigste fremde Tier durchlässt, fand CLIP zwei Drittel der eigenen
/// Fotos, und jeder vierte Vorschlag war das falsche Tier; DINOv2 fand
/// drei Viertel, und jeder elfte war falsch. Genau die schweren Fälle –
/// zwei schwarze Hunde, zwei getigerte Katzen – sind die, die in einer
/// Familie mit zwei Tieren vorkommen.
///
/// Die Rechnungen sind reine Funktionen ([yoloxEingabe], [yoloxAuswerten],
/// [tierAusschnitt], [dinoEingabe], [Tierschranke.wahrscheinlichkeit]) und
/// damit ohne Modell testbar.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:onnxruntime_api/onnxruntime_api.dart';

import 'face_postprocess.dart' show Letterbox;
import 'model_catalog.dart';
import 'modell_laden.dart';

/// Die Tiere, die die Erkennung kennt – mit ihrer Klasse im COCO-Satz,
/// auf dem YOLOX gelernt hat.
enum Tierart {
  katze(15),
  hund(16),
  pferd(17);

  const Tierart(this.cocoKlasse);

  final int cocoKlasse;

  static Tierart? ausName(String? name) => values.asNameMap()[name];
}

/// Ein gefundenes Tier: Art, Sicherheit und Kasten relativ zum Bild (0..1).
class Tierbox {
  const Tierbox(this.art, this.sicherheit, this.x, this.y, this.w, this.h);

  final Tierart art;
  final double sicherheit;
  final double x;
  final double y;
  final double w;
  final double h;

  /// Überlappung zweier Kästen (Schnitt durch Vereinigung).
  double ueberlappung(double ox, double oy, double ow, double oh) {
    final l = math.max(x, ox);
    final o = math.max(y, oy);
    final r = math.min(x + w, ox + ow);
    final u = math.min(y + h, oy + oh);
    if (r <= l || u <= o) return 0;
    final schnitt = (r - l) * (u - o);
    return schnitt / (w * h + ow * oh - schnitt);
  }

  @override
  String toString() =>
      'Tierbox(${art.name}, ${sicherheit.toStringAsFixed(2)}, '
      '$x, $y, $w, $h)';
}

/// Kantenlänge der YOLOX-Eingabe.
const yoloxSeite = 640;

/// Die Stufen des Erkenners: Schrittweite und Gitter, in der Reihenfolge,
/// in der die 8400 Zeilen der Ausgabe stehen.
const _yoloxStufen = [(8, 80), (16, 40), (32, 20)];

/// Zeilen der YOLOX-Ausgabe (80² + 40² + 20²).
const yoloxZeilen = 8400;

/// Werte je Zeile: Kasten (4), Objektwert (1), 80 Klassen.
const yoloxSpalten = 85;

/// Die Eingabe für YOLOX: das Bild oben links in einem 640er-Quadrat,
/// Seitenverhältnis erhalten, Rand grau (114), Kanäle in der Reihenfolge
/// Blau, Grün, Rot, Werte 0..255 ohne Normierung – so, wie das Modell in
/// OpenCV Zoo gefüttert wird.
///
/// BGR ist nachgemessen und keine Gewohnheit: An 50 Fotos fand der
/// Erkenner mit BGR 36 Tiere in der richtigen Art, mit RGB 33.
({Float32List daten, Letterbox rahmen}) yoloxEingabe(img.Image bild) {
  final rahmen = Letterbox.fuer(bild.width, bild.height, seite: yoloxSeite);
  final klein = img.copyResize(
    bild,
    width: rahmen.breite,
    height: rahmen.hoehe,
    interpolation: img.Interpolation.linear,
  );
  const flaeche = yoloxSeite * yoloxSeite;
  final chw = Float32List(3 * flaeche)..fillRange(0, 3 * flaeche, 114);
  for (var y = 0; y < rahmen.hoehe; y++) {
    for (var x = 0; x < rahmen.breite; x++) {
      final pixel = klein.getPixel(x, y);
      final i = y * yoloxSeite + x;
      chw[i] = pixel.b.toDouble();
      chw[flaeche + i] = pixel.g.toDouble();
      chw[2 * flaeche + i] = pixel.r.toDouble();
    }
  }
  return (daten: chw, rahmen: rahmen);
}

/// Liest die Tiere aus der Rohausgabe von YOLOX (`[1, 8400, 85]`).
///
/// Je Zeile: Mittelpunkt und Grösse relativ zu ihrer Gitterzelle, der
/// Objektwert und die 80 Klassenwerte (beide schon zwischen 0 und 1).
/// Zählt nur Hund, Katze und Pferd; die Sicherheit ist Objektwert mal
/// Klassenwert. Danach fallen Kästen weg, die einen sichereren zu mehr als
/// [iouSchwelle] überdecken – über die Arten hinweg, weil der Erkenner
/// dasselbe Tier gern zugleich Hund und Katze nennt. Zu kleine Kästen
/// (kürzer als [mindestanteil] der kürzeren Bildseite) taugen nicht zum
/// Wiedererkennen und bleiben draussen; mehr als [hoechstens] Tiere auf
/// einem Bild ist eine Herde, kein Haustier.
///
/// Die [schwelle] 0,35 ist gemessen: An 92 freien Tierfotos und 52 ohne
/// Tier fand der Erkenner damit auf 83 % der Tierfotos ein Tier, bei 0,5
/// auf 78 %; Fehlalarme gab es in beiden Fällen dieselben zwei (eines davon
/// zeigte tatsächlich Pferde).
List<Tierbox> yoloxAuswerten(
  List<double> roh,
  Letterbox rahmen, {
  double schwelle = 0.35,
  double iouSchwelle = 0.45,
  double mindestanteil = 0.04,
  int hoechstens = 8,
}) {
  if (roh.length < yoloxZeilen * yoloxSpalten) return const [];
  final kandidaten = <Tierbox>[];
  final kuerzer = math.min(rahmen.breite, rahmen.hoehe) * mindestanteil;
  var zeile = 0;
  for (final (schritt, gitter) in _yoloxStufen) {
    for (var gy = 0; gy < gitter; gy++) {
      for (var gx = 0; gx < gitter; gx++, zeile++) {
        final o = zeile * yoloxSpalten;
        final objekt = roh[o + 4];
        if (objekt < schwelle) continue;
        Tierart? art;
        var beste = 0.0;
        for (final a in Tierart.values) {
          final wert = objekt * roh[o + 5 + a.cocoKlasse];
          if (wert > beste) {
            beste = wert;
            art = a;
          }
        }
        if (art == null || beste < schwelle) continue;
        final cx = (roh[o] + gx) * schritt;
        final cy = (roh[o + 1] + gy) * schritt;
        final w = math.exp(roh[o + 2]) * schritt;
        final h = math.exp(roh[o + 3]) * schritt;
        // In Punkten der Eingabe, auf das Bild darin geklemmt.
        final l = (cx - w / 2).clamp(0.0, rahmen.breite.toDouble());
        final t = (cy - h / 2).clamp(0.0, rahmen.hoehe.toDouble());
        final r = (cx + w / 2).clamp(0.0, rahmen.breite.toDouble());
        final u = (cy + h / 2).clamp(0.0, rahmen.hoehe.toDouble());
        if (r - l < kuerzer || u - t < kuerzer) continue;
        kandidaten.add(
          Tierbox(
            art,
            beste,
            rahmen.x(l),
            rahmen.y(t),
            rahmen.x(r - l),
            rahmen.y(u - t),
          ),
        );
      }
    }
  }
  kandidaten.sort((a, b) => b.sicherheit.compareTo(a.sicherheit));
  final behalten = <Tierbox>[];
  for (final k in kandidaten) {
    if (behalten.length >= hoechstens) break;
    // In Anteilen gerechnet ist die Überdeckung dieselbe wie in Punkten:
    // Schnitt und Vereinigung wachsen beide mit Breite mal Höhe.
    final ueberdeckt = behalten.any(
      (b) => b.ueberlappung(k.x, k.y, k.w, k.h) > iouSchwelle,
    );
    if (!ueberdeckt) behalten.add(k);
  }
  return behalten;
}

/// Der Ausschnitt eines Tieres: ein Quadrat um die Mitte des Kastens, eine
/// Spur grösser als seine längere Seite, am Bildrand abgeschnitten.
///
/// Quadratisch, weil DINOv2 ein Quadrat bekommt und ein verzerrtes Tier
/// ein anderes Tier wäre; etwas grösser, weil der Erkenner Ohren und
/// Schwanz gern abschneidet.
img.Image tierAusschnitt(img.Image bild, Tierbox box, {double rand = 1.1}) {
  final bw = box.w * bild.width;
  final bh = box.h * bild.height;
  final seite = math.max((math.max(bw, bh) * rand).round(), 1);
  final cx = (box.x + box.w / 2) * bild.width;
  final cy = (box.y + box.h / 2) * bild.height;
  final l0 = (cx - seite / 2).round();
  final o0 = (cy - seite / 2).round();
  final l = l0.clamp(0, bild.width - 1);
  final o = o0.clamp(0, bild.height - 1);
  final r = (l0 + seite).clamp(l + 1, bild.width);
  final u = (o0 + seite).clamp(o + 1, bild.height);
  return img.copyCrop(bild, x: l, y: o, width: r - l, height: u - o);
}

/// Ein Ausschnitt zum Ablegen: höchstens 256 Punkte an der längeren Seite
/// – genug für Kachel und Profilbild, und eine Bibliothek mit ein paar
/// tausend Tierfotos belegt damit wenige Megabyte.
img.Image tierausschnittZumAblegen(img.Image ausschnitt) {
  const kante = 256;
  if (math.max(ausschnitt.width, ausschnitt.height) <= kante) {
    return ausschnitt;
  }
  return ausschnitt.width >= ausschnitt.height
      ? img.copyResize(ausschnitt, width: kante)
      : img.copyResize(ausschnitt, height: kante);
}

/// Kantenlänge der DINOv2-Eingabe.
const dinoSeite = 224;

const _imagenetMittel = [0.485, 0.456, 0.406];
const _imagenetStreuung = [0.229, 0.224, 0.225];

/// Die Eingabe für DINOv2: der Ausschnitt auf 224 × 224 (bikubisch), RGB,
/// normiert mit Mittel und Streuung von ImageNet.
Float32List dinoEingabe(img.Image ausschnitt) {
  final klein = img.copyResize(
    ausschnitt,
    width: dinoSeite,
    height: dinoSeite,
    interpolation: img.Interpolation.cubic,
  );
  const flaeche = dinoSeite * dinoSeite;
  final chw = Float32List(3 * flaeche);
  for (var y = 0; y < dinoSeite; y++) {
    for (var x = 0; x < dinoSeite; x++) {
      final pixel = klein.getPixel(x, y);
      final i = y * dinoSeite + x;
      chw[i] = (pixel.r / 255 - _imagenetMittel[0]) / _imagenetStreuung[0];
      chw[flaeche + i] =
          (pixel.g / 255 - _imagenetMittel[1]) / _imagenetStreuung[1];
      chw[2 * flaeche + i] =
          (pixel.b / 255 - _imagenetMittel[2]) / _imagenetStreuung[2];
    }
  }
  return chw;
}

/// Auf Länge 1 gebracht; ein Nullvektor bleibt einer.
Float32List normiert(List<double> v) {
  var summe = 0.0;
  for (final x in v) {
    summe += x * x;
  }
  final laenge = math.sqrt(summe);
  final aus = Float32List(v.length);
  if (laenge == 0) return aus;
  for (var i = 0; i < v.length; i++) {
    aus[i] = v[i] / laenge;
  }
  return aus;
}

/// Die Vorauswahl über die CLIP-Einbettung des ganzen Bildes: Ist darauf
/// überhaupt ein Tier zu vermuten?
///
/// Verglichen wird die Bildeinbettung mit den Einbettungen kurzer Sätze –
/// drei für Tiere, zehn für das, was sonst auf Fotos ist – und daraus wie
/// bei CLIP üblich eine Verteilung gerechnet (Faktor 100, Softmax). Die
/// Wahrscheinlichkeit eines Tieres ist die Summe der drei Tiersätze.
///
/// Gemessen an 92 Fotos mit Tieren und 52 ohne: Ab [schwelle] 0,05 kamen
/// 93 % der Tierfotos durch und ein Foto ohne Tier (2 %; darauf standen
/// Pferde vor einem Pflug, die das Bild nicht im Titel trug). Gegenüber
/// dem Erkenner allein fehlten damit zwei Fotos – auf beiden war das Tier
/// winzig oder kaum zu sehen. Die Schwelle ist bewusst niedrig: Was hier
/// fehlt, findet niemand mehr, was zu viel durchkommt, kostet nur einen
/// Lauf des Erkenners.
class Tierschranke {
  Tierschranke(this._tiere, this._andere);

  static const tierSaetze = [
    'a photo of a dog',
    'a photo of a cat',
    'a photo of a horse',
  ];
  static const andereSaetze = [
    'a photo',
    'a photo of a person',
    'a photo of people',
    'a photo of a child',
    'a photo of food',
    'a photo of a landscape',
    'a photo of a building',
    'a photo of a room',
    'a photo of a car',
    'a photo of a toy',
  ];

  static const schwelle = 0.05;

  final List<Float32List> _tiere;
  final List<Float32List> _andere;

  /// Baut die Schranke mit [textEinbettung] (dem CLIP-Textteil).
  static Future<Tierschranke> aus(
    Future<Float32List> Function(String satz) textEinbettung,
  ) async => Tierschranke(
    [for (final s in tierSaetze) normiert(await textEinbettung(s))],
    [for (final s in andereSaetze) normiert(await textEinbettung(s))],
  );

  /// Wie wahrscheinlich auf dem Bild mit der Einbettung [bild] ein Tier
  /// ist (0..1).
  double wahrscheinlichkeit(List<double> bild) {
    final b = normiert(bild);
    double punkt(Float32List t) {
      if (t.length != b.length) return 0;
      var s = 0.0;
      for (var i = 0; i < b.length; i++) {
        s += t[i] * b[i];
      }
      return 100 * s;
    }

    final werte = [
      for (final t in [..._tiere, ..._andere]) punkt(t),
    ];
    final hoechster = werte.reduce(math.max);
    final exp = [for (final w in werte) math.exp(w - hoechster)];
    final summe = exp.fold<double>(0, (a, b) => a + b);
    var tier = 0.0;
    for (var i = 0; i < _tiere.length; i++) {
      tier += exp[i];
    }
    return tier / summe;
  }

  bool laesstDurch(List<double> bild) => wahrscheinlichkeit(bild) >= schwelle;
}

/// Die beiden Modelle der Tiererkennung hinter einer Tür – wie
/// `FaceEngineService` für die Gesichter.
class Tiererkennung {
  Tiererkennung._(this._erkenner, this._einbetter);

  static const erkennerDatei = 'tiere_yolox_s.onnx';
  static const einbetterDatei = 'tiere_dinov2_small.onnx';

  final OrtSession _erkenner;
  final OrtSession _einbetter;

  static bool isAvailable(String modelsDir) =>
      ModelCatalog.dateiVollstaendig(modelsDir, erkennerDatei) &&
      ModelCatalog.dateiVollstaendig(modelsDir, einbetterDatei);

  static Future<Tiererkennung?> load(String modelsDir) async {
    if (!isAvailable(modelsDir)) return null;
    return sitzungenLaden((oeffne) async {
      final erkenner = await oeffne('$modelsDir/$erkennerDatei');
      final einbetter = await oeffne('$modelsDir/$einbetterDatei');
      return Tiererkennung._(erkenner, einbetter);
    });
  }

  /// Die Tiere auf [bild].
  Future<List<Tierbox>> erkenne(img.Image bild) async {
    final eingabe = yoloxEingabe(bild);
    final tensor = await OrtValue.fromList(eingabe.daten, [
      1,
      3,
      yoloxSeite,
      yoloxSeite,
    ]);
    Map<String, OrtValue>? aus;
    try {
      aus = await _erkenner.run({_erkenner.inputNames.first: tensor});
      final roh = await aus[_erkenner.outputNames.first]!.asFlattenedList();
      return yoloxAuswerten([
        for (final v in roh) (v as num).toDouble(),
      ], eingabe.rahmen);
    } finally {
      await tensor.dispose();
      for (final v in aus?.values ?? const <OrtValue>[]) {
        await v.dispose();
      }
    }
  }

  /// Die Einbettung eines Ausschnitts: der Klassenvektor (das erste der
  /// 257 Felder von `last_hidden_state`), auf Länge 1 gebracht.
  Future<Float32List> einbetten(img.Image ausschnitt) async {
    final tensor = await OrtValue.fromList(dinoEingabe(ausschnitt), [
      1,
      3,
      dinoSeite,
      dinoSeite,
    ]);
    Map<String, OrtValue>? aus;
    try {
      aus = await _einbetter.run({_einbetter.inputNames.first: tensor});
      final name = _einbetter.outputNames.contains('last_hidden_state')
          ? 'last_hidden_state'
          : _einbetter.outputNames.first;
      final roh = await aus[name]!.asFlattenedList();
      if (roh.length < einbettungsLaenge) {
        throw StateError('DINOv2 lieferte ${roh.length} Werte');
      }
      return normiert([
        for (var i = 0; i < einbettungsLaenge; i++) (roh[i] as num).toDouble(),
      ]);
    } finally {
      await tensor.dispose();
      for (final v in aus?.values ?? const <OrtValue>[]) {
        await v.dispose();
      }
    }
  }

  /// Länge einer Einbettung (DINOv2-small).
  static const einbettungsLaenge = 384;

  Future<void> dispose() async {
    await _erkenner.close();
    await _einbetter.close();
  }
}
