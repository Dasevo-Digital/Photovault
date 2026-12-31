/// **Digitalisierte Videobänder in Szenen zerlegen (#762)** – die Analyse,
/// der Szenenplan, aus dem der Arbeitsbereich ein Band zerlegt, und der
/// Schnitt einer Szene.
///
/// Ein Band (MiniDV, VHS, Hi8 …) ist nach dem Einspielen eine einzige
/// Datei von ein bis drei Stunden, und sie stand bisher als *eine*
/// Aufnahme am Tag des Digitalisierens. Hier wird es in die Aufnahmen
/// zerlegt, aus denen es besteht:
///
///   * **DV mit Aufnahmezeit** (MiniDV, Digital8): Die Zeit steht in jedem
///     Bild, Sprünge sind die Grenzen, und jede Szene bekommt ihr Datum
///     auf die Sekunde ([DvBand]). Geschnitten wird verlustfrei.
///   * **Alles andere** (VHS, Hi8, Video8 – als MP4, MPEG oder DV über
///     einen Wandler): Schwarzbilder und harte Schnitte im Bild
///     ([szenengrenzenIm]). Das Datum kommt aus der Einblendung, wenn die
///     Kamera eine aufgenommen hat, sonst von Hand.
///
/// **Woher die Bilder kommen.** Unter Linux und Windows liefert ffmpeg
/// jedes Bild als Probe (32 × 24 Punkte) in einem Durchgang. Unter macOS
/// darf die App kein ffmpeg starten; dort greift AVFoundation alle halbe
/// Sekunde ein Standbild, und jede gefundene Grenze wird danach auf ein
/// Bild genau eingegabelt ([verfeinereGrenze]). Fehlt dem ffmpeg der
/// Rohdatenausgang (ältere Windows-Pakete), geht es denselben Weg.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kern/berechne.dart';
import 'package:kern/db/database.dart' show AufnahmeDatierung;
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;

import 'dv_band.dart';
import 'native_image_converter.dart';
import 'szenenerkennung.dart';
import 'videobearbeiter.dart';

export 'szenenerkennung.dart' show Empfindlichkeit;

/// Ein Standbild des Bandes bei einer Sekunde, als JPEG – oder `null`.
typedef Standbild = Future<Uint8List?> Function(double sekunde);

/// Die Analyse wurde abgebrochen.
class BandAbgebrochen implements Exception {
  const BandAbgebrochen();

  @override
  String toString() => 'pv_videoband_abgebrochen';
}

/// Codecs, deren Bilder für sich stehen: Ein Schnitt mit `-c copy` trifft
/// jedes Bild genau und bleibt verlustfrei. Alles andere (H.264, MPEG-2 …)
/// beginnt eine Szene nur an einem Schlüsselbild und wird deshalb neu
/// kodiert.
const intraCodecs = {
  'dvvideo',
  'mjpeg',
  'huffyuv',
  'ffvhuff',
  'ffv1',
  'utvideo',
  'magicyuv',
  'prores',
  'dnxhd',
  'rawvideo',
  'v210',
};

/// Was ffprobe über ein Band sagt.
class Bandangaben {
  const Bandangaben({this.dauer, this.bildrate, this.codec});

  final double? dauer;
  final double? bildrate;
  final String? codec;
}

/// Länge, Bildrate und Codec über ffprobe; leer ohne ffprobe (macOS).
Future<Bandangaben> bandangaben(String pfad) async {
  final ffprobe = await DesktopImageTools.aufruf('ffprobe');
  if (ffprobe == null) return const Bandangaben();
  try {
    final r = await DesktopImageTools.laufeBegrenzt(
      ffprobe,
      grenze: DesktopImageTools.auskunftsgrenze,
      [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=codec_name,r_frame_rate,avg_frame_rate',
        '-show_entries',
        'format=duration',
        '-of',
        'json',
        pfad,
      ],
    );
    if (r == null || r.exitCode != 0) return const Bandangaben();
    final j = jsonDecode('${r.stdout}') as Map<String, Object?>;
    final spur = ((j['streams'] as List?) ?? const []).firstOrNull as Map?;
    final format = j['format'] as Map?;
    return Bandangaben(
      dauer: double.tryParse('${format?['duration']}'),
      bildrate:
          bildrateAus('${spur?['avg_frame_rate']}') ??
          bildrateAus('${spur?['r_frame_rate']}'),
      codec: spur?['codec_name'] as String?,
    );
  } catch (_) {
    return const Bandangaben();
  }
}

