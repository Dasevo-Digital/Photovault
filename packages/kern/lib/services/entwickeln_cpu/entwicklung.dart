/// Die Entwicklung auf dem Prozessor (#793): dieselbe Kette wie
/// `Entwicklungsrechnung` im Paket zierbild (Linux, Windows, Handy-App),
/// nur ohne Grafikkarte und ohne Flutter – für den Server, der
/// „JPEG – volle Grösse“ aus dem Original rechnet.
///
/// **Die Kette.** Ausgangsbild → (Objektivprofil, #792) → Entwickeln-
/// Shader → Nachbarpixel-Stufen → je Maske: dieselben Stufen mit den
/// Reglern der Maske auf einer Kopie, dann darübergelegt → Zuschnitt und
/// Drehung → JPEG. Die Reihenfolge und jede Bedingung stehen wie in
/// `Entwicklungsrechnung._zeichne` und `wendeNachbarnAn`.
///
/// **Speicher.** Jedes Bild ist ein [Bildpuffer] mit drei Bytes je
/// Punkt. Ohne Masken liegen höchstens zwei zugleich im Speicher (Bild und
/// weichgezeichnete Fassung), mit Masken drei und die Maske – bei 45
/// Megapixeln also gut 400 MB. Gerechnet wird an Ort und Stelle, wo die
/// Stufe es erlaubt.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../bildzuschnitt.dart';
import '../develop_color.dart';
import '../dunstkarte.dart';
import '../entwicklungswerte.dart';
import '../nachbarregler.dart';
import '../objektivprofil.dart';
import 'bildpuffer.dart';
import 'rechenkreis.dart';
import 'stufen.dart';

export 'bildpuffer.dart';
export 'rechenkreis.dart'
    show Rechenkreis, EntwicklungAbgebrochen, HelferFehler;
export 'stufen.dart' show Objektivabbildung;

/// Eine eigene Abbildung statt der aus den Reglern, für Tests.
///
/// Bekommt die Masse des dekodierten Ausgangsbildes und gibt die
/// Abbildung zurück, mit der [Prozessorentwicklung] es umrechnet – oder
/// `null` für keine. Gefragt wird nur, wenn die Objektivkorrektur des
/// Fotos eingeschaltet ist ([DevelopAdjustments.lensCorrectionEnabled]).
///
/// Ohne sie gilt [DevelopAdjustments.objektiv]: das Lensfun-Profil (#792),
/// das der Aufrufer mit [DevelopAdjustments.mitObjektivprofil] angehängt
/// hat, und die Handregler – diese auch bei ausgeschalteter Korrektur,
/// wie im Shader.
typedef Objektivprofilschritt =
    Future<Objektivabbildung?> Function(int breite, int hoehe);

/// Die Abbildung eines [Objektivprofil]s für ein Bild von [breite] ×
/// [hoehe] Punkten: genau [Objektivprofil.quelle] mit seinem
/// [Objektivprofil.massstab], so wie der Shader rechnet.
class Profilabbildung extends Objektivabbildung {
  Profilabbildung(this.profil, this.breite, this.hoehe)
    : _massstab = profil.massstab(breite, hoehe);

  final Objektivprofil profil;
  final int breite;
  final int hoehe;
  final double _massstab;

  @override
  void quelle(double x, double y, Float64List aus) {
    final q = profil.quelle(x, y, breite, hoehe, _massstab);
    aus[0] = q.rotX;
    aus[1] = q.rotY;
    aus[2] = q.gruenX;
    aus[3] = q.gruenY;
    aus[4] = q.blauX;
    aus[5] = q.blauY;
    aus[6] = q.aufhellung;
  }
}

