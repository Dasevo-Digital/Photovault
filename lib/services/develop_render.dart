import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:kern/services/bildzuschnitt.dart';
import 'package:path/path.dart' as p;
import 'package:zierbild/entwickeln_rechnung.dart';

import 'native_image_converter.dart';

/// Rendert die Entwickeln-Anpassungen über den Shader in fertige
/// JPEG-Bytes – der maßgebliche Renderpfad überall dort, wo es kein Core
/// Image gibt (siehe docs/plan_linux.md, Phase 3).
///
/// Bis hierher war der Shader nur für die Live-Vorschau da: Man zog am
/// Regler, sah die Wirkung, und beim Speichern übernahm der native Pfad.
/// Unter Linux gibt es den nicht – die Regler wirkten dort auf gar nichts.
/// Dieselbe Rechnung, die schon die Vorschau zeichnet, schreibt hier das
/// Ergebnis.
///
/// **Was dabei gleich bleibt:** Kurve und Farbmischer kommen aus denselben
/// Nachschlagetabellen wie auf macOS (`develop_color.dart`) – nur eben mit
/// der vollen Kantenlänge [colorCubeSize] statt der gröberen der Vorschau.
///
/// Die vier Regler, die Nachbarpixel brauchen – Schärfe, Rauschminderung,
/// Klarheit, Vignette –, folgen als eigene GPU-Stufen hinter dem Shader
/// (siehe develop_nachbarn.dart), mit an Core Image gemessenen Formeln.
/// Bis 3.29 liefen sie hier als Schleife über jedes Pixel auf der CPU, mit
/// eigenen, nicht abgeglichenen Formeln: Die Klarheit nahm denselben
/// Radius von ein, zwei Pixeln wie die Schärfe und war damit nur ein
/// zweites Nachschärfen.
///
/// **Masken** wirken wie unter macOS (compositeMaskLayers) auf das schon
/// entwickelte Bild, eine nach der anderen. Bis 3.29 rechnete jede Maske
/// auf dem Original, und innerhalb der Maske fehlten damit die globalen
/// Regler: Eine Maske, die nur den Kontrast anhebt, nahm dort die
/// Belichtung des ganzen Bildes wieder zurück.
class DevelopRender {
  DevelopRender._();

  /// Ob dieser Weg auf der laufenden Plattform überhaupt gebraucht wird.
  ///
  /// Auf macOS bleibt Core Image maßgeblich: Bei RAW wirken die Regler dort
  /// auf den Rohdaten (beim Demosaicing), was deutlich mehr Spielraum hat
  /// als eine Korrektur am fertigen Bild.
  static bool get istMassgeblich =>
      istMassgeblichFuerTests ?? !Platform.isMacOS;

  /// Erzwingt im Test den Weg einer anderen Plattform: `true` rechnet wie
  /// unter Linux und Windows, `false` wie unter macOS. `null` folgt der
  /// laufenden Plattform.
  @visibleForTesting
  static bool? istMassgeblichFuerTests;

  /// Regler, die dieser Weg nicht umsetzt – unabhängig davon, ob sie
  /// gerade gesetzt sind.
  ///
  /// Alle sichtbaren Regler werden auch in das gespeicherte Ergebnis
  /// gerechnet. Die Konstante bleibt als Diagnosevertrag bestehen.
  static const ohneWirkung = <Entwicklungsregler>[];

  /// Welche davon in [a] tatsächlich gesetzt sind – für einen Hinweis, der
  /// nur dann erscheint, wenn er jemanden betrifft.
  static List<Entwicklungsregler> gesetztOhneWirkung(DevelopAdjustments a) =>
      const [];

  /// Die gewandelten Ausgangsbilder von RAW und HEIC (#658).
  static Basisbilder _basisbilder = Basisbilder(wandle: _wandle);

  /// Austauschbar, damit sich ohne die Werkzeuge prüfen lässt, wie oft
  /// gewandelt wird.
  @visibleForTesting
  static Basisbilder get basisbilder => _basisbilder;
  @visibleForTesting
  static set basisbilder(Basisbilder neu) => _basisbilder = neu;

  /// Gibt die gehaltenen Ausgangsbilder frei – beim Verlassen des
  /// Entwickeln-Bildschirms, für den sie gehalten werden.
  static void vergissBasisbilder() => _basisbilder.leeren();