/// „30000/1001“ → 29,97; `null` für „0/0“ und Unsinn.
double? bildrateAus(String text) {
  final teile = text.split('/');
  final z = double.tryParse(teile.first);
  final n = teile.length > 1 ? double.tryParse(teile[1]) : 1.0;
  if (z == null || n == null || n == 0) return null;
  final r = z / n;
  return r > 0 && r < 1000 ? r : null;
}

/// Die Standbilder des Bandes über den Weg der Plattform (AVFoundation
/// unter macOS, ffmpeg sonst), höchstens [kante] Punkte gross.
Standbild standbilderVon(
  String pfad,
  double dauer, {
  int kante = 64,
  bool hoheQualitaet = false,
}) => (sekunde) async {
  if (dauer <= 0) return null;
  final r = await NativeImageConverter.generateVideoThumbnail(
    File(pfad),
    maxDimension: kante,
    anteil: (sekunde / dauer).clamp(0, 1).toDouble(),
    hoheQualitaet: hoheQualitaet,
  );
  return r?.jpegBytes;
};

/// Liest ein DV-Band im Hintergrund, Stück für Stück (siehe
/// [leseDvStueck]). `null`, wenn [pfad] kein DV ist.
Future<DvBand?> leseDvBand(
  String pfad, {
  void Function(double anteil)? fortschritt,
  bool Function()? abgebrochen,
}) async {
  if (!kannDvSein(pfad)) return null;
  final versaetze = <Int64List>[];
  final zeiten = <Int64List>[];
  bool? pal;
  var ab = 0;
  while (true) {
    if (abgebrochen?.call() ?? false) throw const BandAbgebrochen();
    final s = await berechne(leseDvStueck, (
      pfad: pfad,
      ab: ab,
      hoechstens: 3000,
      pal: pal,
    ));
    if (s.mehrkanal) return null;
    pal ??= s.pal;
    if (s.versaetze.isNotEmpty) {
      versaetze.add(s.versaetze);
      zeiten.add(s.zeiten);
    }
    fortschritt?.call(s.laenge == 0 ? 1 : math.min(1, s.weiter / s.laenge));
    if (s.fertig || s.versaetze.isEmpty) break;
    ab = s.weiter;
  }
  if (pal == null || versaetze.isEmpty) return null;
  Int64List flach(List<Int64List> teile) {
    final alles = Int64List(teile.fold(0, (n, t) => n + t.length));
    var i = 0;
    for (final t in teile) {
      alles.setAll(i, t);
      i += t.length;
    }
    return alles;
  }

  return DvBand(pal: pal, versaetze: flach(versaetze), zeiten: flach(zeiten));
}