/// Der Stand der Rechnung. Steigt, sobald dieselben Regler ein anderes
/// Bild ergeben (eine neue Stufe, ein geänderter Schritt, ein Objektivprofil
/// aus #792) – der Server nimmt ihn in den Schlüssel seiner
/// zwischengespeicherten Entwicklungen, damit keine veraltete bleibt.
///
/// 2: das Objektivprofil und die Handregler des Objektivs (#792).
const prozessorentwicklungStand = 2;

/// Eine Maske für [Prozessorentwicklung.entwickleMitMasken]: die Datei
/// der Maske (Graustufen-PNG, weiß = ausgewählt) und ihre Regler.
class Prozessormaske {
  const Prozessormaske(this.datei, this.regler);

  final String datei;
  final DevelopAdjustments regler;
}

/// Eine Maske liess sich nicht lesen (fehlt oder ist kaputt).
class MaskeNichtLesbar implements Exception {
  const MaskeNichtLesbar(this.datei);

  final String datei;

  @override
  String toString() => 'pv_maske_fehlt: $datei';
}

/// Das Ausgangsbild liess sich nicht dekodieren.
class BildNichtLesbar implements Exception {
  const BildNichtLesbar([this.grund = '']);

  final String grund;

  @override
  String toString() => 'pv_bild_nicht_lesbar $grund';
}

/// Das Ausgangsbild hat mehr Punkte, als die Rechnung annimmt
/// ([Prozessorentwicklung.entwickleZuJpeg] mit `hoechstensPunkte`).
class BildZuGross implements Exception {
  const BildZuGross(this.breite, this.hoehe);

  final int breite, hoehe;

  @override
  String toString() => 'pv_bild_zu_gross: $breite x $hoehe';
}

/// Die Kette über einem [Rechenkreis].
///
/// **Wem die Puffer gehören.** Jeder Puffer, den die Kette anlegt oder
/// bekommt, steht in ihrer Liste, bis sie ihn freigibt; [raeumeAuf] gibt
/// den Rest frei, auch nach einem Fehler oder Abbruch. Wer die Schritte
/// einzeln aufruft (die Tests), liest das Ergebnis und ruft danach
/// [raeumeAuf]. [entwickleZuJpeg] tut beides selbst.
class Prozessorentwicklung {
  Prozessorentwicklung(this.kreis, {this.abgebrochen, this.fortschritt});

  final Rechenkreis kreis;

  /// Wird vor jedem Streifen gefragt; sagt es ja, bricht die Rechnung mit
  /// [EntwicklungAbgebrochen] ab.
  final bool Function()? abgebrochen;

  /// Bekommt nach jedem Schritt den Anteil der Arbeit (0..1).
  final void Function(double anteil)? fortschritt;

  final _lebend = <Bildpuffer>{};
  var _getan = 0.0;
  var _gesamt = 1.0;

  /// Die ganze Kette von der Datei bis zum JPEG.
  ///
  /// [quelle] ist die Bilddatei (JPEG, PNG, WebP, TIFF … – was
  /// `package:image` liest) oder, wenn gesetzt, [bytes] deren Inhalt (zum
  /// Beispiel das Zwischenbild eines RAW). Wirft [BildNichtLesbar],
  /// [MaskeNichtLesbar], [EntwicklungAbgebrochen] oder, mit
  /// [hoechstensPunkte], [BildZuGross] – das schon nach dem Kopf der
  /// Datei, bevor der Speicher für das ganze Bild belegt ist.
  Future<Uint8List> entwickleZuJpeg({
    String? quelle,
    Uint8List? bytes,
    required DevelopAdjustments regler,
    List<Prozessormaske> masken = const [],
    int qualitaet = 90,
    Objektivprofilschritt? objektivprofil,
    int? hoechstensPunkte,
  }) async {
    final objektiv = regler.objektiv;
    final mitObjektiv = objektivprofil != null
        ? regler.lensCorrectionEnabled
        : !objektiv.istNeutral;
    // Dekodieren und Kodieren zählen je drei Durchgänge.
    _gesamt = planeArbeit(regler, masken) + 6 + (mitObjektiv ? 1 : 0);
    _getan = 0;
    try {
      var bild = await dekodiere(
        quelle: quelle,
        bytes: bytes,
        hoechstensPunkte: hoechstensPunkte,
      );
      _schritt(3);
      // Vor allen Reglern wie im Shader: Zuschnitt und Masken beziehen
      // sich auf das entzerrte Bild.
      final abbildung = !mitObjektiv
          ? null
          : objektivprofil != null
          ? await objektivprofil(bild.breite, bild.hoehe)
          : Profilabbildung(objektiv, bild.breite, bild.hoehe);
      if (mitObjektiv && abbildung == null) _schritt(1);
      bild = await entwickleMitMasken(
        bild,
        regler,
        masken,
        objektiv: abbildung,
      );
      bild = await schneide(bild, regler.zuschnitt);
      _schritt(1);
      final jpeg = await kodiere(bild, qualitaet);
      _getan = _gesamt;
      fortschritt?.call(1);
      return jpeg;
    } finally {
      raeumeAuf();
    }
  }

