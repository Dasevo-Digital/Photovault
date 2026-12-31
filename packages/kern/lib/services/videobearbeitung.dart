import 'dart:convert';
import 'dart:math' as math;

/// Was an einem Video über Start und Ende hinaus bearbeitet ist (#542):
/// drehen, Ton aus, Ausschnitt, Tempo und Beruhigen, dazu ein verlangsamter
/// Abschnitt ([zeitlupe], #759).
///
/// **Nicht-destruktiv wie das Kürzen.** Gespeichert wird nur diese
/// Einstellung (`VideoTrims.bearbeitungJson`); das Ergebnis wird einmal
/// gerechnet und liegt wie ein geschnittenes Video unter
/// `Assets.trimmedRelativePath`. Rechner, Browser und Handy spielen diese
/// Datei ab, also zeigt jeder Weg dasselbe – auch ein gedrehtes Video
/// steht im Browser aufrecht, ohne dass er von der Drehung wissen muss.
///
/// Reihenfolge beim Rechnen: Erst beruhigen (auf dem ganzen Bild, das
/// hat mehr Rand zum Ausgleichen), dann der Ausschnitt, dann die Drehung,
/// zuletzt das Tempo. Der [ausschnitt] bezieht sich deshalb auf das Bild,
/// wie es **ohne** Drehung abgespielt wird.
///
/// **Ältere Fassungen** lesen das JSON weiter: Was sie nicht kennen
/// ([zeitlupe], [quelle]), überspringen sie und spielen das gerechnete
/// Ergebnis wie jedes andere.
class Videobearbeitung {
  const Videobearbeitung({
    this.drehung = 0,
    this.stumm = false,
    this.ausschnitt,
    this.tempo = 1,
    this.ruhig = false,
    this.zeitlupe,
    this.quelle,
  });

  /// Viertelumdrehungen im Uhrzeigersinn, 0 bis 3.
  final int drehung;

  /// Ohne Tonspur.
  final bool stumm;

  /// Der Bildausschnitt, `null` = das ganze Bild.
  final Videoausschnitt? ausschnitt;

  /// Abspieltempo: 2 heisst doppelt so schnell, halb so lang.
  final double tempo;

  /// Verwackeln ausgleichen. Nur wo das Werkzeug es kann (siehe
  /// `Videomoeglichkeiten.beruhigen`).
  final bool ruhig;

  /// Ein verlangsamter Abschnitt, `null` = keiner. Er wirkt zusätzlich zum
  /// [tempo]: Mit doppeltem Tempo und einer Zeitlupe auf ein Viertel läuft
  /// der Abschnitt mit halbem Tempo.
  final Zeitlupe? zeitlupe;

  /// Die Kennung der Aufnahme, aus der gerechnet wurde, wenn es nicht die
  /// bearbeitete selbst ist (#759): der Clip mit hoher Bildrate hinter
  /// einer Zeitlupe vom iPhone (siehe `SerienAbfragen.zeitlupenclip`).
  /// Start, Ende und [zeitlupe] zählen dann in seinen Sekunden – die
  /// gerenderte Fassung ist länger als er.
  final String? quelle;

  /// Die Stufen, die der Editor anbietet. Mehr als vierfach wird ein
  /// Video zum Daumenkino, langsamer als ein Viertel ruckelt es nur noch –
  /// zwischen den Bildern wird nichts erfunden.
  static const tempi = [0.25, 0.5, 1.0, 1.5, 2.0, 4.0];

  static const neutral = Videobearbeitung();

  /// Ob sich nichts rechnen muss – dann bleibt es beim verlustfreien
  /// Schnitt. Eine [quelle] zählt hier nicht: Auch ein nur geschnittener
  /// Clip ist ein Schnitt.
  bool get istNeutral =>
      drehung % 4 == 0 &&
      !stumm &&
      (ausschnitt == null || ausschnitt!.istGanz) &&
      tempo == 1 &&
      !ruhig &&
      !hatZeitlupe;

  /// Ob es einen [zeitlupe]-Abschnitt gibt, der etwas verlangsamt.
  bool get hatZeitlupe => zeitlupe != null && !zeitlupe!.istLeer;

  /// Ob die Drehung Breite und Höhe tauscht.
  bool get quer => drehung.isOdd;