  /// Bis zu dieser Zielkante ist ein Render eine Vorschau: das gezeigte
  /// Bild (1600), das Vorher-Bild, der Zuschnittdialog. Darüber wird
  /// gespeichert (4096), exportiert oder restauriert, und das
  /// Ausgangsbild kommt verlustfrei (#681).
  static const vorschauHoechstens = 2048;

  /// Die Formatumwandlung für [Basisbilder]. [verlustfrei] fragt zuerst
  /// nach einem PNG; kommt keins, ein JPEG in Qualität 100 statt 90.
  static Future<Uint8List?> _wandle(
    File datei, {
    required int maxDimension,
    required bool objektivkorrektur,
    required bool verlustfrei,
  }) async {
    if (verlustfrei) {
      final png = await NativeImageConverter.verlustfreiesZwischenbild(
        datei,
        maxDimension: maxDimension,
        objektivkorrektur: objektivkorrektur,
      );
      if (png != null) return png;
    }
    return NativeImageConverter.convertToJpegBytes(
      datei,
      maxDimension: maxDimension,
      quality: verlustfrei ? 1.0 : 0.9,
      objektivkorrektur: objektivkorrektur,
    );
  }

  /// Rendert [datei] und gibt JPEG-Bytes zurück, oder `null`, wenn schon
  /// das Bild nicht zu lesen war. HEIC und RAW gehen erst durch die
  /// Formatumwandlung, gerechnet wird im Paket zierbild – dieselbe
  /// Rechnung wie auf dem Telefon.
  ///
  /// Die Umwandlung geschieht je Datei, Objektivschalter und Kante nur
  /// einmal (siehe [Basisbilder]); jede weitere Regleränderung rechnet nur
  /// noch den Shader. Über [vorschauHoechstens] kommt das Ausgangsbild
  /// verlustfrei (#681): Bis 3.89 wurde auch aus einem JPEG in Qualität 90
  /// gespeichert, und starkes Aufhellen zog dessen Blöcke heraus.
  ///
  /// [ausschnittAus]: ein Ausschnitt aus dem Bild, das mit diesem Zuschnitt
  /// und dieser Kante gespeichert würde (#662). Das Ausgangsbild ist dann
  /// dasselbe wie beim Speichern – sonst rechnete die Ansicht in echter
  /// Pixelgrösse aus einem anderen, und jede Verschiebung wandelte neu.
  static Future<Uint8List?> rendere(
    File datei, {
    required DevelopAdjustments adjustments,
    List<MaskAdjustmentLayer> masks = const [],
    int maxDimension = 2048,
    int quality = 90,
    ({Bildzuschnitt zuschnitt, int kante})? ausschnittAus,
  }) async {
    final bezugKante = ausschnittAus?.kante ?? maxDimension;
    final Uint8List? bytes;
    try {
      bytes =
          heicAndRawExtensions.contains(p.extension(datei.path).toLowerCase())
          ? await _basisbilder.hole(
              datei,
              // [maxDimension] gilt dem Ausschnitt (#656); die Umwandlung
              // kennt die Masse noch nicht und lässt genug Punkte übrig.
              maxDimension: quellkanteFuerZuschnitt(
                ausschnittAus?.zuschnitt ?? adjustments.zuschnitt,
                bezugKante,
              ),
              objektivkorrektur: adjustments.lensCorrectionEnabled,
              verlustfrei: bezugKante > vorschauHoechstens,
            )
          : await datei.readAsBytes();
    } catch (e) {
      debugPrint('Entwickeln: Bild nicht lesbar: $e');
      return null;
    }
    if (bytes == null) return null;
    return Entwicklungsrechnung.rendere(
      bytes,
      adjustments: adjustments,
      masks: masks,
      maxDimension: maxDimension,
      quality: quality,
    );
  }

  /// Siehe [Entwicklungsrechnung.zielGroesse].
  @visibleForTesting
  static ui.TargetImageSize zielGroesse({
    required int breite,
    required int hoehe,
    required int maxKante,
  }) => Entwicklungsrechnung.zielGroesse(
    breite: breite,
    hoehe: hoehe,
    maxKante: maxKante,
  );
}

/// Wandelt eine Datei in ein Ausgangsbild – die Formatumwandlung mit den
/// Werkzeugen (siehe `DesktopImageTools.convertToJpeg`).
typedef Bildwandler =
    Future<Uint8List?> Function(
      File datei, {
      required int maxDimension,
      required bool objektivkorrektur,
      required bool verlustfrei,
    });