  /// Gibt jeden Puffer frei, den die Kette noch hält.
  void raeumeAuf() {
    for (final b in _lebend) {
      b.freigeben();
    }
    _lebend.clear();
  }

  /// Nimmt [b] in die Liste der Kette – er wird mit [raeumeAuf] frei.
  Bildpuffer uebernimm(Bildpuffer b) {
    _lebend.add(b);
    return b;
  }

  Bildpuffer _neu(int breite, int hoehe, {int kanaele = 3}) =>
      uebernimm(Bildpuffer.neu(breite, hoehe, kanaele: kanaele));

  void _frei(Bildpuffer b) {
    if (_lebend.remove(b)) b.freigeben();
  }

  /// Wie viele Einheiten Arbeit die Regler ungefähr machen – für den
  /// Fortschritt. Ein Durchgang über das ganze Bild ist eine Einheit.
  static double planeArbeit(DevelopAdjustments a, List<Prozessormaske> masken) {
    double block(DevelopAdjustments r) {
      var n = istNeutralerDurchgang(r) ? 0.0 : 1.0;
      if (!brauchtNachbarn(r)) return n;
      if (r.sharpness < 0) n += 2;
      if (r.sharpness > 0) n += 3;
      if (r.noiseReduction > 0) n += 3;
      if (r.defringePurple > 0 || r.defringeGreen > 0) n += 1;
      if (r.dehaze != 0) n += 2;
      if (r.structure != 0) n += 3;
      if (r.clarity != 0) n += 2;
      if (r.clarity != 0 || r.vignette != 0 || r.grain != 0) n += 1;
      return n;
    }

    var n = block(a);
    for (final m in masken) {
      n += 2 + block(m.regler);
    }
    return n + 1;
  }

  void _schritt(double einheiten) {
    _getan += einheiten;
    fortschritt?.call(math.min(1, _getan / _gesamt));
  }

  Future<void> _verteile(
    Teilaufgabe aufgabe,
    int teile, {
    int mindestens = 8,
  }) async {
    if (abgebrochen?.call() ?? false) throw const EntwicklungAbgebrochen();
    await kreis.verteile(
      aufgabe,
      teile,
      mindestens: mindestens,
      abgebrochen: abgebrochen,
    );
  }

  /// Dekodiert [quelle] (Pfad) oder [bytes] in einem Helfer.
  Future<Bildpuffer> dekodiere({
    String? quelle,
    Uint8List? bytes,
    int? hoechstensPunkte,
  }) async {
    final (adresse, breite, hoehe) = await kreis.einzeln(
      _Dekodierung(
        pfad: quelle,
        bytes: bytes == null ? null : TransferableTypedData.fromList([bytes]),
        hoechstensPunkte: hoechstensPunkte,
      ),
    );
    return uebernimm(Bildpuffer.vonAdresse(adresse, breite, hoehe));
  }