  /// Wie lange das Ergebnis von [start] bis [ende] (Sekunden im Original)
  /// dauert.
  double dauer(double start, double ende) {
    final laenge = math.max(0.0, ende - start);
    final z = hatZeitlupe ? zeitlupe!.innerhalb(start, ende) : null;
    final dazu = z == null ? 0.0 : (z.$2 - z.$1) * (1 / zeitlupe!.faktor - 1);
    return (laenge + dazu) / tempo;
  }

  /// Die Stelle im Original zu einer Stelle [imErgebnis] im gerechneten
  /// Video, das bei [start] beginnt – für „Bild sichern“, das sein Datum
  /// aus der Stelle im Original rechnet. Im verlangsamten Abschnitt ist
  /// eine Sekunde im Ergebnis nur ein Bruchteil im Original.
  Duration stelleImOriginal(Duration imErgebnis, {required double start}) {
    var u = imErgebnis.inMicroseconds / 1e6 * tempo;
    final z = hatZeitlupe ? zeitlupe!.innerhalb(start, double.infinity) : null;
    if (z != null && u > z.$1) {
      final (a, b) = z;
      final langsam = (b - a) / zeitlupe!.faktor;
      u = u < a + langsam
          ? a + (u - a) * zeitlupe!.faktor
          : u - langsam + b - a;
    }
    return Duration(microseconds: ((start + u) * 1e6).round());
  }

  /// Das Abspieltempo der Vorschau an der Stelle [sekunde] im Original.
  double tempoBei(double sekunde) {
    final z = zeitlupe;
    return hatZeitlupe && sekunde >= z!.von && sekunde < z.bis
        ? tempo * z.faktor
        : tempo;
  }

  Videobearbeitung kopie({
    int? drehung,
    bool? stumm,
    Videoausschnitt? ausschnitt,
    bool ohneAusschnitt = false,
    double? tempo,
    bool? ruhig,
    Zeitlupe? zeitlupe,
    bool ohneZeitlupe = false,
    String? quelle,
    bool ohneQuelle = false,
  }) => Videobearbeitung(
    drehung: (drehung ?? this.drehung) % 4,
    stumm: stumm ?? this.stumm,
    ausschnitt: ohneAusschnitt ? null : ausschnitt ?? this.ausschnitt,
    tempo: tempo ?? this.tempo,
    ruhig: ruhig ?? this.ruhig,
    zeitlupe: ohneZeitlupe ? null : zeitlupe ?? this.zeitlupe,
    quelle: ohneQuelle ? null : quelle ?? this.quelle,
  );

  /// Als JSON für die Datenbank, `null` wenn nichts bearbeitet ist und das
  /// Video aus sich selbst geschnitten wird.
  String? get json => istNeutral && quelle == null
      ? null
      : jsonEncode({
          if (drehung % 4 != 0) 'drehung': drehung % 4,
          if (stumm) 'stumm': true,
          if (ausschnitt != null && !ausschnitt!.istGanz)
            'ausschnitt': ausschnitt!.alsListe,
          if (tempo != 1) 'tempo': tempo,
          if (ruhig) 'ruhig': true,
          if (hatZeitlupe) 'zeitlupe': zeitlupe!.alsListe,
          'quelle': ?quelle,
        });

