import 'dart:math' as math;
import '../db/database.dart';
import 'automasken.dart' show Automaskenvorgabe;
import '../protokoll.dart';
import 'cube_lut.dart';
import 'develop_color.dart';
import 'farbtabellen.dart';
import 'objektivprofil.dart';
import 'storage_paths.dart';
import 'bildzuschnitt.dart';
import 'weissabgleich.dart';

/// Regler-Werte des DevelopScreen für [NativeImageConverter.developImage] –
/// unveränderlich, damit sich ein Satz Einstellungen einfach speichern/
/// zurücksetzen lässt. `temperature`/`tint` sind bewusst nullable (statt
/// eines Zahlen-Default): `null` bedeutet "Kamera-Weißabgleich
/// unverändert lassen", nicht "auf 0 setzen" – anders als bei den übrigen
/// Reglern gibt es hier keinen sinnvollen neutralen Zahlenwert.
class DevelopAdjustments {
  final double exposure; // -3..3 EV
  /// Kelvin in [temperaturMin]..[temperaturMax], null = Weißabgleich der
  /// Kamera. Eine Verschiebung, kein Messwert: 6500 ändert nichts, höher ist
  /// wärmer, tiefer kühler wie in Lightroom (#466) – bei RAW wie bei allem
  /// anderen, auf jedem Gerät (#356). Die Rechnung steht in
  /// [weissabgleichFaktoren].
  final double? temperature;

  /// -100..100, null = Weißabgleich der Kamera. Höher ist magenta, tiefer
  /// grün.
  final double? tint;
  final double contrast; // -1..1
  final double shadows; // -1..1

  /// Lichter, -1..1 – das Gegenstück zu [shadows]. Negativ holt einen
  /// überstrahlten Himmel zurück.
  final double highlights;

  /// 0..1 schärft. In einer Maske auch −1..0: weichzeichnen (#511), etwa
  /// den Hintergrund hinter der Motivmaske für künstliche Tiefenschärfe.
  /// Die Stärke folgt der Bildgrösse, siehe [weichzeichnenRadius].
  final double sharpness;
  final double noiseReduction; // 0..1

  /// Lokaler Mikrokontrast, -1..1. Negativ weicht auf, positiv arbeitet
  /// Struktur heraus.
  final double clarity;

  /// Randabdunklung, -1..1. Negativ dunkelt ab, positiv hellt auf.
  final double vignette;

  /// Dunst entfernen, -1..1 (#663). Positiv nimmt Dunst heraus, negativ
  /// legt Nebel darüber – beides nach der Karte aus `dunstkarte.dart`, die
  /// jeder Renderweg an derselben Stelle der Kette selbst rechnet.
  final double dehaze;

  /// Struktur, -1..1 (#663): feiner Kontrast mit einem Radius zwischen
  /// Schärfe und Klarheit. Negativ glättet feine Strukturen (Haut).
  final double structure;

  /// Körnung, 0..1 (#616): Filmkorn, als letzter Schritt vor den Masken.
  /// Die Körner messen [kornZelle] Punkte; gesetzt wird es am
  /// unbeschnittenen Bild, ein Ausschnitt vergrössert es wie beim Film.
  final double grain;

  /// Farbsaum entfernen, je 0..1 (#670): violette und grüne Säume an
  /// harten Kanten verlieren ihre Farbe. Nur für das ganze Bild.
  final double defringePurple;
  final double defringeGreen;

  /// Ob das Objektiv korrigiert wird: mit den Daten der Kamera (Core Image,
  /// Sony) oder dem Profil aus Lensfun ([objektivprofil]).
  final bool lensCorrectionEnabled;

  /// Objektivkorrektur von Hand, je -1..1 (#792): Verzeichnung (positiv
  /// gegen Tonne), Randabdunklung (positiv hellt die Ecken auf) und der
  /// Farbquerfehler von Rot und Blau. Zusätzlich zum Profil, auch ohne
  /// eines. Nur für das ganze Bild. Was ±1 bedeutet, steht in
  /// [Objektivprofil.handVerzeichnungsbeiwert] und daneben.
  final double lensDistortion;
  final double lensVignetting;
  final double lensTcaRed;
  final double lensTcaBlue;

