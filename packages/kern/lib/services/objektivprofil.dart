import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Verzeichnung, Farbquerfehler und Randabdunklung eines Objektivs für eine
/// Aufnahme (#792): die fertig ausgewerteten Beiwerte eines Lensfun-Profils
/// (siehe lensfun_datenbank.dart) und die Handregler des Entwickelns.
///
/// **Reine Rechnung ohne Flutter.** Der Shader (develop_adjustments.frag),
/// Core Image (Entwicklungseffekte.swift), der Browser (entwickeln.js) und
/// eine Rechnung auf der CPU ([wendeObjektivprofilAn], etwa für einen
/// Server ohne Grafikkarte) setzen dieselben Formeln um. Hier stehen sie
/// einmal in Dart, mit Tests an bekannten Werten.
///
/// **Die Richtung.** Alle Formeln führen vom korrigierten Bild ins
/// aufgenommene: Ein Punkt des Ergebnisses holt seine Farbe von dort, wo
/// das Objektiv ihn hingelegt hat. So steht es auch in Lensfun
/// (`R_d = R_u · …`), und so braucht kein Renderweg eine Umkehrung.
///
/// **Die Einheit.** Jeder Renderweg rechnet mit dem Abstand von der
/// Bildmitte in halben Bilddiagonalen ([r] = 1 in der Ecke). Lensfun misst
/// anders, und zwar zweifach, wie Hugin: die Verzeichnung und den
/// Farbquerfehler in halben kurzen Seiten, die Randabdunklung in halben
/// Diagonalen – beides bezogen auf den Sensor, an dem kalibriert wurde.
/// [verzeichnungsmass], [farbquerfehlermass] und [randabdunklungsmass]
/// rechnen die halben Diagonalen der Aufnahme in diese Einheiten um; sie
/// enthalten den Unterschied der Cropfaktoren und das Seitenverhältnis der
/// Kalibrierung. Drei statt zwei, weil die drei Teile aus verschiedenen
/// Kalibrierungen desselben Objektivs stammen können.
class Objektivprofil {
  const Objektivprofil({
    this.verzeichnung = neutraleVerzeichnung,
    this.rot = neutralerFarbquerfehler,
    this.blau = neutralerFarbquerfehler,
    this.randabdunklung = neutraleRandabdunklung,
    this.verzeichnungsmass = 1,
    this.farbquerfehlermass = 1,
    this.randabdunklungsmass = 1,
    this.handVerzeichnung = 0,
    this.handRandabdunklung = 0,
    this.handRot = 0,
    this.handBlau = 0,
  });

  /// Kein Profil, keine Handregler: das Bild bleibt, wie es ist.
  static const neutral = Objektivprofil();

  static const neutraleVerzeichnung = <double>[1, 0, 0, 0, 0];
  static const neutralerFarbquerfehler = <double>[1, 0, 0];
  static const neutraleRandabdunklung = <double>[0, 0, 0];

  /// Die Verzeichnung als Polynom `v0 + v1·x + v2·x² + v3·x³ + v4·x⁴` im
  /// Abstand `x` in Lensfun-Einheiten (halbe kurze Seiten der
  /// Kalibrierung): um diesen Faktor liegt der Punkt im aufgenommenen Bild
  /// weiter aussen. Alle drei Lensfun-Modelle passen hinein:
  ///
  /// ```
  /// poly3   R_d = R_u · (1 − k1 + k1·R_u²)
  /// poly5   R_d = R_u · (1 + k1·R_u² + k2·R_u⁴)
  /// ptlens  R_d = R_u · (a·R_u³ + b·R_u² + c·R_u + 1 − a − b − c)
  /// ```
  final List<double> verzeichnung;

  /// Farbquerfehler je für Rot und Blau als `v + c·x + b·x²` (Lensfun
  /// `poly3`; `linear` ist `[k, 0, 0]`), angewandt auf die Stelle, von der
  /// Grün kommt: Rot liegt um diesen Faktor weiter aussen als Grün.
  final List<double> rot;
  final List<double> blau;

  /// Randabdunklung nach Pablo d'Angelo (Lensfun `pa`): das Objektiv lässt
  /// im Abstand `y` (halbe Diagonalen der Kalibrierung) nur
  /// `1 + k1·y² + k2·y⁴ + k3·y⁶` des Lichts durch.
  final List<double> randabdunklung;