  /// Rechnet [bild] mit der Abbildung eines Objektivprofils um (#792).
  Future<Bildpuffer> verzerre(Bildpuffer bild, Objektivabbildung a) async {
    final ziel = _neu(bild.breite, bild.hoehe);
    await _verteile(Verzerrungsstufe(bild, ziel, a), bild.hoehe);
    _frei(bild);
    _schritt(1);
    return ziel;
  }

  /// Entwickelt [bild] mit [a] und legt jede Maske darüber; mit
  /// [objektiv] vorher entzerrt (#792), siehe [entwickle].
  Future<Bildpuffer> entwickleMitMasken(
    Bildpuffer bild,
    DevelopAdjustments a,
    List<Prozessormaske> masken, {
    Objektivabbildung? objektiv,
  }) async {
    var aktuell = await entwickle(bild, a, objektiv: objektiv);
    for (final m in masken) {
      final maske = await _ladeMaske(m.datei);
      _schritt(1);
      // Die Regler der Maske auf den AKTUELLEN Stand, wie im Shader-Weg:
      // Die globalen Regler bleiben auch in der Maske erhalten, mehrere
      // Masken wirken nacheinander.
      final kopie = uebernimm(aktuell.kopie());
      final angepasst = await entwickle(kopie, m.regler);
      await _verteile(Maskenmischung(aktuell, angepasst, maske), aktuell.hoehe);
      _frei(angepasst);
      _frei(maske);
      _schritt(1);
    }
    return aktuell;
  }

  /// Ob der Entwickeln-Shader mit [a] jedes Byte unverändert liesse –
  /// dann spart die Kette den Durchgang. Der Weg über das lineare Licht
  /// und zurück trifft jedes Byte wieder genau.
  static bool istNeutralerDurchgang(DevelopAdjustments a) {
    final t = a.temperature;
    final weissNeutral =
        t == null || (t.clamp(2000.0, 21125.0) == 6500 && (a.tint ?? 0) == 0);
    return a.exposure == 0 &&
        weissNeutral &&
        a.contrast == 0 &&
        a.shadows.abs() <= 0.001 &&
        a.highlights.abs() <= 0.001 &&
        a.toneCurve.istNeutral &&
        !a.brauchtFarbwuerfel;
  }

  /// Ein Durchgang des Entwickeln-Shaders über [bild] (an Ort und
  /// Stelle), danach die Nachbarpixel-Stufen.
  ///
  /// Mit [objektiv] wird [bild] vorher entzerrt (#792) – im selben
  /// Durchgang wie die Regler, wie im Shader, sonst für sich
  /// ([verzerre]). [bild] ist danach freigegeben.
  Future<Bildpuffer> entwickle(
    Bildpuffer bild,
    DevelopAdjustments a, {
    Objektivabbildung? objektiv,
  }) async {
    uebernimm(bild);
    if (objektiv != null && istNeutralerDurchgang(a)) {
      bild = await verzerre(bild, objektiv);
    } else if (objektiv != null) {
      final ziel = _neu(bild.breite, bild.hoehe);
      await _verteile(
        entwickelnstufe(ziel, a, quelle: bild, abbildung: objektiv),
        bild.hoehe,
      );
      _frei(bild);
      bild = ziel;
      _schritt(2);
    } else if (!istNeutralerDurchgang(a)) {
      await _verteile(entwickelnstufe(bild, a), bild.hoehe);
      _schritt(1);
    }
    if (!brauchtNachbarn(a)) return bild;
    return _nachbarn(bild, a);
  }