  /// Das Lensfun-Profil dieser Aufnahme, falls eins passt (#792). Steht
  /// nicht in der Datenbank: Es folgt aus Kamera, Objektiv, Brennweite und
  /// Blende der Datei und wird vor dem Rendern angehängt
  /// ([mitObjektivprofil]). Wirkt nur mit [lensCorrectionEnabled].
  final Objektivprofil? objektivprofil;

  /// Tonwertkurve und Farbmischer (siehe develop_color.dart). Anders als
  /// die Regler darüber gehen sie nicht als Zahl über den Kanal, sondern
  /// als fertig ausgerechnete Nachschlagetabelle – die Mathematik liegt
  /// bewusst nur in Dart, nicht noch einmal in Swift.
  final ToneCurve toneCurve;
  final ColorMixer colorMixer;

  /// Eine importierte Farbtabelle und wie stark sie wirkt.
  ///
  /// Sie geht nicht als eigener Schritt über den Kanal: [buildColorCube]
  /// rechnet sie in denselben Würfel hinein, den der Mischer erzeugt.
  /// Beide Renderpfade bekommen dadurch weiterhin genau einen Würfel.
  final CubeLut? lut;
  final double lutStrength;
  final Bildzuschnitt zuschnitt;

  const DevelopAdjustments({
    this.exposure = 0,
    this.temperature,
    this.tint,
    this.contrast = 0,
    this.shadows = 0,
    this.highlights = 0,
    this.sharpness = 0,
    this.noiseReduction = 0,
    this.clarity = 0,
    this.vignette = 0,
    this.dehaze = 0,
    this.structure = 0,
    this.grain = 0,
    this.defringePurple = 0,
    this.defringeGreen = 0,
    this.lensCorrectionEnabled = true,
    this.lensDistortion = 0,
    this.lensVignetting = 0,
    this.lensTcaRed = 0,
    this.lensTcaBlue = 0,
    this.objektivprofil,
    this.toneCurve = ToneCurve.neutral,
    this.colorMixer = ColorMixer.neutral,
    this.lut,
    this.lutStrength = 1,
    this.zuschnitt = Bildzuschnitt.ganz,
  });

  /// Ob überhaupt ein Farbwürfel gebraucht wird.
  ///
  /// Ein Look allein genügt dafür – ohne diese Prüfung liesse ein neutraler
  /// Mischer die Tabelle fallen, und die Datei hätte keine Wirkung.
  bool get brauchtFarbwuerfel =>
      !colorMixer.istNeutral || (lut != null && lutStrength > 0);

  /// Alle Regler auf "unverändert" – DevelopScreen zeigt bei fehlenden
  /// gespeicherten Einstellungen bewusst direkt die vorhandene Vorschau-/
  /// Originaldatei an, statt hierfür extra nativ neu zu rendern (siehe
  /// DevelopScreen._init).
  static const neutral = DevelopAdjustments();

  /// Dieselben Werte mit einem anderen Zuschnitt – für die Pixelansicht,
  /// die einen Ausschnitt in voller Grösse rechnet. Eine Stelle statt einer
  /// Liste aller Regler am Aufrufer, die beim nächsten neuen Regler einen
  /// vergässe.
  DevelopAdjustments mitZuschnitt(Bildzuschnitt z) =>
      _mit(zuschnitt: z, objektivprofil: objektivprofil);

  /// Dieselben Werte mit dem Lensfun-Profil der Aufnahme (#792), oder
  /// ohne ([p] `null`).
  DevelopAdjustments mitObjektivprofil(Objektivprofil? p) =>
      _mit(zuschnitt: zuschnitt, objektivprofil: p);