/// Die neutralen Ausgangsbilder von RAW und HEIC für [DevelopRender] –
/// je Datei, Objektivschalter und Kante einmal gewandelt (#658).
///
/// **Warum.** Unter Linux und Windows ging ein RAW vor jedem Render durch
/// die Formatumwandlung: Kopie, `dcraw_emu` in voller Grösse, TIFF,
/// Verkleinern. Das neutrale Ausgangsbild ist dabei jedes Mal dasselbe;
/// die Regler wirken erst danach im Shader. Jede Regleränderung wartete so
/// auf eine ganze Umwandlung, und zwei schnelle Änderungen starteten zwei
/// davon nebeneinander.
///
/// **Was den Schlüssel bildet.** Die Datei samt Grösse und Änderungszeit
/// (ein ersetztes Original ist ein anderes Bild), die Kante (gespeichert
/// wird grösser als gezeigt), der Objektivschalter (die Korrektur
/// entzerrt schon beim Wandeln) und ob verlustfrei (#681). Eine Umwandlung, die noch läuft, wird
/// geteilt statt ein zweites Mal gestartet.
///
/// **Wie lange.** Für eine Sitzung im Entwickeln-Bildschirm: Vorschau,
/// Vorher-Bild und Speichern brauchen höchstens drei Fassungen, auch
/// nach einem Umschalten der Objektivkorrektur. Mehr hält die Liste
/// nicht, die älteste geht zuerst – sonst sammelten sich beim
/// Neuberechnen aller Entwicklungen die Bilder der ganzen Bibliothek.
/// Gescheiterte Umwandlungen werden nicht festgehalten: Ein fehlendes
/// Werkzeug lässt sich nachinstallieren.
class Basisbilder {
  Basisbilder({required this.wandle, this.plaetze = 3});

  final Bildwandler wandle;
  final int plaetze;

  /// In der Reihenfolge der letzten Verwendung, die älteste zuerst.
  final _bilder = <String, Future<Uint8List?>>{};

  /// Wie viele Ausgangsbilder gerade gehalten werden.
  int get anzahl => _bilder.length;

  /// Das Ausgangsbild von [datei] – gewandelt nur, wenn es noch nicht da
  /// ist oder gerade entsteht.
  Future<Uint8List?> hole(
    File datei, {
    required int maxDimension,
    required bool objektivkorrektur,
    bool verlustfrei = false,
  }) async {
    final stand = await datei.stat();
    final schluessel = [
      datei.absolute.path,
      stand.size,
      stand.modified.microsecondsSinceEpoch,
      maxDimension,
      objektivkorrektur,
      verlustfrei,
    ].join('|');
    // Zwischen dem Nachsehen und dem Eintragen liegt kein `await`: Ein
    // zweiter Aufruf findet die laufende Umwandlung schon vor.
    final vorhanden = _bilder.remove(schluessel);
    if (vorhanden != null) {
      _bilder[schluessel] = vorhanden;
      return vorhanden;
    }
    final neu = wandle(
      datei,
      maxDimension: maxDimension,
      objektivkorrektur: objektivkorrektur,
      verlustfrei: verlustfrei,
    );
    _bilder[schluessel] = neu;
    while (_bilder.length > plaetze) {
      _bilder.remove(_bilder.keys.first);
    }
    try {
      final bytes = await neu;
      if (bytes == null) _vergiss(schluessel, neu);
      return bytes;
    } catch (_) {
      _vergiss(schluessel, neu);
      rethrow;
    }
  }

  /// Nimmt [bild] heraus, solange unter [schluessel] noch genau dieses
  /// liegt – nicht ein neueres, das inzwischen an seine Stelle trat.
  void _vergiss(String schluessel, Future<Uint8List?> bild) {
    if (identical(_bilder[schluessel], bild)) _bilder.remove(schluessel);
  }

  /// Gibt alle gehaltenen Ausgangsbilder frei.
  void leeren() => _bilder.clear();
}

/// Die Regler des Entwickeln-Bedienfelds, soweit sie hier eine Rolle
/// spielen.
///
/// Eine Aufzählung statt fertiger Namen: Dieser Dienst kennt keine
/// Oberflächensprache – dasselbe Muster wie `Analysestufe` und
/// `Startabweisung`.
enum Entwicklungsregler {
  schaerfe,
  rauschunterdrueckung,
  klarheit,
  vignettierung,
}