  /// Die Stufe des Entwickeln-Shaders für [a] – Kurve und Würfel gepackt
  /// wie die Texturen (`farbwuerfelTextur` im Paket zierbild).
  static Entwickelnstufe entwickelnstufe(
    Bildpuffer bild,
    DevelopAdjustments a, {
    Bildpuffer? quelle,
    Objektivabbildung? abbildung,
  }) {
    Uint8List? wuerfel;
    if (a.brauchtFarbwuerfel) {
      final staerke = a.lutStrength.clamp(0.0, 1.0);
      final lut = staerke > 0 ? a.lut : null;
      wuerfel = packColorCubeForTexture(
        buildColorCube(
          a.colorMixer,
          size: colorCubeSize,
          lut: lut,
          lutStaerke: staerke,
        ),
        size: colorCubeSize,
      );
    }
    final t = a.temperature;
    return Entwickelnstufe(
      bild,
      belichtung: math.pow(2, a.exposure).toDouble(),
      weiss: t == null ? null : weissabgleichGewichte(t, a.tint ?? 0),
      kontrast: a.contrast,
      schatten: a.shadows,
      lichter: a.highlights,
      kurve: a.toneCurve.istNeutral
          ? null
          : packCurveLutForTexture(buildCurveLut(a.toneCurve)),
      wuerfel: wuerfel,
      wuerfelKante: colorCubeSize,
      quelle: quelle,
      abbildung: abbildung,
    );
  }

  /// Die Nachbarpixel-Stufen – `wendeNachbarnAn`, Schritt für Schritt.
  Future<Bildpuffer> _nachbarn(Bildpuffer bild, DevelopAdjustments a) async {
    var x = bild;
    final b = x.breite, h = x.hoehe;
    if (a.sharpness < 0) {
      final sigma = weichzeichnenRadius(a.sharpness, b, h);
      if (sigma > 0.3) {
        final weich = await weichzeichnen(x, sigma);
        _frei(x);
        x = weich;
      }
    }
    if (a.sharpness > 0) {
      final w = await weichzeichnen(x, schaerfeSigma);
      await _stufe(
        Nachbarstufe(x, w, x, schaerfe: schaerfeStaerke(a.sharpness)),
      );
      _frei(w);
    }
    if (a.noiseReduction > 0) {
      final w = await weichzeichnen(x, rauschenSigma);
      await _stufe(Nachbarstufe(x, w, x, rauschen: a.noiseReduction));
      _frei(w);
    }
    if (a.defringePurple > 0 || a.defringeGreen > 0) {
      // Der Farbsaum liest Nachbarn, also in ein neues Bild.
      final ziel = _neu(b, h);
      await _stufe(
        Nachbarstufe(
          x,
          x,
          ziel,
          saumViolett: a.defringePurple,
          saumGruen: a.defringeGreen,
          saumAbstand: saumAbstand(b, h),
        ),
      );
      _frei(x);
      x = ziel;
    }
    if (a.dehaze != 0) await _dunst(x, a.dehaze);
    if (a.structure != 0) {
      final w = await weichzeichnen(x, strukturSigma(b, h));
      await _stufe(
        Nachbarstufe(x, w, x, struktur: strukturStaerke(a.structure)),
      );
      _frei(w);
    }
    if (a.clarity != 0 || a.vignette != 0 || a.grain != 0) {
      final w = a.clarity != 0
          ? await weichzeichnen(x, klarheitSigma(b, h))
          : x;
      await _stufe(
        Nachbarstufe(
          x,
          w,
          x,
          klarheit: klarheitStaerke(a.clarity),
          vignette: vignettenStaerke(a.vignette),
          korn: a.grain * kornHub,
          kornZelle: kornZelle(b, h),
        ),
      );
      if (!identical(w, x)) _frei(w);
    }
    return x;
  }

  Future<void> _stufe(Nachbarstufe s) async {
    await _verteile(s, s.bild.hoehe);
    _schritt(1);
  }