  DevelopAdjustments _mit({
    required Bildzuschnitt zuschnitt,
    required Objektivprofil? objektivprofil,
  }) => DevelopAdjustments(
    exposure: exposure,
    temperature: temperature,
    tint: tint,
    contrast: contrast,
    shadows: shadows,
    highlights: highlights,
    sharpness: sharpness,
    noiseReduction: noiseReduction,
    clarity: clarity,
    vignette: vignette,
    dehaze: dehaze,
    structure: structure,
    grain: grain,
    defringePurple: defringePurple,
    defringeGreen: defringeGreen,
    lensCorrectionEnabled: lensCorrectionEnabled,
    lensDistortion: lensDistortion,
    lensVignetting: lensVignetting,
    lensTcaRed: lensTcaRed,
    lensTcaBlue: lensTcaBlue,
    objektivprofil: objektivprofil,
    toneCurve: toneCurve,
    colorMixer: colorMixer,
    lut: lut,
    lutStrength: lutStrength,
    zuschnitt: zuschnitt,
  );

  /// Was an Objektivkorrektur tatsächlich gerechnet wird (#792): das
  /// Profil, wenn eines angehängt und die Korrektur eingeschaltet ist, und
  /// die Handregler. [Objektivprofil.neutral], wenn nichts zu tun ist.
  Objektivprofil get objektiv =>
      (lensCorrectionEnabled
              ? objektivprofil ?? Objektivprofil.neutral
              : Objektivprofil.neutral)
          .mitHandreglern(
            verzeichnung: lensDistortion,
            randabdunklung: lensVignetting,
            rot: lensTcaRed,
            blau: lensTcaBlue,
          );

  /// Neutrale Kurve bzw. neutraler Mischer werden gar nicht erst
  /// übertragen: Die native Seite lässt den jeweiligen Filter dann weg,
  /// statt eine Identität durch Core Image zu schicken.
  ///
  /// Der Zuschnitt geht mit (#656): Core Image schneidet vor dem Kodieren
  /// und bezieht die Zielkante auf den Ausschnitt. Masken haben keinen und
  /// übertragen deshalb auch keinen.
  Map<String, Object?> toChannelMap() => {
    'exposure': exposure,
    'temperature': temperature,
    'tint': tint,
    'contrast': contrast,
    'shadows': shadows,
    'highlights': highlights,
    'sharpness': sharpness,
    'noiseReduction': noiseReduction,
    'clarity': clarity,
    'vignette': vignette,
    'dehaze': dehaze,
    'structure': structure,
    'grain': grain,
    'defringePurple': defringePurple,
    'defringeGreen': defringeGreen,
    'lensCorrectionEnabled': lensCorrectionEnabled,
    // Die Objektivkorrektur fertig verrechnet (#792), einmal mit und einmal
    // ohne Lensfun-Profil: Core Image nimmt die zweite, wenn es das
    // Objektiv selbst kennt (isLensCorrectionSupported) – sonst wäre die
    // Verzeichnung doppelt korrigiert.
    if (!objektiv.istNeutral) 'objektiv': objektiv.alsKanalwerte(),
    if (!objektiv.ohneProfil().istNeutral)
      'objektivOhneProfil': objektiv.ohneProfil().alsKanalwerte(),
    if (!toneCurve.istNeutral) 'toneCurveLut': buildCurveLut(toneCurve),
    if (brauchtFarbwuerfel) ...{
      'colorCube': buildColorCube(
        colorMixer,
        lut: lut,
        lutStaerke: lutStrength,
      ),
      'colorCubeSize': colorCubeSize,
    },
    if (!zuschnitt.istGanz) ...{
      'zuschnittLinks': zuschnitt.links,
      'zuschnittOben': zuschnitt.oben,
      'zuschnittBreite': zuschnitt.breite,
      'zuschnittHoehe': zuschnitt.hoehe,
      'zuschnittDrehungen': zuschnitt.drehungen,
    },
  };
}

/// Ein vollständiger Satz Entwicklungswerte, losgelöst von einem Foto.
///
/// Gebraucht, weil zwei Quellen dasselbe liefern sollen: die
/// Zwischenablage („Einstellungen kopieren") und eine benannte
/// Entwicklungs-Vorgabe. Ohne diesen gemeinsamen Träger stünde der
/// Übertragungsweg zweimal da – und die zweite Fassung vergässe beim
/// nächsten neuen Regler etwas, ohne dass es auffiele.
///
/// [regler] ist das, was zum Rendern gebraucht wird (samt geladener
/// Farbtabelle); die drei Textfelder sind das, was zum Speichern gebraucht
/// wird. Beides getrennt, weil Kurve und Mischer als JSON in der
/// Datenbank stehen, aber ausgerechnet an den Renderer gehen.
class Entwicklungswerte {
  final DevelopAdjustments regler;

