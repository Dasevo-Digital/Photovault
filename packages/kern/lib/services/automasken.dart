import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// **Automatische Masken (#542): was sie sind und wo sie hinzeigen.**
///
/// Eine automatische Maske wird nicht gezeichnet und nicht angeklickt,
/// sondern im Bild gefunden: das Motiv, der Himmel, der Hintergrund (alles
/// ausser dem Motiv) und die Personen. Gespeichert wird sie wie jede
/// andere – eine Graumaske als PNG im unbeschnittenen, aufrecht gedrehten
/// Bild (`DevelopMasks.maskRelativePath`) –, dazu ihre Art
/// (`DevelopMasks.automatik`). Mit der Art lässt sie sich auf ein anderes
/// Foto übertragen: Dort wird sie neu gesucht, statt die Fläche des
/// Quellbildes mitzunehmen, die im Zielbild irgendwo läge.
///
/// Hier steht nur, was ohne Modell geht: der Himmel ganz, für die übrigen
/// die Punkte, mit denen das Segmentierungsmodell (SAM) gefragt wird. Das
/// Fragen selbst macht die App (siehe `lib/services/automasken.dart`).
enum Automaske {
  motiv,
  himmel,
  hintergrund,
  personen;

  /// Die Art zum gespeicherten Namen; `null` für eine gezeichnete Maske
  /// und für einen Namen, den diese Fassung nicht kennt.
  static Automaske? aus(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return null;
  }

  /// Ob die Art das Segmentierungsmodell braucht. Den Himmel findet die
  /// Farbe allein.
  bool get brauchtModell => this != himmel;
}

/// Ein Gesichtsrahmen, normiert auf das unbeschnittene, aufrechte Bild
/// (wie `Faces.boxX` …).
typedef Gesichtsrahmen = ({double x, double y, double b, double h});

/// Punkte für eine Frage an das Segmentierungsmodell, normiert (0 bis 1)
/// auf das Bild: [vorne] gehört zur Maske, [hinten] nicht.
class Maskenpunkte {
  const Maskenpunkte(this.vorne, [this.hinten = const []]);

  final List<(double, double)> vorne;
  final List<(double, double)> hinten;

  @override
  String toString() => 'Maskenpunkte($vorne, $hinten)';
}

/// Eine automatische Maske, wie sie mit einer Entwicklung weitergegeben
/// wird – in der Zwischenablage, in einer Vorgabe
/// (`DevelopPresets.automaskenJson`): die Art, der Name und die Regler,
/// aber keine Fläche.
class Automaskenvorgabe {
  const Automaskenvorgabe({
    required this.art,
    required this.name,
    this.regler = const {},
  });

  final Automaske art;
  final String name;

  /// Die Regler der Maske, unter den Namen der Spalten von
  /// `DevelopMasks` (`exposure`, `temperature` …). Fehlende sind neutral.
  final Map<String, double> regler;

  Map<String, Object?> alsJson() => {
    'art': art.name,
    'name': name,
    if (regler.isNotEmpty) 'regler': regler,
  };

  /// `null` für einen Eintrag, den diese Fassung nicht lesen kann – etwa
  /// eine Art aus einer neueren.
  static Automaskenvorgabe? ausJson(Object? json) {
    if (json is! Map) return null;
    final art = Automaske.aus(json['art'] as String?);
    if (art == null) return null;
    final regler = <String, double>{};
    if (json['regler'] case final Map werte) {
      for (final MapEntry(:key, :value) in werte.entries) {
        if (key is String && value is num) regler[key] = value.toDouble();
      }
    }
    return Automaskenvorgabe(
      art: art,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : art.name,
      regler: regler,
    );
  }

  /// Die Liste als Text für die Spalte; `null` für eine leere.
  static String? listeAlsJson(List<Automaskenvorgabe> liste) =>
      liste.isEmpty ? null : jsonEncode([for (final v in liste) v.alsJson()]);