/// Jedes Bild von [pfad] als Probe, über ffmpeg in einem Durchgang –
/// `null`, wenn ffmpeg fehlt oder keinen Rohdatenausgang hat.
///
/// [bildrate] Proben je Sekunde (die des Bandes, höchstens 30): Die
/// Grenzen liegen dann auf ein Bild genau.
Future<Bildverlauf?> verlaufMitFfmpeg(
  String pfad, {
  required double bildrate,
  double? dauer,
  void Function(double anteil)? fortschritt,
  bool Function()? abgebrochen,
}) async {
  final ffmpeg = await DesktopImageTools.aufruf('ffmpeg');
  if (ffmpeg == null) return null;
  final rate = bildrate.clamp(1, 30).toDouble();
  final prozess = await Process.start(ffmpeg, [
    '-nostdin',
    '-v',
    'error',
    '-i',
    pfad,
    '-an',
    '-sn',
    '-dn',
    '-vf',
    'fps=${rate.toStringAsFixed(6)},'
        'scale=$probeBreite:$probeHoehe:flags=area,format=rgb24',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgb24',
    '-',
  ]);
  unawaited(prozess.stdin.close().then((_) {}, onError: (_) {}));
  final fehler = prozess.stderr.transform(systemEncoding.decoder).join();
  final verlauf = Bildverlauf();
  final probe = Uint8List(probeBytes);
  var gefuellt = 0;
  var abbruch = false;
  final erwartet = dauer == null || dauer <= 0 ? null : dauer * rate;
  final uhr = Timer(kodiergrenze, () => prozess.kill(ProcessSignal.sigkill));
  try {
    await for (final teil in prozess.stdout) {
      var i = 0;
      while (i < teil.length) {
        final n = math.min(probeBytes - gefuellt, teil.length - i);
        probe.setRange(gefuellt, gefuellt + n, teil, i);
        gefuellt += n;
        i += n;
        if (gefuellt == probeBytes) {
          verlauf.fuegeHinzu(verlauf.laenge / rate, Uint8List.fromList(probe));
          gefuellt = 0;
          if (verlauf.laenge % 250 == 0) {
            if (erwartet != null) {
              fortschritt?.call(math.min(1, verlauf.laenge / erwartet));
            }
            if (abgebrochen?.call() ?? false) {
              abbruch = true;
              prozess.kill(ProcessSignal.sigkill);
            }
          }
        }
      }
      if (abbruch) break;
    }
    final code = await prozess.exitCode;
    await fehler;
    if (abbruch) throw const BandAbgebrochen();
    if (code != 0 || verlauf.laenge == 0) return null;
    return verlauf;
  } finally {
    uhr.cancel();
  }
}

/// Proben alle [schritt] Sekunden über [bild] – der Weg ohne ffmpeg.
Future<Bildverlauf> verlaufAusStandbildern(
  Standbild bild, {
  required double dauer,
  double schritt = 0.5,
  void Function(double anteil)? fortschritt,
  bool Function()? abgebrochen,
}) async {
  final verlauf = Bildverlauf();
  final anzahl = math.max(1, (dauer / schritt).floor());
  for (var i = 0; i < anzahl; i++) {
    if (abgebrochen?.call() ?? false) throw const BandAbgebrochen();
    final zeit = i * schritt;
    final jpeg = await bild(zeit);
    final probe = jpeg == null ? null : probeAusBild(jpeg);
    if (probe != null) verlauf.fuegeHinzu(zeit, probe);
    if (i % 10 == 0) fortschritt?.call(i / anzahl);
  }
  return verlauf;
}

/// Gabelt eine Grenze zwischen [vor] (noch die alte Szene) und [nach]
/// (schon die neue) auf [genauigkeit] Sekunden ein: Jede Mitte wird der
/// Seite zugeschlagen, der sie ähnlicher sieht – bei [nachSchwarz] danach,
/// ob sie schwarz ist. Gibt den Beginn der neuen Szene zurück.
Future<double> verfeinereGrenze(
  Standbild bild,
  double vor,
  double nach, {
  required bool nachSchwarz,
  double genauigkeit = 0.04,
}) async {
  Future<Uint8List?> probeBei(double t) async {
    final j = await bild(t);
    return j == null ? null : probeAusBild(j);
  }

  var a = vor, b = nach;
  var pa = await probeBei(a);
  var pb = await probeBei(b);
  if (pa == null || pb == null) return nach;
  while (b - a > genauigkeit) {
    final m = (a + b) / 2;
    final pm = await probeBei(m);
    if (pm == null) break;
    final wieVorher = nachSchwarz
        ? istSchwarzbild(pm)
        : bildunterschied(pa!, pm) < bildunterschied(pm, pb!);
    if (wieVorher) {
      a = m;
      pa = pm;
    } else {
      b = m;
      pb = pm;
    }
  }
  return b;
}

/// Woher die Szenengrenzen stammen.
enum Szenenquelle { bandzeit, bildinhalt }