  /// [bild] weichgezeichnet wie develop_weich.frag (erst waagerecht, dann
  /// senkrecht) in einem neuen Puffer.
  Future<Bildpuffer> weichzeichnen(Bildpuffer bild, double sigma) async {
    final kern = Weichkern(sigma);
    final ziel = _neu(bild.breite, bild.hoehe);
    await _verteile(WeichWaagerecht(bild, ziel, kern), bild.hoehe);
    _schritt(1);
    final senkrecht = WeichSenkrecht(ziel, kern);
    await _verteile(senkrecht, senkrecht.teile, mindestens: 1);
    _schritt(1);
    return ziel;
  }

  /// Dunst entfernen oder Nebel (#663) an Ort und Stelle – `_dunst` im
  /// Shader-Weg: die Karte aus der verkleinerten Fassung an dieser Stelle
  /// der Kette.
  Future<void> _dunst(Bildpuffer x, double staerke) async {
    final (kb, kh) = dunstKartenGroesse(x.breite, x.hoehe);
    final klein = await verkleinereFuerDunst(x, kb, kh);
    final karte = dunstkarte(_alsRgba(klein), kb, kh);
    if (!identical(klein, x)) _frei(klein);
    Float32List beiwerte(Uint8List k) => Float32List.fromList([
      for (var i = 0; i < kb * kh; i++)
        dekodiereDunstwert(k[4 * i], k[4 * i + 1]),
    ]);
    final (lr, lg, lb) = karte.licht;
    await _verteile(
      Dunststufe(
        x,
        licht: Float64List.fromList([lr, lg, lb]),
        staerke: staerke,
        a: beiwerte(karte.a),
        b: beiwerte(karte.b),
        kb: kb,
        kh: kh,
      ),
      x.hoehe,
    );
    _schritt(2);
  }

  /// Verkleinert [bild] auf [breite] × [hoehe] wie `verkleinereFuerDunst`:
  /// erst in Halbierungen, dann in einem Schritt. Gibt [bild] selbst
  /// zurück, wenn es schon so gross ist; sonst einen neuen Puffer.
  Future<Bildpuffer> verkleinereFuerDunst(
    Bildpuffer bild,
    int breite,
    int hoehe,
  ) async {
    var x = bild;
    var b = bild.breite, h = bild.hoehe;
    Future<void> zeichne(int zb, int zh) async {
      final neu = _neu(zb, zh, kanaele: x.kanaele);
      await _verteile(Verkleinerung(x, neu), zh);
      if (!identical(x, bild)) _frei(x);
      x = neu;
      b = zb;
      h = zh;
    }

    while (math.max(b, h) > 2 * math.max(breite, hoehe)) {
      await zeichne(math.max(1, (b / 2).round()), math.max(1, (h / 2).round()));
    }
    if (b != breite || h != hoehe) await zeichne(breite, hoehe);
    return x;
  }

  static Uint8List _alsRgba(Bildpuffer p) {
    final q = p.bytes;
    final aus = Uint8List(4 * p.breite * p.hoehe);
    for (var i = 0, j = 0; i < q.length; i += 3, j += 4) {
      aus[j] = q[i];
      aus[j + 1] = q[i + 1];
      aus[j + 2] = q[i + 2];
      aus[j + 3] = 255;
    }
    return aus;
  }

  /// Lädt die Maske in [datei] als einen Kanal (siehe [_Maskenladung]).
  /// Wirft [MaskeNichtLesbar], wenn sie fehlt oder kaputt ist.
  Future<Bildpuffer> ladeMaske(String datei) async {
    final ergebnis = await kreis.einzeln(_Maskenladung(datei));
    if (ergebnis == null) throw MaskeNichtLesbar(datei);
    final (adresse, breite, hoehe) = ergebnis;
    return uebernimm(Bildpuffer.vonAdresse(adresse, breite, hoehe, kanaele: 1));
  }

  Future<Bildpuffer> _ladeMaske(String datei) => ladeMaske(datei);