  /// Tolerant: Was sich nicht lesen lässt, fällt weg.
  static List<Automaskenvorgabe> listeAus(String? json) {
    if (json == null || json.trim().isEmpty) return const [];
    try {
      final roh = jsonDecode(json);
      if (roh is! List) return const [];
      return [for (final e in roh) ?ausJson(e)];
    } on FormatException {
      return const [];
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Automaskenvorgabe &&
      other.art == art &&
      other.name == name &&
      _gleich(other.regler, regler);

  @override
  int get hashCode => Object.hash(
    art,
    name,
    Object.hashAllUnordered(regler.entries.map((e) => '${e.key}=${e.value}')),
  );

  static bool _gleich(Map<String, double> a, Map<String, double> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}

// --- Himmel ---------------------------------------------------------------

/// Die Himmelsmaske für [bild]: weiss, wo Himmel ist, mit weichem Rand,
/// in der Grösse von [bild]. `null`, wenn keiner zu finden ist (weniger
/// als ein halbes Prozent).
///
/// **Farbe, Helligkeit, Lage.** Himmel ist blau oder hell und kaum
/// gesättigt (Dunst, Wolkendecke), er ist glatt – kein Laub, keine Mauer –,
/// und er hängt oben am Bild. Gesucht wird auf einer kleinen Fassung (die
/// lange Seite um 320 Punkte): Kandidaten nach Farbe und Glätte, von der
/// oberen Kante aus zusammenhängend gewachsen; dabei darf die Fläche auch
/// über weniger eindeutige Punkte wachsen, wenn sie ihrem Nachbarn fast
/// gleichen (Wolkenränder). Kleine Löcher (Vögel, Leitungen) schliesst ein
/// Schliessen, der Rand wird weich und auf voller Grösse an den
/// Farbgrenzen nachgezogen – zwischen Ästen soll Himmel sein, nicht ein
/// Brei aus beidem.
img.Image? himmelsmaske(img.Image bild) {
  final klein = _klein(bild, 320);
  final b = klein.width, h = klein.height;
  final n = b * h;
  final roh = _rgbBytes(klein);
  final hell = Float32List(n);
  for (var i = 0; i < n; i++) {
    hell[i] =
        (0.299 * roh[i * 3] + 0.587 * roh[i * 3 + 1] + 0.114 * roh[i * 3 + 2]) /
        255;
  }
  final glatt = Uint8List(n);
  final kandidat = Uint8List(n);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      final i = y * b + x;
      final gx =
          hell[y * b + math.min(b - 1, x + 1)] -
          hell[y * b + math.max(0, x - 1)];
      final gy =
          hell[math.min(h - 1, y + 1) * b + x] -
          hell[math.max(0, y - 1) * b + x];
      final kante = gx.abs() + gy.abs();
      glatt[i] = kante < 0.12 ? 1 : 0;
      if (kante >= 0.08) continue;
      final r = roh[i * 3] / 255, g = roh[i * 3 + 1] / 255;
      final bl = roh[i * 3 + 2] / 255;
      final hi = math.max(r, math.max(g, bl));
      final lo = math.min(r, math.min(g, bl));
      final saettigung = hi <= 0 ? 0.0 : (hi - lo) / hi;
      final blau = bl > r + 0.04 && bl >= g - 0.02 && hell[i] > 0.25;
      final dunst = hell[i] > 0.6 && saettigung < 0.25;
      if (blau || dunst) kandidat[i] = 1;
    }
  }

  // Wachsen von oben: Saat ist jeder Kandidat in den obersten Zeilen.
  final himmel = Uint8List(n);
  final reihe = <int>[];
  final saatZeilen = math.max(1, (h * 0.04).ceil());
  for (var y = 0; y < saatZeilen; y++) {
    for (var x = 0; x < b; x++) {
      final i = y * b + x;
      if (kandidat[i] == 1) {
        himmel[i] = 1;
        reihe.add(i);
      }
    }
  }
  double abstand(int i, int j) =>
      ((roh[i * 3] - roh[j * 3]).abs() +
          (roh[i * 3 + 1] - roh[j * 3 + 1]).abs() +
          (roh[i * 3 + 2] - roh[j * 3 + 2]).abs()) /
      (3 * 255);
  for (var k = 0; k < reihe.length; k++) {
    final i = reihe[k];
    final x = i % b, y = i ~/ b;
    for (final j in [
      if (x > 0) i - 1,
      if (x < b - 1) i + 1,
      if (y > 0) i - b,
      if (y < h - 1) i + b,
    ]) {
      if (himmel[j] == 1) continue;
      if (kandidat[j] == 1 || (glatt[j] == 1 && abstand(i, j) < 0.035)) {
        himmel[j] = 1;
        reihe.add(j);
      }
    }
  }
  if (reihe.length < n * 0.005) return null;

  // Schliessen (erst weiten, dann schmälern) gegen kleine Löcher.
  final geschlossen = _schmaelern(_weiten(himmel, b, h, 2), b, h, 2);
  // Weicher Rand auf der kleinen Fassung.
  final weich = _weichzeichnen(geschlossen, b, h, 1);

  // Mittlere Farbe von Himmel und Rest – für das Nachziehen der Kanten.
  var hs = [0.0, 0.0, 0.0], rs = [0.0, 0.0, 0.0];
  var hn = 0, rn = 0;
  for (var i = 0; i < n; i++) {
    if (geschlossen[i] == 1) {
      hs = [hs[0] + roh[i * 3], hs[1] + roh[i * 3 + 1], hs[2] + roh[i * 3 + 2]];
      hn++;
    } else {
      rs = [rs[0] + roh[i * 3], rs[1] + roh[i * 3 + 1], rs[2] + roh[i * 3 + 2]];
      rn++;
    }
  }
  final himmelFarbe = [for (final s in hs) s / math.max(1, hn)];
  final restFarbe = [for (final s in rs) s / math.max(1, rn)];

  final grob = img.Image(width: b, height: h);
  for (var i = 0; i < n; i++) {
    final v = (weich[i] * 255).round();
    grob.setPixelRgb(i % b, i ~/ b, v, v, v);
  }
  final gross = img.copyResize(
    grob,
    width: bild.width,
    height: bild.height,
    interpolation: img.Interpolation.linear,
  );
  final quelle = _rgbBytes(bild);
  final weichGross = _rgbBytes(gross);
  final aus = Uint8List(bild.width * bild.height * 3);
  for (var i = 0; i < bild.width * bild.height; i++) {
    final q = i * 3;
    var v = weichGross[q];
    if (v > 8 && v < 247 && rn > 0) {
      // Am Rand entscheidet die Farbe mit: näher am Himmel oder am Rest.
      double d(List<double> f) =>
          (quelle[q] - f[0]).abs() +
          (quelle[q + 1] - f[1]).abs() +
          (quelle[q + 2] - f[2]).abs();
      final zumHimmel = d(himmelFarbe), zumRest = d(restFarbe);
      final anteil = zumRest / math.max(1e-6, zumHimmel + zumRest);
      v = ((v + anteil * 255) / 2).round().clamp(0, 255);
    }
    aus[q] = aus[q + 1] = aus[q + 2] = v;
  }
  return _grauBild(bild.width, bild.height, aus);
}

// --- Motiv und Personen ---------------------------------------------------

/// Wohin das Modell für „Motiv“ gefragt wird.
///
/// **Ein Gesicht zuerst.** Ist ein Gesicht gross genug (ein Prozent der
/// Fläche), ist der Mensch dazu das Motiv: gefragt wird mit dem grössten
/// Gesicht und dem Oberkörper darunter ([personenpunkte]).
///
/// **Sonst das Auffälligste.** Jeder Punkt der kleinen Fassung bekommt,
/// wie wenig er irgendeiner Farbe am Bildrand gleicht – der Rand ist fast
/// immer Hintergrund, auch wenn der aus Himmel und Wiese besteht –, mal
/// wie nah er der Mitte ist. Gefragt wird am Höchsten und, wenn es einen
/// zweiten fast so hohen Gipfel weiter weg gibt, auch dort; Ecken, die
/// sicher nicht dazugehören, gehen als Gegenpunkte mit. Ist nichts
/// auffällig (eine gleichmässige Fläche), bleibt die Mitte.
Maskenpunkte motivpunkte(
  img.Image bild, {
  List<Gesichtsrahmen> gesichter = const [],
}) {
  final groesstes = _groesstes(gesichter);
  if (groesstes != null && groesstes.b * groesstes.h >= 0.01) {
    return personenpunkte([groesstes]).single;
  }
  final klein = _klein(bild, 128);
  final b = klein.width, h = klein.height;
  final roh = _rgbBytes(klein);
  // Proben vom Rand: ein Streifen von 6 % ringsum, je Seite 24 Stellen.
  final rand = <int>[];
  final tiefe = math.max(1, (math.min(b, h) * 0.06).round());
  for (var k = 0; k < 24; k++) {
    final xs = (k + 0.5) / 24 * (b - 1);
    final ys = (k + 0.5) / 24 * (h - 1);
    for (final t in [0, tiefe ~/ 2, tiefe - 1]) {
      rand
        ..add(t * b + xs.round())
        ..add((h - 1 - t) * b + xs.round())
        ..add(ys.round() * b + t)
        ..add(ys.round() * b + (b - 1 - t));
    }
  }
  final werte = Float32List(b * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      final i = y * b + x;
      var naechst = double.infinity;
      for (final j in rand) {
        final d =
            (roh[i * 3] - roh[j * 3]).abs() +
            (roh[i * 3 + 1] - roh[j * 3 + 1]).abs() +
            (roh[i * 3 + 2] - roh[j * 3 + 2]).abs();
        if (d < naechst) naechst = d.toDouble();
      }
      final dx = (x + 0.5) / b - 0.5, dy = (y + 0.5) / h - 0.5;
      final mitte = math.exp(-(dx * dx + dy * dy) / (2 * 0.28 * 0.28));
      werte[i] = naechst / (3 * 255) * mitte;
    }
  }
  final glatt = _weichzeichnen(werte, b, h, 2);
  var beste = 0;
  for (var i = 0; i < glatt.length; i++) {
    if (glatt[i] > glatt[beste]) beste = i;
  }
  final hoechst = glatt[beste];
  (double, double) punkt(int i) => ((i % b + 0.5) / b, (i ~/ b + 0.5) / h);
  if (hoechst < 0.04) return const Maskenpunkte([(0.5, 0.5)]);