/// Was die Analyse eines Bandes ergab.
class Bandanalyse {
  const Bandanalyse({
    required this.pfad,
    required this.dauer,
    required this.grenzen,
    required this.quelle,
    this.dv,
    this.codec,
    this.bildrate,
  });

  final String pfad;
  final double dauer;

  /// Wo neue Szenen beginnen, in Sekunden, aufsteigend, ohne 0.
  final List<double> grenzen;
  final Szenenquelle quelle;

  /// Das gelesene DV-Band, wenn [pfad] eins ist – auch ohne Aufnahmezeit:
  /// geschnitten wird dann trotzdem verlustfrei.
  final DvBand? dv;
  final String? codec;
  final double? bildrate;

  /// Ob die Szenen ohne neu zu kodieren entstehen.
  bool get verlustfrei =>
      dv != null || (!Platform.isMacOS && intraCodecs.contains(codec));

  /// Die Endung der Szenen: DV als rohes DV, verlustfrei Geschnittenes im
  /// Container des Bandes, Neukodiertes als MP4.
  String get szenenendung {
    if (dv != null) return '.dv';
    if (verlustfrei) return p.extension(pfad).toLowerCase();
    return '.mp4';
  }
}

/// Analysiert das Band [pfad].
///
/// DV mit Aufnahmezeit wird nach der Zeit zerlegt, alles andere – und DV,
/// wenn [bildinhalt] es verlangt – nach dem Bild. [standbild] ersetzt in
/// Prüfständen den Weg über die Plattform; [mitFfmpeg] `false` erzwingt
/// den Weg über Standbilder.
Future<Bandanalyse> analysiereBand(
  String pfad, {
  bool bildinhalt = false,
  Empfindlichkeit empfindlichkeit = Empfindlichkeit.mittel,
  DvBand? dv,
  Standbild? standbild,
  bool mitFfmpeg = true,
  void Function(double anteil)? fortschritt,
  bool Function()? abgebrochen,
}) async {
  final band =
      dv ??
      await leseDvBand(
        pfad,
        fortschritt: bildinhalt ? null : fortschritt,
        abgebrochen: abgebrochen,
      );
  if (band != null && band.hatZeiten && !bildinhalt) {
    return Bandanalyse(
      pfad: pfad,
      dauer: band.dauer,
      grenzen: [for (final b in band.szenengrenzen()) b / band.bildrate],
      quelle: Szenenquelle.bandzeit,
      dv: band,
      codec: 'dvvideo',
      bildrate: band.bildrate,
    );
  }
  final angaben = band != null
      ? Bandangaben(dauer: band.dauer, bildrate: band.bildrate)
      : await bandangaben(pfad);
  var dauer = angaben.dauer;
  if (dauer == null || dauer <= 0) {
    final r = await NativeImageConverter.generateVideoThumbnail(
      File(pfad),
      maxDimension: 64,
    );
    dauer = r?.durationSeconds;
  }
  if (dauer == null || dauer <= 0) {
    throw const FormatException('pv_videoband_unlesbar');
  }
  Bildverlauf? verlauf;
  if (mitFfmpeg && standbild == null && !Platform.isMacOS) {
    verlauf = await verlaufMitFfmpeg(
      pfad,
      bildrate: angaben.bildrate ?? 25,
      dauer: dauer,
      fortschritt: fortschritt,
      abgebrochen: abgebrochen,
    );
  }
  final List<double> grenzen;
  if (verlauf != null) {
    grenzen = [
      for (final g in szenengrenzenIm(
        verlauf,
        empfindlichkeit: empfindlichkeit,
        dauer: dauer,
      ))
        g.zeit,
    ];
  } else {
    final bild = standbild ?? standbilderVon(pfad, dauer);
    // Jede Probe ist hier ein eigener Aufruf; bei Bändern über eine Stunde
    // reicht jede Sekunde – kürzere Szenen fallen ohnehin heraus.
    final schritt = dauer > 3600 ? 1.0 : 0.5;
    final grob = await verlaufAusStandbildern(
      bild,
      dauer: dauer,
      schritt: schritt,
      fortschritt: (a) => fortschritt?.call(a * 0.9),
      abgebrochen: abgebrochen,
    );
    final gefunden = szenengrenzenIm(
      grob,
      empfindlichkeit: empfindlichkeit,
      dauer: dauer,
    );
    grenzen = [];
    for (var i = 0; i < gefunden.length; i++) {
      if (abgebrochen?.call() ?? false) throw const BandAbgebrochen();
      final g = gefunden[i];
      final vor = g.probe > 0 ? grob.zeiten[g.probe - 1] : g.zeit - schritt;
      grenzen.add(
        await verfeinereGrenze(
          bild,
          vor,
          g.zeit,
          nachSchwarz: g.nachSchwarz,
          genauigkeit: 1 / (angaben.bildrate ?? 25),
        ),
      );
      fortschritt?.call(0.9 + 0.1 * (i + 1) / gefunden.length);
    }
  }
  return Bandanalyse(
    pfad: pfad,
    dauer: dauer,
    grenzen: grenzen,
    quelle: Szenenquelle.bildinhalt,
    dv: band,
    codec: band != null ? 'dvvideo' : angaben.codec,
    bildrate: angaben.bildrate,
  );
}