  /// Halbe Diagonalen der Aufnahme → halbe kurze Seiten der Kalibrierung
  /// der Verzeichnung.
  final double verzeichnungsmass;

  /// Dasselbe für die Kalibrierung des Farbquerfehlers.
  final double farbquerfehlermass;

  /// Halbe Diagonalen der Aufnahme → halbe Diagonalen der Kalibrierung.
  final double randabdunklungsmass;

  /// Handregler, je −1..1 (#792), für Objektive ohne Profil oder zum
  /// Nachsteuern. Sie wirken zusätzlich zum Profil.
  ///
  /// [handVerzeichnung] positiv gleicht tonnenförmige Verzeichnung aus
  /// (die Ecken rücken nach aussen), negativ kissenförmige.
  final double handVerzeichnung;

  /// Positiv hellt die Ecken auf, negativ dunkelt sie ab.
  final double handRandabdunklung;

  /// Positiv holt Rot bzw. Blau von weiter aussen als Grün.
  final double handRot;
  final double handBlau;

  /// Wie stark die Handregler bei ±1 greifen – in jedem Renderweg dieselben
  /// Zahlen. Verzeichnung: 12 % in der Ecke. Randabdunklung: eine Blende in
  /// der Ecke beim Aufhellen. Farbquerfehler: ein Tausendstel des Abstands,
  /// bei 24 Megapixeln 3,6 Punkte in der Ecke.
  static const handVerzeichnungsbeiwert = 0.12;
  static const handRandbeiwert = 0.5;
  static const handFarbbeiwert = 0.001;

  /// Höchstens so stark hellt die Korrektur der Randabdunklung auf; ein
  /// Profil, das weiter draussen nichts mehr taugt, soll die Ecken nicht
  /// ins Weisse treiben.
  static const hoechsteAufhellung = 8.0;

  /// Ob das Lensfun-Profil etwas korrigiert (ohne die Handregler).
  bool get hatProfil =>
      !_gleich(verzeichnung, neutraleVerzeichnung) ||
      !_gleich(rot, neutralerFarbquerfehler) ||
      !_gleich(blau, neutralerFarbquerfehler) ||
      !_gleich(randabdunklung, neutraleRandabdunklung);

  bool get hatVerzeichnung => !_gleich(verzeichnung, neutraleVerzeichnung);
  bool get hatFarbquerfehler =>
      !_gleich(rot, neutralerFarbquerfehler) ||
      !_gleich(blau, neutralerFarbquerfehler);
  bool get hatRandabdunklung =>
      !_gleich(randabdunklung, neutraleRandabdunklung);

  /// Ob gar nichts zu rechnen ist – dann lässt jeder Renderweg den
  /// Schritt weg.
  bool get istNeutral =>
      !hatProfil &&
      handVerzeichnung == 0 &&
      handRandabdunklung == 0 &&
      handRot == 0 &&
      handBlau == 0;

  /// Ob Punkte verschoben werden (sonst wird nur aufgehellt).
  bool get verschiebt =>
      hatVerzeichnung ||
      hatFarbquerfehler ||
      handVerzeichnung != 0 ||
      handRot != 0 ||
      handBlau != 0;

  /// Dasselbe ohne die Verzeichnung des Profils – wenn eine andere Quelle
  /// sie schon korrigiert (die Daten einer Sony-Kamera, siehe
  /// objektivkorrektur.dart).
  Objektivprofil ohneVerzeichnung() =>
      kopie(verzeichnung: neutraleVerzeichnung);

  /// Dasselbe ohne das Lensfun-Profil, nur mit den Handreglern – wenn Core
  /// Image das Objektiv selbst kennt.
  Objektivprofil ohneProfil() => Objektivprofil(
    handVerzeichnung: handVerzeichnung,
    handRandabdunklung: handRandabdunklung,
    handRot: handRot,
    handBlau: handBlau,
  );

  /// Das Profil mit diesen Handreglern.
  Objektivprofil mitHandreglern({
    required double verzeichnung,
    required double randabdunklung,
    required double rot,
    required double blau,
  }) => kopie(
    handVerzeichnung: verzeichnung,
    handRandabdunklung: randabdunklung,
    handRot: rot,
    handBlau: blau,
  );