  /// Schneidet [bild] zu und dreht es wie `schneideAufDerGpu`.
  Future<Bildpuffer> schneide(Bildpuffer bild, Bildzuschnitt z) async {
    if (z.istGanz) return bild;
    final a = ausschnittInPunkten(z, bild.breite, bild.hoehe);
    final aus = masseNachZuschnitt(z, bild.breite, bild.hoehe);
    final ziel = _neu(aus.breite, aus.hoehe);
    await _verteile(
      Zuschnittstufe(
        bild,
        ziel,
        ax: a.x,
        ay: a.y,
        ab: a.breite,
        ah: a.hoehe,
        drehungen: z.drehungen,
      ),
      aus.hoehe,
    );
    _frei(bild);
    return ziel;
  }

  /// Kodiert [bild] in einem Helfer als JPEG – mit `package:image` wie
  /// `Entwicklungsrechnung`. Der Helfer übernimmt den Puffer und gibt ihn
  /// frei, sobald er die Punkte kopiert hat: So liegt das Bild beim
  /// Kodieren nicht doppelt im Speicher.
  Future<Uint8List> kodiere(Bildpuffer bild, int qualitaet) async {
    _lebend.remove(bild);
    final t = await kreis.einzeln(
      _Kodierung(bild.adresse, bild.breite, bild.hoehe, qualitaet),
    );
    return t.materialize().asUint8List();
  }
}

/// Dekodiert ein Bild in einen neuen [Bildpuffer] – mit `package:image`,
/// Ausrichtung aus den EXIF-Daten angewandt wie beim Dekoder der
/// Oberfläche.
class _Dekodierung extends Einzelaufgabe<(int, int, int)> {
  const _Dekodierung({this.pfad, this.bytes, this.hoechstensPunkte});

  final String? pfad;
  final TransferableTypedData? bytes;
  final int? hoechstensPunkte;

  @override
  (int, int, int) rechne() {
    final daten =
        bytes?.materialize().asUint8List() ?? File(pfad!).readAsBytesSync();
    final grenze = hoechstensPunkte;
    img.Image? bild;
    try {
      // Erst der Kopf: Die Masse stehen darin, und ein zu grosses Bild
      // soll gar nicht erst ganz im Speicher landen.
      final kopf = grenze == null
          ? null
          : img.findDecoderForData(daten)?.startDecode(daten);
      if (grenze != null && kopf != null && kopf.width * kopf.height > grenze) {
        throw BildZuGross(kopf.width, kopf.height);
      }
      bild = img.decodeImage(daten);
    } on BildZuGross {
      rethrow;
    } catch (e) {
      throw BildNichtLesbar('$e');
    }
    if (bild == null) throw const BildNichtLesbar();
    if (grenze != null && bild.width * bild.height > grenze) {
      throw BildZuGross(bild.width, bild.height);
    }
    final ifd = bild.exif.imageIfd;
    if (ifd.hasOrientation && ifd.orientation != 1) {
      bild = img.bakeOrientation(bild);
    }
    final puffer = Bildpuffer.neu(bild.width, bild.height);
    _nachRgb(bild, puffer);
    return (puffer.adresse, puffer.breite, puffer.hoehe);
  }
}

/// Schreibt [bild] als RGB mit acht Bit nach [ziel]. Durchsichtiges kommt
/// auf Schwarz, wie der Shader-Weg es ins JPEG schreibt (vormultipliziert).
void _nachRgb(img.Image bild, Bildpuffer ziel) {
  final z = ziel.bytes;
  if (bild.format == img.Format.uint8 &&
      bild.numChannels == 3 &&
      !bild.hasPalette) {
    final q = bild.toUint8List();
    final zeile = bild.width * 3;
    if (q.length == z.length) {
      z.setAll(0, q);
    } else {
      // Zeilen mit Füllbytes.
      final schritt = q.length ~/ bild.height;
      for (var y = 0; y < bild.height; y++) {
        z.setRange(y * zeile, (y + 1) * zeile, q, y * schritt);
      }
    }
    return;
  }
  var i = 0;
  final max = bild.maxChannelValue.toDouble();
  for (final p in bild) {
    final a = bild.numChannels == 4 || bild.numChannels == 2 ? p.a / max : 1.0;
    if (bild.numChannels <= 2 && !bild.hasPalette) {
      final g = (p.r / max * a * 255).round().clamp(0, 255);
      z[i] = g;
      z[i + 1] = g;
      z[i + 2] = g;
    } else {
      z[i] = (p.r / max * a * 255).round().clamp(0, 255);
      z[i + 1] = (p.g / max * a * 255).round().clamp(0, 255);
      z[i + 2] = (p.b / max * a * 255).round().clamp(0, 255);
    }
    i += 3;
  }
}

