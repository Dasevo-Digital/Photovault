import 'dart:convert';
import 'dart:math' as math;

/// Was an einem Video über Start und Ende hinaus bearbeitet ist (#542):
/// drehen, Ton aus, Ausschnitt, Tempo und Beruhigen.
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
class Videobearbeitung {
  const Videobearbeitung({
    this.drehung = 0,
    this.stumm = false,
    this.ausschnitt,
    this.tempo = 1,
    this.ruhig = false,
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

  /// Die Stufen, die der Editor anbietet. Mehr als vierfach wird ein
  /// Video zum Daumenkino, langsamer als ein Viertel ruckelt es nur noch –
  /// zwischen den Bildern wird nichts erfunden.
  static const tempi = [0.25, 0.5, 1.0, 1.5, 2.0, 4.0];

  static const neutral = Videobearbeitung();

  bool get istNeutral =>
      drehung % 4 == 0 &&
      !stumm &&
      (ausschnitt == null || ausschnitt!.istGanz) &&
      tempo == 1 &&
      !ruhig;

  /// Ob die Drehung Breite und Höhe tauscht.
  bool get quer => drehung.isOdd;

  /// Wie lange das Ergebnis von [start] bis [ende] (Sekunden im Original)
  /// dauert.
  double dauer(double start, double ende) => math.max(0, ende - start) / tempo;

  /// Die Stelle im Original zu einer Stelle [imErgebnis] im gerechneten
  /// Video, das bei [start] beginnt – für „Bild sichern“, das sein Datum
  /// aus der Stelle im Original rechnet.
  Duration stelleImOriginal(Duration imErgebnis, {required double start}) =>
      Duration(
        microseconds: ((start + imErgebnis.inMicroseconds / 1e6 * tempo) * 1e6)
            .round(),
      );

  Videobearbeitung kopie({
    int? drehung,
    bool? stumm,
    Videoausschnitt? ausschnitt,
    bool ohneAusschnitt = false,
    double? tempo,
    bool? ruhig,
  }) => Videobearbeitung(
    drehung: (drehung ?? this.drehung) % 4,
    stumm: stumm ?? this.stumm,
    ausschnitt: ohneAusschnitt ? null : ausschnitt ?? this.ausschnitt,
    tempo: tempo ?? this.tempo,
    ruhig: ruhig ?? this.ruhig,
  );

  /// Als JSON für die Datenbank, `null` wenn nichts bearbeitet ist.
  String? get json => istNeutral
      ? null
      : jsonEncode({
          if (drehung % 4 != 0) 'drehung': drehung % 4,
          if (stumm) 'stumm': true,
          if (ausschnitt != null && !ausschnitt!.istGanz)
            'ausschnitt': ausschnitt!.alsListe,
          if (tempo != 1) 'tempo': tempo,
          if (ruhig) 'ruhig': true,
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
      return Videobearbeitung(
        drehung: ((w['drehung'] as num?)?.toInt() ?? 0) % 4,
        stumm: w['stumm'] == true,
        ausschnitt: a is List && a.length == 4
            ? Videoausschnitt.aus([for (final x in a) (x as num).toDouble()])
            : null,
        tempo: t is num && t > 0 ? t.toDouble() : 1,
        ruhig: w['ruhig'] == true,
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
      other.ruhig == ruhig;

  @override
  int get hashCode => Object.hash(drehung % 4, stumm, ausschnitt, tempo, ruhig);

  @override
  String toString() => 'Videobearbeitung(${json ?? 'neutral'})';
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
/// stumm – Beruhigen kennt es nicht). Unter Linux und Windows ffmpeg, und
/// dort hängt es an den Filtern, die das mitgelieferte ffmpeg kennt: Das
/// Windows-Paket ist bewusst schlank gebaut (tool/windows_ffmpeg.sh), und
/// vidstab steht unter GPL, fehlt dort also immer.
class Videomoeglichkeiten {
  const Videomoeglichkeiten({
    this.schneiden = false,
    this.drehen = false,
    this.stumm = false,
    this.ausschnitt = false,
    this.tempo = false,
    this.tempoMitTon = false,
    this.beruhigen = false,
  });

  final bool schneiden;
  final bool drehen;
  final bool stumm;
  final bool ausschnitt;
  final bool tempo;

  /// Ob der Ton beim geänderten Tempo bleiben kann. Sonst entfällt er.
  final bool tempoMitTon;
  final bool beruhigen;

  static const keine = Videomoeglichkeiten();

  /// Was AVFoundation unter macOS kann.
  static const avFoundation = Videomoeglichkeiten(
    schneiden: true,
    drehen: true,
    stumm: true,
    ausschnitt: true,
    tempo: true,
    tempoMitTon: true,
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
      );

  /// Ob [b] sich hier rechnen lässt.
  bool kann(Videobearbeitung b) =>
      schneiden &&
      (b.drehung % 4 == 0 || drehen) &&
      (b.ausschnitt == null || b.ausschnitt!.istGanz || ausschnitt) &&
      (b.tempo == 1 || tempo) &&
      (!b.ruhig || beruhigen);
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
List<String> videofilter(
  Videobearbeitung b, {
  Beruhigung beruhigung = Beruhigung.keine,
  bool vidstabErkennen = false,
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
  if (b.tempo != 1) f.add('setpts=PTS/${_zahl(b.tempo)}');
  // Gängig abspielbar, auch wenn die Quelle 10 Bit hat.
  f.add('format=yuv420p');
  return f;
}

/// Die Tonfilter für [b]: `atempo` kann je Stufe nur 0,5- bis 2-fach,
/// stärkere Änderungen werden verkettet.
List<String> tonfilter(Videobearbeitung b) {
  if (b.stumm || b.tempo == 1) return const [];
  final f = <String>[];
  var rest = b.tempo;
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

/// Die Schalter für einen ffmpeg-Lauf, der [quelle] von [start] bis
/// [ende] nach [ziel] rechnet und dabei [b] anwendet.
///
/// [videokodierer] sind die Schalter des H.264-Kodierers (siehe
/// `h264Schalter`). Ohne [tonMitTempo] (ffmpeg ohne `atempo`) entfällt
/// der Ton, sobald das Tempo nicht 1 ist – sonst liefe er gegen das Bild.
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
}) {
  final ohneTon = b.stumm || vidstabErkennen || (b.tempo != 1 && !tonMitTempo);
  final ton = tonfilter(b);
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
        if (ton.isNotEmpty) ...['-af', ton.join(',')],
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