  /// Pfad der Farbtabelle relativ zur Bibliothek – wandert unverändert in
  /// die Zieleinstellungen, damit das Zielfoto dieselbe Datei benennt.
  final String? lutPath;
  final String? toneCurveJson;
  final String? colorMixerJson;

  /// Das Foto, von dem die Werte stammen – wird beim Übertragen
  /// übersprungen. Bei einer Vorgabe `null`: Sie gehört zu keinem Foto.
  final String? quellAssetId;

  /// Die automatischen Masken (#542): Art, Name und Regler, ohne Fläche.
  /// Beim Übertragen wird jede auf dem Zielfoto neu gesucht.
  final List<Automaskenvorgabe> automasken;

  const Entwicklungswerte({
    required this.regler,
    this.lutPath,
    this.toneCurveJson,
    this.colorMixerJson,
    this.quellAssetId,
    this.automasken = const [],
  });
}

/// Eine KI-Objektmaske (siehe MaskEditor/DevelopMasks) für
/// [NativeImageConverter.developImage]: [maskFilePath] zeigt auf eine
/// Grauwert-PNG-Alphamaske, [adjustments] gilt nur innerhalb dieser Maske.
///
/// Die Tonwertkurve bleibt hier neutral, Masken führen keine (siehe
/// DevelopMasks in database.dart). Vom Farbmischer trägt eine Maske nur
/// die Sättigung (#616, siehe [reglerAusMaske]); sie geht wie beim ganzen
/// Bild als Farbwürfel über den Kanal.
class MaskAdjustmentLayer {
  final String maskFilePath;
  final DevelopAdjustments adjustments;

  const MaskAdjustmentLayer({
    required this.maskFilePath,
    required this.adjustments,
  });

  Map<String, Object?> toChannelMap() => {
    'path': maskFilePath,
    ...adjustments.toChannelMap(),
  };
}

/// Alle Regler einer gespeicherten Entwicklung – auch Klarheit, Vignette,
/// Kurve, Farbmischer und Farbtabelle. [lut] ist die schon geladene Tabelle
/// aus [DevelopSettingsData.lutPath] (siehe [ladeFarbtabelle]).
///
/// **Eine Stelle für alle Wege, die aus der Datenbank rendern** (#283):
/// das Neu-Rendern aller Entwicklungen, das Übertragen einer Entwicklung
/// und die Vorlage für Restaurierung und Entrauschen. Bis 3.51 baute jeder
/// davon seine eigene Liste, und zwei davon kannten nur die acht
/// Grundregler: „Alle Entwicklungen neu rendern“ schrieb jedes Foto ohne
/// Kurve, Mischer und Farbtabelle neu, und die Restaurierung rechnete auf
/// einer Vorlage ohne sie.
DevelopAdjustments reglerAusEinstellungen(
  DevelopSettingsData d, {
  CubeLut? lut,
}) => DevelopAdjustments(
  exposure: d.exposure,
  temperature: d.temperature,
  tint: d.tint,
  contrast: d.contrast,
  shadows: d.shadows,
  highlights: d.highlights,
  sharpness: d.sharpness,
  noiseReduction: d.noiseReduction,
  clarity: d.clarity,
  vignette: d.vignette,
  dehaze: d.dehaze,
  structure: d.structure,
  grain: d.grain,
  defringePurple: d.defringePurple,
  defringeGreen: d.defringeGreen,
  lensCorrectionEnabled: d.lensCorrectionEnabled,
  lensDistortion: d.lensDistortion,
  lensVignetting: d.lensVignetting,
  lensTcaRed: d.lensTcaRed,
  lensTcaBlue: d.lensTcaBlue,
  toneCurve: toneCurveAus(d.toneCurveJson),
  colorMixer: colorMixerAus(d.colorMixerJson),
  lut: lut,
  lutStrength: d.lutStrength,
  zuschnitt: Bildzuschnitt.aus(d.cropJson),
);