  final vorne = [punkt(beste)];
  // Ein zweiter Gipfel, weit genug weg und fast so hoch.
  var zweiter = -1;
  final (bx, by) = punkt(beste);
  for (var i = 0; i < glatt.length; i++) {
    if (glatt[i] < 0.6 * hoechst) continue;
    final (px, py) = punkt(i);
    if (math.sqrt((px - bx) * (px - bx) + (py - by) * (py - by)) < 0.2) {
      continue;
    }
    if (zweiter < 0 || glatt[i] > glatt[zweiter]) zweiter = i;
  }
  if (zweiter >= 0) vorne.add(punkt(zweiter));

  final hinten = <(double, double)>[];
  for (final (ex, ey) in const [
    (0.04, 0.04),
    (0.96, 0.04),
    (0.04, 0.96),
    (0.96, 0.96),
  ]) {
    final i =
        (ey * (h - 1)).round().clamp(0, h - 1) * b +
        (ex * (b - 1)).round().clamp(0, b - 1);
    if (glatt[i] < 0.25 * hoechst) hinten.add((ex, ey));
  }
  return Maskenpunkte(vorne, hinten);
}

/// Je Person eine Frage an das Modell: die Mitte des Gesichts und der
/// Oberkörper darunter (anderthalb Gesichtshöhen tiefer, soweit noch im
/// Bild). Mit beiden Punkten nimmt SAM den ganzen Menschen statt nur das
/// Gesicht. Höchstens die acht grössten Gesichter; winzige (unter einem
/// Promille der Fläche, Leute weit hinten) bleiben weg.
List<Maskenpunkte> personenpunkte(List<Gesichtsrahmen> gesichter) {
  final gross = [
    for (final g in gesichter)
      if (g.b * g.h >= 0.001) g,
  ]..sort((a, b) => (b.b * b.h).compareTo(a.b * a.h));
  return [
    for (final g in gross.take(8))
      Maskenpunkte([
        ((g.x + g.b / 2).clamp(0.0, 1.0), (g.y + g.h / 2).clamp(0.0, 1.0)),
        if (g.y + g.h / 2 + 1.5 * g.h < 0.98)
          ((g.x + g.b / 2).clamp(0.0, 1.0), g.y + g.h / 2 + 1.5 * g.h),
      ]),
  ];
}