  Objektivprofil kopie({
    List<double>? verzeichnung,
    List<double>? rot,
    List<double>? blau,
    List<double>? randabdunklung,
    double? handVerzeichnung,
    double? handRandabdunklung,
    double? handRot,
    double? handBlau,
  }) => Objektivprofil(
    verzeichnung: verzeichnung ?? this.verzeichnung,
    rot: rot ?? this.rot,
    blau: blau ?? this.blau,
    randabdunklung: randabdunklung ?? this.randabdunklung,
    verzeichnungsmass: verzeichnungsmass,
    farbquerfehlermass: farbquerfehlermass,
    randabdunklungsmass: randabdunklungsmass,
    handVerzeichnung: handVerzeichnung ?? this.handVerzeichnung,
    handRandabdunklung: handRandabdunklung ?? this.handRandabdunklung,
    handRot: handRot ?? this.handRot,
    handBlau: handBlau ?? this.handBlau,
  );

  /// Um welchen Faktor der Punkt im Abstand [r] (halbe Diagonalen des
  /// Ergebnisses) im aufgenommenen Bild weiter aussen liegt – für Grün.
  double faktor(double r) {
    final x = r * verzeichnungsmass;
    final v = verzeichnung;
    final profil = v[0] + x * (v[1] + x * (v[2] + x * (v[3] + x * v[4])));
    return profil * (1 - handVerzeichnungsbeiwert * handVerzeichnung * r * r);
  }

  /// Um welchen Faktor Rot weiter aussen liegt als Grün, das im Abstand
  /// [rGruen] (halbe Diagonalen) aufgenommen wurde.
  double faktorRot(double rGruen) =>
      _farbe(rot, rGruen) * (1 + handFarbbeiwert * handRot);

  /// Dasselbe für Blau.
  double faktorBlau(double rGruen) =>
      _farbe(blau, rGruen) * (1 + handFarbbeiwert * handBlau);

  double _farbe(List<double> k, double rGruen) {
    final x = rGruen * farbquerfehlermass;
    return k[0] + x * (k[1] + x * k[2]);
  }

  /// Wie viel Licht das Objektiv an der Stelle [rQuelle] (halbe Diagonalen
  /// des aufgenommenen Bildes) durchliess, samt Handregler: 1 in der
  /// Mitte, darunter zum Rand hin.
  double durchlass(double rQuelle) {
    final y = rQuelle * randabdunklungsmass;
    final y2 = y * y;
    final k = randabdunklung;
    final profil = 1 + y2 * (k[0] + y2 * (k[1] + y2 * k[2]));
    return profil *
        (1 - handRandbeiwert * handRandabdunklung * rQuelle * rQuelle);
  }

  /// Der Faktor, mit dem der lineare Farbwert an der Stelle [rQuelle]
  /// malgenommen wird, damit die Ecken so hell werden wie die Mitte.
  double aufhellung(double rQuelle) =>
      1 / math.max(durchlass(rQuelle), 1 / hoechsteAufhellung);

  /// Der Massstab, mit dem das korrigierte Bild den Rahmen genau füllt:
  /// ohne leere Ränder und ohne mehr abzuschneiden als nötig.
  ///
  /// Ein Punkt am Rand des Ergebnisses im Abstand `r` holt seine Farbe aus
  /// `s · r · faktor(s · r)` (für Rot und Blau noch mit ihrem Faktor); das
  /// muss im Rahmen der Aufnahme bleiben. Weil jede Verschiebung entlang
  /// des Strahls zur Mitte läuft, ist das genau dann so, wenn
  /// `s · faktor(s · r) ≤ 1` für jeden Abstand, den der Rand überstreicht:
  /// von der Mitte der langen Kante (halbe kurze Seite) bis zur Ecke. Der
  /// Massstab steckt auf beiden Seiten; wenige Schritte des Einsetzens
  /// genügen, weil der Faktor nahe 1 liegt. Dieselbe Regel wie
  /// [SonyVerzeichnung.massstab], dort ohne Farben.
  double massstab(int breite, int hoehe) {
    if (!verschiebt || breite <= 0 || hoehe <= 0) return 1;
    final innen = math.min(breite, hoehe) / math.sqrt(_q(breite) + _q(hoehe));
    var s = 1.0;
    for (var schritt = 0; schritt < 30; schritt++) {
      var groesster = 0.0;
      for (var k = 0; k <= 64; k++) {
        final r = s * (innen + (1 - innen) * k / 64);
        final g = faktor(r);
        final rg = r * g;
        final m = g * math.max(1, math.max(faktorRot(rg), faktorBlau(rg)));
        if (m > groesster) groesster = m;
      }
      if (groesster <= 0) return 1;
      final neu = (1 / groesster).clamp(0.5, 2.0);
      if ((neu - s).abs() < 1e-12) return neu;
      s = neu;
    }
    return s;
  }