/// Die Regler einer gespeicherten Maske zum Rendern.
///
/// Eine Stelle für alle Wege, die Masken aus der Datenbank rendern – die
/// Vorschau im Entwickeln, das Neu-Rendern, das Übertragen, die
/// Restaurierung und die Arbeitsvorschauen. Bis 3.91 baute jeder davon
/// seine eigene Liste; ein neuer Maskenregler hätte an fünf Stellen
/// nachgetragen werden müssen.
DevelopAdjustments reglerAusMaske(DevelopMaskData m) => DevelopAdjustments(
  exposure: m.exposure,
  temperature: m.temperature,
  tint: m.tint,
  contrast: m.contrast,
  shadows: m.shadows,
  highlights: m.highlights,
  sharpness: m.sharpness,
  noiseReduction: m.noiseReduction,
  dehaze: m.dehaze,
  structure: m.structure,
  colorMixer: maskenmischer(m.saturation),
);

/// Der Farbmischer einer Maske: nur ihre Sättigung (#616). Den Mischer
/// rechnen beide Renderwege schon, auch für Masken – ein eigener Regler im
/// Shader und in Core Image wäre dieselbe Rechnung ein zweites Mal.
ColorMixer maskenmischer(double saettigung) => saettigung == 0
    ? ColorMixer.neutral
    : ColorMixer(const {}, saettigung: saettigung);

/// Die Kante eines Korns der Körnung (#616) in Punkten, für ein Bild
/// dieser Grösse: 1 bei 1600 Punkten langer Seite, wie die Radien der
/// übrigen Regler. In jedem Renderweg dieselbe Zahl.
double kornZelle(int breite, int hoehe) => math.max(breite, hoehe) / 1600;

/// Wie weit der Farbsaum-Regler (#670) zu beiden Seiten nach einer Kante
/// sucht, in ganzen Punkten: 1,5 bei 1600 Punkten langer Seite, mindestens
/// einer. Ganze Punkte, damit jeder Renderweg genau dieselben Nachbarn
/// liest, ob er zwischen Punkten mittelt oder nicht.
int saumAbstand(int breite, int hoehe) =>
    math.max(1, (1.5 * math.max(breite, hoehe) / 1600).round());

/// Lädt die Farbtabelle unter [relativerPfad], wenn eine hinterlegt ist.
///
/// Über [StoragePaths.bereit]: In einer verbundenen Bibliothek kommt die
/// Datei vom Server, wenn sie hier fehlt (#739). Ein Pfad mit `\` von
/// einem Windows-Rechner wird vorher umgestellt ([farbtabellenpfad]).
///
/// Fehlt die `.cube`-Datei inzwischen, geht es ohne sie weiter statt
/// abzubrechen: Der Rest der Werte ist deswegen nicht falsch, und ein
/// Abbruch mitten in einer Auswahl wäre die schlechtere Antwort.
Future<CubeLut?> ladeFarbtabelle(
  StoragePaths paths,
  String? relativerPfad,
) async {
  if (relativerPfad == null) return null;
  try {
    final datei = await paths.bereit(farbtabellenpfad(relativerPfad)!);
    return parseCubeLut(await datei.readAsString());
  } catch (e) {
    protokoll('Farbtabelle $relativerPfad nicht lesbar: $e');
    return null;
  }
}

/// Radius des Weichzeichners (Standardabweichung in Bildpunkten) für eine
/// negative Schärfe [staerke] (−1..0) auf einem Bild dieser Grösse (#511).
///
/// **Mit der Bildgrösse**, wie die Klarheit: Die Vorschau rechnet mit 1600
/// Punkten Kante, das Speichern mit 4096. Ein fester Radius sähe im
/// gespeicherten Bild nur halb so weich aus wie beim Einstellen. Bei −1
/// sind es 1,5 % der langen Seite – 24 Punkte in der Vorschau, deutlich
/// wie ein offenes Objektiv, ohne das Motiv zu verschmieren, wenn die
/// Maske nicht ganz sitzt.
double weichzeichnenRadius(double staerke, int breite, int hoehe) =>
    staerke >= 0 ? 0 : -staerke * 0.015 * math.max(breite, hoehe);