/// Lädt eine Maske als einen Kanal: die Helligkeit (Rec. 709) mal
/// Deckung, wie develop_maske.frag sie aus der vormultiplizierten Textur
/// liest. `null`, wenn die Datei fehlt oder kaputt ist.
class _Maskenladung extends Einzelaufgabe<(int, int, int)?> {
  const _Maskenladung(this.pfad);

  final String pfad;

  @override
  (int, int, int)? rechne() {
    final datei = File(pfad);
    if (!datei.existsSync()) return null;
    img.Image? bild;
    try {
      bild = img.decodeImage(datei.readAsBytesSync());
    } catch (_) {
      return null;
    }
    if (bild == null) return null;
    final puffer = Bildpuffer.neu(bild.width, bild.height, kanaele: 1);
    final z = puffer.bytes;
    // Der übliche Fall – die App schreibt Graustufen-PNGs mit acht Bit –
    // ohne den Umweg über einzelne Punkte.
    if (bild.format == img.Format.uint8 && !bild.hasPalette) {
      final q = bild.toUint8List();
      final n = bild.numChannels;
      if (q.length == z.length * n) {
        if (n == 1) {
          z.setAll(0, q);
        } else {
          for (var i = 0, j = 0; i < z.length; i++, j += n) {
            final l = n < 3
                ? q[j]
                : 0.2126 * q[j] + 0.7152 * q[j + 1] + 0.0722 * q[j + 2];
            final a = n == 2 || n == 4 ? q[j + n - 1] / 255 : 1.0;
            z[i] = (l * a + 0.5).toInt().clamp(0, 255);
          }
        }
        return (puffer.adresse, puffer.breite, puffer.hoehe);
      }
    }
    final max = bild.maxChannelValue.toDouble();
    final grau = bild.numChannels <= 2 && !bild.hasPalette;
    final mitAlpha = bild.numChannels == 2 || bild.numChannels == 4;
    var i = 0;
    for (final p in bild) {
      final l = grau
          ? p.r / max
          : (0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b) / max;
      final a = mitAlpha ? p.a / max : 1.0;
      z[i++] = (l * a * 255).round().clamp(0, 255);
    }
    return (puffer.adresse, puffer.breite, puffer.hoehe);
  }
}

/// Kodiert einen Puffer als JPEG. Die Bytes reisen ohne Kopie zurück.
class _Kodierung extends Einzelaufgabe<TransferableTypedData> {
  const _Kodierung(this.adresse, this.breite, this.hoehe, this.qualitaet);

  final int adresse;
  final int breite;
  final int hoehe;
  final int qualitaet;

  @override
  TransferableTypedData rechne() {
    final puffer = Bildpuffer.vonAdresse(adresse, breite, hoehe);
    final img.Image bild;
    try {
      bild = img.Image.fromBytes(
        width: breite,
        height: hoehe,
        bytes: puffer.bytes.buffer,
        numChannels: 3,
      );
    } finally {
      puffer.freigeben();
    }
    final jpeg = img.encodeJpg(bild, quality: qualitaet);
    return TransferableTypedData.fromList([jpeg]);
  }
}