  /// Wo der Punkt (x, y) des Ergebnisses im aufgenommenen Bild liegt, je
  /// für Rot, Grün und Blau, und wie stark dort aufzuhellen ist.
  ///
  /// Koordinaten in Punkten, (0, 0) ist die linke obere Ecke des ersten
  /// Punkts, seine Mitte liegt bei (0,5, 0,5) – wie `gl_FragCoord` im
  /// Shader. [s] ist [massstab] für dieses Bild.
  Quellpunkte quelle(double x, double y, int breite, int hoehe, double s) {
    final cx = breite / 2, cy = hoehe / 2;
    final halbeDiagonale = math.sqrt(_q(breite) + _q(hoehe)) / 2;
    final dx = (x - cx) * s, dy = (y - cy) * s;
    final r = math.sqrt(dx * dx + dy * dy) / halbeDiagonale;
    final g = faktor(r);
    final gx = dx * g, gy = dy * g;
    final rg = r * g;
    final fr = faktorRot(rg), fb = faktorBlau(rg);
    return Quellpunkte(
      rotX: cx + gx * fr,
      rotY: cy + gy * fr,
      gruenX: cx + gx,
      gruenY: cy + gy,
      blauX: cx + gx * fb,
      blauY: cy + gy * fb,
      aufhellung: aufhellung(rg),
    );
  }

  /// Alles, was ein Renderweg ohne diese Klasse braucht (Core Image über
  /// den Kanal, die Uniforms des Shaders): die Beiwerte des Profils, die
  /// drei Masse und die Handregler schon mit ihren Beiwerten verrechnet,
  /// damit die Zahlen 0,12, 0,5 und 0,001 nur hier stehen.
  ///
  /// Damit rechnet jeder Weg genau wie [quelle]:
  ///
  /// ```
  /// x  = r · verzeichnungsmass
  /// g  = (v0 + v1·x + v2·x² + v3·x³ + v4·x⁴) · (1 − handVerzeichnung · r²)
  /// rg = r · g
  /// t  = rg · farbquerfehlermass
  /// fR = (rot0 + rot1·t + rot2·t²) · handRot        (Blau ebenso)
  /// y  = rg · randabdunklungsmass
  /// d  = (1 + k1·y² + k2·y⁴ + k3·y⁶) · (1 − handRandabdunklung · rg²)
  /// Aufhellung = 1 / max(d, 1 / hoechsteAufhellung)
  /// ```
  Map<String, Object> alsKanalwerte() => {
    'verzeichnung': verzeichnung,
    'rot': rot,
    'blau': blau,
    'randabdunklung': randabdunklung,
    'verzeichnungsmass': verzeichnungsmass,
    'farbquerfehlermass': farbquerfehlermass,
    'randabdunklungsmass': randabdunklungsmass,
    'handVerzeichnung': handVerzeichnungsbeiwert * handVerzeichnung,
    'handRandabdunklung': handRandbeiwert * handRandabdunklung,
    'handRot': 1 + handFarbbeiwert * handRot,
    'handBlau': 1 + handFarbbeiwert * handBlau,
    'hoechsteAufhellung': hoechsteAufhellung,
  };