Gesichtsrahmen? _groesstes(List<Gesichtsrahmen> gesichter) {
  Gesichtsrahmen? beste;
  for (final g in gesichter) {
    if (beste == null || g.b * g.h > beste.b * beste.h) beste = g;
  }
  return beste;
}

// --- Masken verknüpfen ----------------------------------------------------

/// Die Umkehrung: „Hintergrund“ ist alles ausser dem Motiv.
img.Image umgekehrt(img.Image maske) {
  final roh = _rgbBytes(maske);
  final aus = Uint8List(roh.length);
  for (var i = 0; i < roh.length; i++) {
    aus[i] = 255 - roh[i];
  }
  return _grauBild(maske.width, maske.height, aus);
}

/// Die Vereinigung gleich grosser Masken: je Punkt das Hellste.
img.Image vereinigt(List<img.Image> masken) {
  final erste = masken.first;
  final aus = Uint8List.fromList(_rgbBytes(erste));
  for (final m in masken.skip(1)) {
    final roh = _rgbBytes(m);
    for (var i = 0; i < aus.length && i < roh.length; i++) {
      if (roh[i] > aus[i]) aus[i] = roh[i];
    }
  }
  return _grauBild(erste.width, erste.height, aus);
}

/// Wie viel von [maske] gewählt ist (0 bis 1, halb Gewähltes halb).
double maskenanteil(img.Image maske) {
  final roh = _rgbBytes(maske);
  if (roh.isEmpty) return 0;
  var summe = 0;
  for (var i = 0; i < roh.length; i += 3) {
    summe += roh[i];
  }
  return summe / 255 / (roh.length ~/ 3);
}