/// Eine Szene im Plan.
class Bandszene {
  Bandszene(this.start, this.ende, {this.bandzeit});

  double start;
  double ende;

  /// Die Aufnahmezeit aus dem DV-Band, auf die Sekunde.
  DateTime? bandzeit;

  /// Ein Datum, wie die Datierung es kennt: von Hand oder aus der
  /// Einblendung. Geht vor [bandzeit].
  AufnahmeDatierung? datierung;

  /// Ob [datierung] aus der Einblendung gelesen wurde.
  bool ausEinblendung = false;

  /// Ob die Szene eine Aufnahme wird (Rauschen, Schwarz lässt man weg).
  bool uebernehmen = true;

  /// Miniatur zum Wiedererkennen.
  Uint8List? vorschau;

  double get dauer => ende - start;

  /// Wo die Miniatur gegriffen wird: eine Sekunde hinein, höchstens ein
  /// Viertel – das erste Bild ist oft noch schwarz oder verzerrt.
  double get vorschaustelle => start + math.min(1, dauer / 4);

  bool get hatDatum => datierung != null || bandzeit != null;
}

/// Die Szenen eines Bandes, wie der Arbeitsbereich sie zeigt: aus der
/// Analyse vorgeschlagen, von Hand geteilt und zusammengelegt.
class Szenenplan {
  Szenenplan(this.analyse) {
    final punkte = [0.0, ...analyse.grenzen, analyse.dauer];
    for (var i = 0; i + 1 < punkte.length; i++) {
      final s = Bandszene(punkte[i], punkte[i + 1]);
      s.bandzeit = _bandzeit(s.start);
      szenen.add(s);
    }
  }

  final Bandanalyse analyse;
  final szenen = <Bandszene>[];

  /// So kurz darf eine Szene beim Teilen höchstens werden.
  static const kuerzeste = 0.5;

  DateTime? _bandzeit(double start) {
    final dv = analyse.dv;
    if (dv == null || !dv.hatZeiten) return null;
    return dv.zeitAb(dv.bildBei(start));
  }

  /// [zeit] auf ein Bild gerundet, wo die Bildrate bekannt ist.
  double aufBild(double zeit) {
    final rate = analyse.dv?.bildrate ?? analyse.bildrate;
    if (rate == null || rate <= 0) return zeit;
    return (zeit * rate).round() / rate;
  }

  /// Ob sich Szene [i] bei [zeit] teilen lässt.
  bool kannTeilen(int i, double zeit) {
    if (i < 0 || i >= szenen.length) return false;
    final s = szenen[i];
    final t = aufBild(zeit);
    return t - s.start >= kuerzeste && s.ende - t >= kuerzeste;
  }

