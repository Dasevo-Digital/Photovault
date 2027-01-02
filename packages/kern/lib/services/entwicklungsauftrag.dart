import 'dart:io';
import 'dart:math' as math;

import '../db/database.dart';
import 'bildzuschnitt.dart';
import 'entwicklungswerte.dart';
import 'farbtabellen.dart' show FarbtabelleFehlt;
import 'storage_paths.dart';

/// Die lange Kante, mit der der Entwickeln-Bildschirm speichert – und auf
/// die sich die Ansicht in echter Pixelgrösse bezieht (#662).
///
/// Steht im Kern, seit auch der Server entscheidet, ob er ein Foto aus dem
/// Original entwickelt (#793).
const entwicklungSpeicherkante = 4096;

/// Die gespeicherte Entwicklung eines Fotos so, wie
/// `NativeImageConverter.developImage` sie aus dem Original rechnet: alle
/// Regler und die Masken.
///
/// Daraus entstehen die Vorlage für Restaurierung und Entrauschen und der
/// Export in voller Auflösung (#788). Die gespeicherte Fassung der
/// Entwicklung ist höchstens [entwicklungSpeicherkante] Punkte gross; wer
/// mehr will, rechnet hiermit aus dem Original.
class Entwicklungsauftrag {
  const Entwicklungsauftrag({
    required this.regler,
    this.masken = const [],
    this.zuschnitt = Bildzuschnitt.ganz,
  });

  /// Neutral, wenn das Foto keine gespeicherten Einstellungen hat.
  final DevelopAdjustments regler;
  final List<MaskAdjustmentLayer> masken;

  /// Der gespeicherte Zuschnitt, lesbar auch dann, wenn die Regler selbst
  /// gar nicht gebraucht werden (für die Kantenlänge, siehe
  /// [vollkanteNachZuschnitt]).
  final Bildzuschnitt zuschnitt;
}

/// Liest die Entwicklung von [asset] aus der Datenbank.
///
/// Die Regler kommen über [reglerAusEinstellungen], dieselbe Stelle wie
/// beim Neu-Rendern aller Entwicklungen: Ein neuer Regler kommt damit ohne
/// eigene Liste hierher mit.
///
/// Mit [streng] wirft eine hinterlegte, aber nicht lesbare Farbtabelle
/// [FarbtabelleFehlt], statt ohne sie weiterzurechnen (#739): Ein Export
/// soll dann lieber die gespeicherte Fassung nehmen, die den Look trägt.
/// Eine Maskendatei, die sich nicht holen lässt, wirft wie
/// [StoragePaths.bereit].
///
/// `null`, wenn [abgebrochen] zwischendurch ja sagt.
Future<Entwicklungsauftrag?> entwicklungsauftrag(
  AppDatabase db,
  StoragePaths paths,
  AssetData asset, {
  bool streng = false,
  bool Function()? abgebrochen,
}) async {
  bool vorbei() => abgebrochen?.call() ?? false;
  if (vorbei()) return null;
  final settings = await db.developSettingsForAsset(asset.id);
  if (vorbei()) return null;
  // Alle Regler, auch Kurve, Mischer und Farbtabelle – bis 3.51 nur die
  // acht Grundregler, und die Vorlage wich vom entwickelten Bild ab (#283).
  var regler = DevelopAdjustments.neutral;
  if (settings != null) {
    final lut = await ladeFarbtabelle(paths, settings.lutPath);
    if (streng && settings.lutPath != null && lut == null) {
      throw FarbtabelleFehlt(settings.lutPath!);
    }
    regler = reglerAusEinstellungen(settings, lut: lut);
  }
  if (vorbei()) return null;
  final masken = <MaskAdjustmentLayer>[];
  for (final m in await db.masksForAsset(asset.id)) {
    final datei = await paths.bereit(m.maskRelativePath);
    // Der Renderer liesse eine fehlende Maske still aus.
    if (streng && !await datei.exists()) {
      throw FileSystemException('pv_maske_fehlt', datei.path);
    }
    masken.add(
      MaskAdjustmentLayer(
        maskFilePath: datei.path,
        // Dieselbe Umrechnung wie Vorschau und Speichern, damit neue
        // Maskenregler (Dunst, Struktur, Sättigung, #663/#616) mitkommen.
        adjustments: reglerAusMaske(m),
      ),
    );
    if (vorbei()) return null;
  }
  return Entwicklungsauftrag(
    regler: regler,
    masken: masken,
    zuschnitt: regler.zuschnitt,
  );
}

/// Die lange Kante von [asset] nach dem gespeicherten [zuschnitt] – so
/// gross wird die Entwicklung aus dem Original höchstens. `null`, wenn die
/// Masse des Originals nicht bekannt sind.
int? vollkanteNachZuschnitt(AssetData asset, Bildzuschnitt zuschnitt) {
  final b = asset.widthPx, h = asset.heightPx;
  if (b == null || h == null || b <= 0 || h <= 0) return null;
  final m = masseNachZuschnitt(zuschnitt, b, h);
  return math.max(m.breite, m.hoehe);
}

/// Ob ein entwickeltes Foto für einen Export mit der langen Kante
/// [zielkante] (`null` = volle Auflösung) aus dem Original gerechnet
/// werden muss (#788).
///
/// Die gespeicherte Fassung reicht, solange der Export nicht grösser wird
/// als sie: bei höchstens [entwicklungSpeicherkante] Punkten, und wenn der
/// Ausschnitt des Originals ([vollkante]) selbst nicht grösser ist. So
/// bleiben „Web – 2048 px“ und „E-Mail – 1024 px“ so schnell wie bisher;
/// nur die volle Auflösung und grössere Kanten rechnen aus dem Original.
bool entwicklungAusOriginalNoetig({int? zielkante, int? vollkante}) {
  if (zielkante != null && zielkante <= entwicklungSpeicherkante) {
    return false;
  }
  if (vollkante != null && vollkante <= entwicklungSpeicherkante) {
    return false;
  }
  return true;
}

/// Die Kante, die `developImage` für einen Export mit [zielkante] bekommt:
/// die Zielkante selbst, ohne sie die lange Kante des unbeschnittenen
/// Originals – `developImage` misst am Ausschnitt und vergrössert nie, das
/// Ergebnis ist dann der ganze Ausschnitt in Originalgrösse. Ohne bekannte
/// Masse so gross, wie die Restaurierung rechnet.
int renderkanteFuer(AssetData asset, {int? zielkante}) {
  if (zielkante != null) return zielkante;
  final kante = math.max(asset.widthPx ?? 0, asset.heightPx ?? 0);
  return kante > 0 ? kante : 16384;
}