// --- Hilfen ---------------------------------------------------------------

img.Image _klein(img.Image bild, int kante) {
  final lang = math.max(bild.width, bild.height);
  if (lang <= kante) return bild;
  return img.copyResize(
    bild,
    width: bild.width >= bild.height ? kante : null,
    height: bild.height > bild.width ? kante : null,
    interpolation: img.Interpolation.average,
  );
}

Uint8List _rgbBytes(img.Image bild) {
  final acht = bild.format == img.Format.uint8 && bild.numChannels == 3
      ? bild
      : bild.convert(format: img.Format.uint8, numChannels: 3);
  return acht.getBytes(order: img.ChannelOrder.rgb);
}

img.Image _grauBild(int b, int h, Uint8List rgb) =>
    img.Image.fromBytes(width: b, height: h, bytes: rgb.buffer, numChannels: 3);

Uint8List _weiten(Uint8List m, int b, int h, int r) {
  final aus = Uint8List(m.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      var v = 0;
      for (
        var j = math.max(0, y - r);
        j <= math.min(h - 1, y + r) && v == 0;
        j++
      ) {
        for (var i = math.max(0, x - r); i <= math.min(b - 1, x + r); i++) {
          if (m[j * b + i] == 1) {
            v = 1;
            break;
          }
        }
      }
      aus[y * b + x] = v;
    }
  }
  return aus;
}

Uint8List _schmaelern(Uint8List m, int b, int h, int r) {
  final aus = Uint8List(m.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      var v = 1;
      for (var j = y - r; j <= y + r && v == 1; j++) {
        for (var i = x - r; i <= x + r; i++) {
          // Ausserhalb des Bildes zählt als gewählt: Sonst frässe das
          // Schmälern den Himmel an der oberen Kante weg.
          if (j < 0 || i < 0 || j >= h || i >= b) continue;
          if (m[j * b + i] == 0) {
            v = 0;
            break;
          }
        }
      }
      aus[y * b + x] = v;
    }
  }
  return aus;
}

/// Ein Kastenfilter mit Radius [r]; [m] als 0/1 oder als Werte.
Float32List _weichzeichnen(List<num> m, int b, int h, int r) {
  final aus = Float32List(b * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < b; x++) {
      var s = 0.0;
      var n = 0;
      for (var j = math.max(0, y - r); j <= math.min(h - 1, y + r); j++) {
        for (var i = math.max(0, x - r); i <= math.min(b - 1, x + r); i++) {
          s += m[j * b + i];
          n++;
        }
      }
      aus[y * b + x] = s / n;
    }
  }
  return aus;
}