  /// Teilt Szene [i] bei [zeit]. Die neue zweite Hälfte übernimmt die
  /// Auswahl und eine von Hand gesetzte Datierung, die Bandzeit kommt neu
  /// aus dem Band.
  void teile(int i, double zeit) {
    if (!kannTeilen(i, zeit)) return;
    final s = szenen[i];
    final t = aufBild(zeit);
    final neu = Bandszene(t, s.ende, bandzeit: _bandzeit(t))
      ..uebernehmen = s.uebernehmen
      ..datierung = s.ausEinblendung ? null : s.datierung;
    s.ende = t;
    s.vorschau = null;
    szenen.insert(i + 1, neu);
  }

  /// Legt Szene [i] mit der folgenden zusammen; Datum und Auswahl der
  /// ersten bleiben.
  void legeZusammen(int i) {
    if (i < 0 || i + 1 >= szenen.length) return;
    final s = szenen[i];
    final folgende = szenen.removeAt(i + 1);
    s.ende = folgende.ende;
    s.datierung ??= folgende.datierung;
    s.uebernehmen = s.uebernehmen || folgende.uebernehmen;
  }
}

/// Schneidet die Szene [start] bis [ende] aus dem Band nach
/// `[zielOhneEndung][Bandanalyse.szenenendung]` und gibt den Pfad zurück –
/// `null`, wenn es nicht gelang.
///
/// DV: die Bilder selbst ([schreibeDvSzene]), auf allen Plattformen
/// verlustfrei. Sonst unter Linux und Windows mit ffmpeg – bei Codecs ohne
/// Bezüge zwischen den Bildern ([intraCodecs]) verlustfrei, sonst neu als
/// H.264 –, unter macOS über AVFoundation, neu kodiert.
Future<String?> schneideSzene(
  Bandanalyse a,
  double start,
  double ende,
  String zielOhneEndung,
) async {
  final ziel = '$zielOhneEndung${a.szenenendung}';
  final dv = a.dv;
  if (dv != null) {
    final von = dv.bildBei(start);
    final bis = ende >= a.dauer - 1e-6 ? dv.bilder : dv.bildBei(ende);
    if (bis <= von) return null;
    await berechne(schreibeDvSzene, (
      quelle: a.pfad,
      ziel: ziel,
      versaetze: Int64List.fromList(dv.versaetze.sublist(von, bis)),
      bildgroesse: dv.bildgroesse,
    ));
    return ziel;
  }
  final quelle = File(a.pfad);
  final bool ok;
  if (Platform.isMacOS) {
    ok = await NativeImageConverter.trimVideo(
      quelle,
      startSeconds: start,
      endSeconds: ende,
      outputPath: ziel,
    );
  } else if (a.verlustfrei) {
    ok = await DesktopImageTools.trimVideo(
      quelle,
      startSekunden: start,
      endSekunden: ende,
      zielPfad: ziel,
    );
  } else {
    ok = await bearbeiteVideoMitFfmpeg(
      quelle,
      start: start,
      ende: ende,
      b: const Videobearbeitung(),
      zielPfad: ziel,
    );
  }
  return ok && await File(ziel).exists() ? ziel : null;
}

/// Liest das Datum aus der Einblendung am Anfang einer Szene: drei
/// Standbilder (nach einer halben, zwei und vier Sekunden), bis eins eins
/// trägt. Camcorder blenden das Datum meist nur zu Beginn einer Aufnahme
/// ein. [text] ist die Texterkennung der Plattform.
Future<DateTime?> leseEinblendung(
  Standbild bild,
  Future<String?> Function(Uint8List jpeg) text,
  double start,
  double ende,
) async {
  for (final nach in const [0.5, 2.0, 4.0]) {
    final t = start + nach;
    if (t >= ende) break;
    final jpeg = await bild(t);
    if (jpeg == null) continue;
    final erkannt = await text(jpeg);
    if (erkannt == null || erkannt.trim().isEmpty) continue;
    final d = datumAusEinblendung(erkannt);
    if (d != null) return d;
  }
  return null;
}