  @override
  bool operator ==(Object other) =>
      other is Objektivprofil &&
      _gleich(verzeichnung, other.verzeichnung) &&
      _gleich(rot, other.rot) &&
      _gleich(blau, other.blau) &&
      _gleich(randabdunklung, other.randabdunklung) &&
      verzeichnungsmass == other.verzeichnungsmass &&
      farbquerfehlermass == other.farbquerfehlermass &&
      randabdunklungsmass == other.randabdunklungsmass &&
      handVerzeichnung == other.handVerzeichnung &&
      handRandabdunklung == other.handRandabdunklung &&
      handRot == other.handRot &&
      handBlau == other.handBlau;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(verzeichnung),
    Object.hashAll(rot),
    Object.hashAll(blau),
    Object.hashAll(randabdunklung),
    verzeichnungsmass,
    farbquerfehlermass,
    randabdunklungsmass,
    handVerzeichnung,
    handRandabdunklung,
    handRot,
    handBlau,
  );

  static double _q(int v) => v.toDouble() * v;

  static bool _gleich(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Siehe [Objektivprofil.quelle].
class Quellpunkte {
  const Quellpunkte({
    required this.rotX,
    required this.rotY,
    required this.gruenX,
    required this.gruenY,
    required this.blauX,
    required this.blauY,
    required this.aufhellung,
  });

  final double rotX, rotY, gruenX, gruenY, blauX, blauY;
  final double aufhellung;
}

/// Korrigiert [bild] nach [p] auf der CPU: Jeder Punkt holt Rot, Grün und
/// Blau bilinear von seiner Stelle im aufgenommenen Bild, die Helligkeit
/// wird linear aufgehellt. Dieselbe Rechnung wie im Shader; gedacht als
/// Vergleich in Tests und für einen Renderweg ohne Grafikkarte.
///
/// Stellen ausserhalb des Bildes nehmen den nächsten Randpunkt, wie die
/// Textur im Shader (clamp to edge). Mit [Objektivprofil.massstab] kommt
/// das nur in Bruchteilen eines Punkts vor.
img.Image wendeObjektivprofilAn(img.Image bild, Objektivprofil p) {
  if (p.istNeutral) return bild;
  final breite = bild.width, hoehe = bild.height;
  final quelle = bild
      .convert(numChannels: 3)
      .getBytes(order: img.ChannelOrder.rgb);
  final ziel = Uint8List(breite * hoehe * 3);
  final s = p.massstab(breite, hoehe);

  // Bilinear in Punktmitten: die Stelle (x, y) liegt zwischen den Punkten
  // um (x − 0,5, y − 0,5).
  double kanal(double x, double y, int c) {
    final px = (x - 0.5).clamp(0.0, breite - 1.0);
    final py = (y - 0.5).clamp(0.0, hoehe - 1.0);
    final x0 = px.floor(), y0 = py.floor();
    final x1 = math.min(x0 + 1, breite - 1), y1 = math.min(y0 + 1, hoehe - 1);
    final fx = px - x0, fy = py - y0;
    double w(int xx, int yy) => quelle[(yy * breite + xx) * 3 + c].toDouble();
    final oben = w(x0, y0) + (w(x1, y0) - w(x0, y0)) * fx;
    final unten = w(x0, y1) + (w(x1, y1) - w(x0, y1)) * fx;
    return oben + (unten - oben) * fy;
  }

  // Wie im Shader: erst zwischen den sRGB-Werten mitteln (das tut die
  // Textur), dann linear aufhellen.
  int zuByte(double wert, double aufhellung) {
    if (aufhellung == 1) return wert.round().clamp(0, 255);
    final l = srgbNachLinear(wert / 255) * aufhellung;
    return (linearNachSrgb(l) * 255).round().clamp(0, 255);
  }

  for (var y = 0; y < hoehe; y++) {
    for (var x = 0; x < breite; x++) {
      final q = p.quelle(x + 0.5, y + 0.5, breite, hoehe, s);
      final o = (y * breite + x) * 3;
      ziel[o] = zuByte(kanal(q.rotX, q.rotY, 0), q.aufhellung);
      ziel[o + 1] = zuByte(kanal(q.gruenX, q.gruenY, 1), q.aufhellung);
      ziel[o + 2] = zuByte(kanal(q.blauX, q.blauY, 2), q.aufhellung);
    }
  }
  return img.Image.fromBytes(
    width: breite,
    height: hoehe,
    bytes: ziel.buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
}

/// sRGB → linear, wie srgbToLinear in den Shadern.
double srgbNachLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// linear → sRGB, wie linearToSrgb in den Shadern.
double linearNachSrgb(double c) {
  if (c <= 0) return 0;
  return c <= 0.0031308
      ? c * 12.92
      : 1.055 * math.pow(c, 1 / 2.4).toDouble() - 0.055;
}