  /// Liest [json] zurück. Was fehlt oder nicht passt, bleibt neutral – eine
  /// unlesbare Einstellung soll den Editor nicht sperren.
  static Videobearbeitung aus(String? json) {
    if (json == null || json.isEmpty) return neutral;
    try {
      final w = jsonDecode(json);
      if (w is! Map) return neutral;
      final t = w['tempo'];
      final a = w['ausschnitt'];
      final q = w['quelle'];
      return Videobearbeitung(
        drehung: ((w['drehung'] as num?)?.toInt() ?? 0) % 4,
        stumm: w['stumm'] == true,
        ausschnitt: a is List && a.length == 4
            ? Videoausschnitt.aus([for (final x in a) (x as num).toDouble()])
            : null,
        tempo: t is num && t > 0 ? t.toDouble() : 1,
        ruhig: w['ruhig'] == true,
        zeitlupe: Zeitlupe.aus(w['zeitlupe']),
        quelle: q is String && q.isNotEmpty ? q : null,
      );
    } on Object {
      return neutral;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Videobearbeitung &&
      other.drehung % 4 == drehung % 4 &&
      other.stumm == stumm &&
      other.ausschnitt == ausschnitt &&
      other.tempo == tempo &&
      other.ruhig == ruhig &&
      other.zeitlupe == zeitlupe &&
      other.quelle == quelle;

  @override
  int get hashCode => Object.hash(
    drehung % 4,
    stumm,
    ausschnitt,
    tempo,
    ruhig,
    zeitlupe,
    quelle,
  );

  @override
  String toString() => 'Videobearbeitung(${json ?? 'neutral'})';
}

/// Ein verlangsamter Abschnitt (#759): von [von] bis [bis] Sekunden im
/// Original läuft das Video mit [faktor] (ein Achtel heisst achtmal so
/// langsam), davor und danach in Echtzeit – wie die zwei Griffe unter einer
/// Zeitlupe in Apple Fotos.
///
/// Flüssig wird es nur aus einem Clip mit hoher Bildrate: 240 Bilder je
/// Sekunde, achtmal verlangsamt, sind noch 30. Das Ergebnis hat immer 30
/// Bilder je Sekunde; aus weniger werden Bilder wiederholt, und es ruckelt
/// ([ruckelt]).
class Zeitlupe {
  const Zeitlupe(this.von, this.bis, {this.faktor = 0.25});

  final double von;
  final double bis;

  /// Das Tempo im Abschnitt, kleiner als 1.
  final double faktor;

  /// Die Stufen, die der Editor anbietet.
  static const faktoren = [0.5, 0.25, 0.125, 0.0625];

  /// Mindestens so viele Bilder je Sekunde braucht das Ergebnis, damit es
  /// nicht ruckelt – knapp unter 30, damit 239,76 durch 8 noch zählt.
  static const _fluessig = 28.0;

  /// Der Faktor, den eine Quelle mit [bilderJeSekunde] nahelegt: so
  /// langsam, wie es mit 30 Bildern je Sekunde noch geht – 240 → ein
  /// Achtel, 120 → ein Viertel. Darunter die Hälfte (und es ruckelt), ohne
  /// Angabe ein Viertel.
  static double faktorFuer(double? bilderJeSekunde) {
    if (bilderJeSekunde == null || bilderJeSekunde <= 0) return 0.25;
    for (final f in faktoren.reversed) {
      if (bilderJeSekunde * f >= _fluessig) return f;
    }
    return faktoren.first;
  }

  /// Ob das Ergebnis aus [bilderJeSekunde] mit diesem [faktor] Bilder
  /// wiederholt. Ohne Angabe nicht.
  bool ruckelt(double? bilderJeSekunde) =>
      bilderJeSekunde != null &&
      bilderJeSekunde > 0 &&
      bilderJeSekunde * faktor < _fluessig;

  /// Ein Vorschlag im Bereich [start] bis [ende] für eine Quelle mit
  /// [bilderJeSekunde].
  ///
  /// Mit [fassung], der Länge der Zeitlupe, wie das Telefon sie gerendert
  /// hat, ergibt sich, wie lang der Abschnitt dort war: Sie ist um
  /// Abschnitt × (1/Faktor − 1) länger als der Clip. Wo er lag, verrät sie
  /// nicht; der Vorschlag legt ihn in die Mitte. Sonst die mittlere Hälfte.
  static Zeitlupe vorschlag({
    required double start,
    required double ende,
    double? bilderJeSekunde,
    double? fassung,
  }) {
    final faktor = faktorFuer(bilderJeSekunde);
    final laenge = ende - start;
    var abschnitt = laenge / 2;
    if (fassung != null && fassung > laenge) {
      final geschaetzt = (fassung - laenge) / (1 / faktor - 1);
      if (geschaetzt >= 0.1 && geschaetzt <= laenge) abschnitt = geschaetzt;
    }
    final von = start + (laenge - abschnitt) / 2;
    return Zeitlupe(von, von + abschnitt, faktor: faktor);
  }

  /// Ob sich nichts verlangsamt.
  bool get istLeer => bis - von < kuerzeste || faktor >= 1 || faktor <= 0;

  /// Kürzer verlangsamt ist nichts zu sehen.
  static const kuerzeste = 0.01;

  /// Der Abschnitt innerhalb von [start] bis [ende], in Sekunden ab
  /// [start] – `null`, wenn davon nichts übrig bleibt.
  (double, double)? innerhalb(double start, double ende) {
    final a = math.max(von, start) - start;
    final b = math.min(bis, ende) - start;
    return b - a < kuerzeste ? null : (a, b);
  }

  Zeitlupe kopie({double? von, double? bis, double? faktor}) =>
      Zeitlupe(von ?? this.von, bis ?? this.bis, faktor: faktor ?? this.faktor);

  /// Für das JSON: von, bis, Faktor.
  List<double> get alsListe => [
    double.parse(von.toStringAsFixed(3)),
    double.parse(bis.toStringAsFixed(3)),
    faktor,
  ];

  /// Liest [w] (siehe [alsListe]) zurück; `null`, wenn es nicht passt.
  static Zeitlupe? aus(Object? w) {
    if (w is! List || w.length != 3 || w.any((x) => x is! num)) return null;
    final [von, bis, faktor] = [for (final x in w) (x as num).toDouble()];
    final z = Zeitlupe(math.max(0.0, von), bis, faktor: faktor);
    return z.istLeer ? null : z;
  }

  @override
  bool operator ==(Object other) =>
      other is Zeitlupe &&
      (other.von - von).abs() < 1e-3 &&
      (other.bis - bis).abs() < 1e-3 &&
      other.faktor == faktor;

  // Nur der Faktor: Gleich heisst bis auf eine Tausendstel, und gerundete
  // Werte fielen an der Grenze verschieden aus.
  @override
  int get hashCode => faktor.hashCode;

  @override
  String toString() => 'Zeitlupe($alsListe)';
}

/// Ein Bildausschnitt als Anteile des ganzen Bildes (0 bis 1), oben links
/// beginnend – unabhängig von der Auflösung, damit dieselbe Einstellung
/// für das Original und für jede verkleinerte Fassung stimmt.
class Videoausschnitt {
  const Videoausschnitt._(this.links, this.oben, this.breite, this.hoehe);

  /// Ein Ausschnitt, der sicher im Bild liegt und nicht verschwindet.
  factory Videoausschnitt(
    double links,
    double oben,
    double breite,
    double hoehe,
  ) {
    final b = breite.clamp(kleinste, 1.0);
    final h = hoehe.clamp(kleinste, 1.0);
    return Videoausschnitt._(
      links.clamp(0.0, 1.0 - b),
      oben.clamp(0.0, 1.0 - h),
      b,
      h,
    );
  }

  static Videoausschnitt aus(List<double> w) =>
      Videoausschnitt(w[0], w[1], w[2], w[3]);

  /// Kleiner als ein Zehntel der Kante wird es nur noch Pixelbrei.
  static const kleinste = 0.1;

  static const ganz = Videoausschnitt._(0, 0, 1, 1);

  final double links;
  final double oben;
  final double breite;
  final double hoehe;

  bool get istGanz =>
      links <= 0.0005 && oben <= 0.0005 && breite >= 0.999 && hoehe >= 0.999;

  List<double> get alsListe => [
    for (final w in [links, oben, breite, hoehe])
      double.parse(w.toStringAsFixed(4)),
  ];

  /// Der grösste mittige Ausschnitt mit dem Seitenverhältnis [verhaeltnis]
  /// (Breite durch Höhe des **Ergebnisses**) in einem Bild von
  /// [bildBreite] x [bildHoehe]. Mit [quer] (gedreht um 90°) gilt das
  /// Verhältnis nach der Drehung, der Ausschnitt liegt aber im ungedrehten
  /// Bild.
  static Videoausschnitt mittig(
    double verhaeltnis, {
    required double bildBreite,
    required double bildHoehe,
    bool quer = false,
  }) {
    final ziel = quer ? 1 / verhaeltnis : verhaeltnis;
    final bild = bildBreite / bildHoehe;
    if (ziel >= bild) {
      final h = bild / ziel;
      return Videoausschnitt(0, (1 - h) / 2, 1, h);
    }
    final b = ziel / bild;
    return Videoausschnitt((1 - b) / 2, 0, b, 1);
  }

  @override
  bool operator ==(Object other) =>
      other is Videoausschnitt &&
      (other.links - links).abs() < 1e-4 &&
      (other.oben - oben).abs() < 1e-4 &&
      (other.breite - breite).abs() < 1e-4 &&
      (other.hoehe - hoehe).abs() < 1e-4;

  @override
  int get hashCode => Object.hashAll(alsListe);

  @override
  String toString() => 'Videoausschnitt($alsListe)';
}

/// Was der Rechner hier an einem Video bearbeiten kann.
///
/// Unter macOS rechnet AVFoundation (drehen, Ausschnitt, Tempo samt Ton,
/// Zeitlupe, stumm – Beruhigen kennt es nicht). Unter Linux und Windows
/// ffmpeg, und dort hängt es an den Filtern, die das mitgelieferte ffmpeg
/// kennt: Das Windows-Paket ist bewusst schlank gebaut
/// (tool/windows_ffmpeg.sh), und vidstab steht unter GPL, fehlt dort also
/// immer.
class Videomoeglichkeiten {
  const Videomoeglichkeiten({
    this.schneiden = false,
    this.drehen = false,
    this.stumm = false,
    this.ausschnitt = false,
    this.tempo = false,
    this.tempoMitTon = false,
    this.beruhigen = false,
    this.zeitlupe = false,
    this.zeitlupeMitTon = false,
  });

  final bool schneiden;
  final bool drehen;
  final bool stumm;
  final bool ausschnitt;
  final bool tempo;

  /// Ob der Ton beim geänderten Tempo bleiben kann. Sonst entfällt er.
  final bool tempoMitTon;
  final bool beruhigen;

  /// Ein verlangsamter Abschnitt (#759).
  final bool zeitlupe;

  /// Ob der Ton im verlangsamten Abschnitt mitgezogen werden kann – ffmpeg
  /// braucht dafür `concat`, das ältere Windows-Pakete nicht haben. Sonst
  /// entfällt er.
  final bool zeitlupeMitTon;

  static const keine = Videomoeglichkeiten();

  /// Was AVFoundation unter macOS kann.
  static const avFoundation = Videomoeglichkeiten(
    schneiden: true,
    drehen: true,
    stumm: true,
    ausschnitt: true,
    tempo: true,
    tempoMitTon: true,
    zeitlupe: true,
    zeitlupeMitTon: true,
  );

  /// Was ein ffmpeg mit diesen [filter]n kann.
  static Videomoeglichkeiten ausFiltern(Set<String> filter) =>
      Videomoeglichkeiten(
        schneiden: true,
        drehen: filter.contains('transpose'),
        stumm: true,
        ausschnitt: filter.contains('crop'),
        tempo: filter.contains('setpts'),
        tempoMitTon: filter.contains('atempo'),
        beruhigen:
            (filter.contains('vidstabdetect') &&
                filter.contains('vidstabtransform')) ||
            filter.contains('deshake'),
        zeitlupe: filter.containsAll(const ['setpts', 'fps']),
        zeitlupeMitTon: filter.containsAll(const [
          'asplit',
          'atrim',
          'asetpts',
          'atempo',
          'concat',
        ]),
      );

  /// Ob [b] sich hier rechnen lässt.
  bool kann(Videobearbeitung b) =>
      schneiden &&
      (b.drehung % 4 == 0 || drehen) &&
      (b.ausschnitt == null || b.ausschnitt!.istGanz || ausschnitt) &&
      (b.tempo == 1 || tempo) &&
      (!b.ruhig || beruhigen) &&
      (!b.hatZeitlupe || zeitlupe);
}

/// Wie ffmpeg beruhigt: vidstab rechnet in zwei Durchgängen und gleicht
/// besser aus, deshake kommt mit einem aus und steckt in jedem ffmpeg, das
/// seine Filter nicht ausdünnt.
enum Beruhigung { keine, vidstab, deshake }

/// Die Beruhigung, die [filter] zulassen.
Beruhigung beruhigungAus(Set<String> filter) =>
    filter.contains('vidstabdetect') && filter.contains('vidstabtransform')
    ? Beruhigung.vidstab
    : filter.contains('deshake')
    ? Beruhigung.deshake
    : Beruhigung.keine;

/// Datei, in die vidstab im ersten Durchgang die Bewegung schreibt. Ein
/// Name ohne Pfad: ffmpeg läuft im Arbeitsordner, sonst müssten Doppelpunkt
/// und Backslash eines Windows-Pfads im Filter maskiert werden.
const vidstabDatei = 'bewegung.trf';

/// Die Videofilter für [b], in der Reihenfolge beruhigen, Ausschnitt,
/// Drehung, Tempo. [beruhigung] ist, was ffmpeg kann; im ersten
/// vidstab-Durchgang ([vidstabErkennen]) steht dort nur die Erkennung.
///
/// [start] und [ende] sind der geschnittene Bereich im Original: Die
/// [Videobearbeitung.zeitlupe] zählt in dessen Sekunden, ffmpeg nach dem
/// Sprung an den Anfang ab null.
List<String> videofilter(
  Videobearbeitung b, {
  Beruhigung beruhigung = Beruhigung.keine,
  bool vidstabErkennen = false,
  double start = 0,
  double ende = double.infinity,
}) {
  final f = <String>[];
  if (b.ruhig) {
    switch (beruhigung) {
      case Beruhigung.vidstab:
        if (vidstabErkennen) {
          return ['vidstabdetect=shakiness=5:accuracy=15:result=$vidstabDatei'];
        }
        f.add('vidstabtransform=input=$vidstabDatei:smoothing=15:zoom=2');
      case Beruhigung.deshake:
        f.add('deshake');
      case Beruhigung.keine:
        break;
    }
  }
  final a = b.ausschnitt;
  if (a != null && !a.istGanz) {
    String z(double w) => w.toStringAsFixed(4);
    // Gerade Kanten: H.264 in 4:2:0 nimmt keine ungeraden.
    f.add(
      "crop=w='trunc(iw*${z(a.breite)}/2)*2'"
      ":h='trunc(ih*${z(a.hoehe)}/2)*2'"
      ":x='trunc(iw*${z(a.links)})'"
      ":y='trunc(ih*${z(a.oben)})'",
    );
  }
  switch (b.drehung % 4) {
    case 1:
      f.add('transpose=clock');
    case 2:
      f.addAll(['transpose=clock', 'transpose=clock']);
    case 3:
      f.add('transpose=cclock');
  }
  final z = b.hatZeitlupe ? b.zeitlupe!.innerhalb(start, ende) : null;
  if (z != null) {
    // Eine Zeitachse in drei Stücken (#759): bis zum Abschnitt wie sie
    // ist, darin um 1/Faktor gestreckt, danach um dessen Verlängerung
    // verschoben – ein Filter, ohne das Bild zu teilen. In Anführungszeichen,
    // sonst trennten die Kommas Filter. Danach 30 Bilder je Sekunde: Aus
    // 240 werden im Abschnitt die Bilder, die die Zeitlupe zeigt, davor
    // und danach jedes achte.
    final (a, e) = z;
    final k = _zahl(1 / b.zeitlupe!.faktor);
    final sa = a.toStringAsFixed(3), se = e.toStringAsFixed(3);
    final tempo = b.tempo == 1 ? '' : '/${_zahl(b.tempo)}';
    f.addAll([
      "setpts='if(lt(T,$sa),T,if(lt(T,$se),$sa+(T-$sa)*$k,"
          "T+($se-$sa)*($k-1)))/TB$tempo'",
      'fps=30',
    ]);
  } else if (b.tempo != 1) {
    f.add('setpts=PTS/${_zahl(b.tempo)}');
  }
  // Gängig abspielbar, auch wenn die Quelle 10 Bit hat.
  f.add('format=yuv420p');
  return f;
}

/// Die Tonfilter für [b]: `atempo` kann je Stufe nur 0,5- bis 2-fach,
/// stärkere Änderungen werden verkettet.
List<String> tonfilter(Videobearbeitung b) =>
    b.stumm ? const [] : _atempo(b.tempo);

List<String> _atempo(double tempo) {
  final f = <String>[];
  var rest = tempo;
  while (rest > 2.0 + 1e-9) {
    f.add('atempo=2.0');
    rest /= 2;
  }
  while (rest < 0.5 - 1e-9) {
    f.add('atempo=0.5');
    rest /= 0.5;
  }
  if ((rest - 1).abs() > 1e-9) f.add('atempo=${_zahl(rest)}');
  return f;
}

/// Der Tonfilter für `-af` zu [b] im Bereich [start] bis [ende] – `null`
/// ohne Ton oder wenn nichts zu tun ist.
///
/// Mit einer Zeitlupe (#759) wird der Ton in Stücke geteilt (`asplit`,
/// `atrim`), der Abschnitt mit `atempo` gestreckt und alles mit `concat`
/// wieder aneinandergehängt: `atempo` hat kein Tempo je Stelle. Leere
/// Stücke (der Abschnitt beginnt am Anfang oder endet am Ende) entfallen.
///
/// Jede `atempo`-Stufe verschluckt am Ende einige Hundertstel; drei
/// Stufen für ein Achtel fehlten fast 0,2 Sekunden, und der Ton danach lief
/// dem Bild voraus. Der Abschnitt nimmt deshalb etwas mehr Ton mit und wird
/// danach auf seine genaue Länge geschnitten.
String? tonfilterkette(
  Videobearbeitung b, {
  double start = 0,
  double ende = double.infinity,
}) {
  if (b.stumm) return null;
  final ganz = _atempo(b.tempo);
  final z = b.hatZeitlupe ? b.zeitlupe!.innerhalb(start, ende) : null;
  if (z == null) return ganz.isEmpty ? null : ganz.join(',');
  final (a, e) = z;
  final faktor = b.zeitlupe!.faktor;
  String t(double w) => w.toStringAsFixed(3);
  final stuecke = <List<String>>[
    if (a >= Zeitlupe.kuerzeste) ['atrim=end=${t(a)}', 'asetpts=PTS-STARTPTS'],
    [
      'atrim=start=${t(a)}:end=${t(e + _tonvorrat)}',
      'asetpts=PTS-STARTPTS',
      ..._atempo(faktor),
      'atrim=end=${t((e - a) / faktor)}',
    ],
    if (ende - start - e >= Zeitlupe.kuerzeste)
      ['atrim=start=${t(e)}', 'asetpts=PTS-STARTPTS'],
  ];
  final n = stuecke.length;
  final kette = n == 1
      ? stuecke.single.join(',')
      : [
          'asplit=$n${[for (var i = 0; i < n; i++) '[s$i]'].join()}',
          for (var i = 0; i < n; i++) '[s$i]${stuecke[i].join(',')}[t$i]',
          '${[for (var i = 0; i < n; i++) '[t$i]'].join()}concat=n=$n:v=0:a=1',
        ].join(';');
  return [kette, ...ganz].join(',');
}

/// So viel Ton nimmt ein verlangsamter Abschnitt über sein Ende hinaus mit
/// (siehe [tonfilterkette]) – mehr, als vier `atempo`-Stufen verschlucken.
const _tonvorrat = 0.1;

/// Die Schalter für einen ffmpeg-Lauf, der [quelle] von [start] bis
/// [ende] nach [ziel] rechnet und dabei [b] anwendet.
///
/// [videokodierer] sind die Schalter des H.264-Kodierers (siehe
/// `h264Schalter`). Ohne [tonMitTempo] (ffmpeg ohne `atempo`) entfällt
/// der Ton, sobald das Tempo nicht 1 ist – sonst liefe er gegen das Bild.
/// Ebenso ohne [tonMitZeitlupe] (siehe
/// [Videomoeglichkeiten.zeitlupeMitTon]) bei einer Zeitlupe.
List<String> ffmpegBearbeitung({
  required String quelle,
  required String ziel,
  required double start,
  required double ende,
  required Videobearbeitung b,
  required List<String> videokodierer,
  Beruhigung beruhigung = Beruhigung.keine,
  bool vidstabErkennen = false,
  bool tonMitTempo = true,
  bool tonMitZeitlupe = true,
}) {
  final zeitlupe = b.hatZeitlupe && b.zeitlupe!.innerhalb(start, ende) != null;
  final ohneTon =
      b.stumm ||
      vidstabErkennen ||
      (b.tempo != 1 && !tonMitTempo) ||
      (zeitlupe && !tonMitZeitlupe);
  final ton = tonfilterkette(b, start: start, ende: ende);
  return [
    '-nostdin',
    '-hide_banner',
    '-loglevel', 'error',
    '-y',
    '-ss', start.toStringAsFixed(3),
    '-to', ende.toStringAsFixed(3),
    '-i', quelle,
    // Nur Bild und Ton: Telefone legen Datenspuren daneben, die MP4 nicht
    // aufnimmt.
    '-map', '0:v:0',
    if (!ohneTon) ...['-map', '0:a:0?'],
    '-vf',
    videofilter(
      b,
      beruhigung: beruhigung,
      vidstabErkennen: vidstabErkennen,
      start: start,
      ende: ende,
    ).join(','),
    if (vidstabErkennen) ...[
      '-f',
      'null',
      '-',
    ] else ...[
      ...videokodierer,
      if (ohneTon)
        '-an'
      else ...[
        if (ton != null) ...['-af', ton],
        '-c:a',
        'aac',
        '-b:a',
        '160k',
      ],
      '-movflags',
      '+faststart',
      ziel,
    ],
  ];
}

String _zahl(double w) {
  final s = w.toStringAsFixed(4);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '.0');
}
