import 'dart:typed_data';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

export 'package:kern/services/bildwerkzeuge.dart'
    show VideoThumbnailResult, heicAndRawExtensions;

import 'package:kern/services/bildwerkzeuge.dart';
import 'package:kern/services/bildzuschnitt.dart';
import 'package:kern/services/dateikennung.dart';
import 'bilddekodierung.dart' show verkleinertesJpeg;
import 'package:kern/services/entwicklungswerte.dart';
import 'develop_render.dart';
import 'objektivprofile.dart';
import 'tiff16_export.dart' show Bild16;
import 'package:kern/services/exif_camera.dart';
import 'package:kern/services/objektivkorrektur.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:kern/services/textstellen.dart';
import 'package:kern/services/raw_identify_parser.dart';
import 'package:kern/services/raw_formats.dart';
import 'package:kern/services/videobearbeitung.dart';
import 'videobearbeiter.dart';

// Die Reglerwerte liegen im Kern, damit die Handy-App dieselben benutzt.
export 'package:kern/services/entwicklungswerte.dart';
export 'package:kern/services/videobearbeitung.dart';

/// Was sich für ein Foto an Tiefendaten holen lässt.
///
/// Ein eigener Typ statt eines `bool` – aus demselben Grund wie bei
/// [Objektivkorrekturstand]: „dieses Foto hat keine Tiefenkarte" und
/// „dieses Foto hat eine, aber wir kommen hier nicht heran" sind für den
/// Nutzer zwei verschiedene Nachrichten. Ein `bool` könnte nur die erste
/// erzählen, und die wäre dann falsch.
///
/// Der Satz dazu entsteht erst im Bildschirm, nicht hier – dieselbe Regel
/// wie bei [Objektivkorrekturstand] und `RestaurierungsGrund`.
enum Tiefenmaskenstand {
  /// Die Datei bringt keine Tiefenkarte mit. Der Normalfall: Nur
  /// Porträtaufnahmen neuerer iPhones tragen eine.
  keineTiefendaten,

  /// Vorhanden und ausgewertet – die Maske liegt bereit.
  verfuegbar,

  /// Die Datei könnte eine tragen, aber der installierte Bildwerkzeugweg
  /// kann sie nicht lesen. Das ist etwa bei einer alten libheif-Fassung
  /// ohne `--with-aux` möglich.
  nichtAufDieserPlattform,

  /// Tiefenkarte vorhanden, Auswertung gescheitert – etwa weil alle Werte
  /// gleich sind und sich nichts normieren lässt.
  nichtLesbar,
}

/// Das Ergebnis einer Tiefenabfrage: der Zustand und, wenn es etwas gibt,
/// die fertige Maske als PNG.
typedef Tiefenmaske = ({Tiefenmaskenstand stand, Uint8List? png});

/// Wrapper um einen MethodChannel zur nativen macOS-Bildkonvertierung via
/// ImageIO (siehe native/macos_image_convert/ImageConverter.swift). Deckt
/// Formate ab, die Flutter selbst nicht anzeigen kann: HEIC/HEIF (Apples
/// Standardformat für iPhone-Fotos) und die meisten RAW-Formate wie DNG.
/// Was die Objektivkorrektur für eine konkrete Datei leisten kann.
///
/// Ein eigener Typ statt eines `bool`, weil „hier gibt es nichts zu
/// korrigieren" und „hier ginge etwas, aber wir können es nicht" für den
/// Nutzer zwei verschiedene Nachrichten sind. Der Satz dazu entsteht erst
/// im Bildschirm – dieselbe Regel wie bei `RestaurierungsGrund` und
/// `ModellDownloadFehler`.
enum Objektivkorrekturstand {
  /// Kein RAW – die Kamera hat bereits korrigiert.
  keinRaw,

  /// Apples Kamera-/Objektivdatenbank kennt die Kombination.
  verfuegbar,

  /// Gültiges RAW, aber keine Profile. Bei Apples ProRAW ist das richtig
  /// so: Die Korrektur steckt schon in der Datei.
  nichtInDatenbank,

  /// Die RAW-Daten lassen sich gar nicht öffnen. Dann greift auch der Rest
  /// der RAW-Entwicklung nicht.
  nichtLesbar,

  /// Linux, Windows: Die Kamera hat ihre Korrekturdaten in die Datei
  /// geschrieben (Sony), danach wird entzerrt – siehe objektivkorrektur.dart.
  ausDerDatei,

  /// Kein nativer Kanal (Linux, Windows) oder die Abfrage schlug fehl.
  unbekannt,
}

class NativeImageConverter {
  static const _channel = MethodChannel('photo_vault/image_convert');

  static bool? _supported;

  /// Nur für Tests (#690): `true` nimmt den nativen Kanal auf jedem System
  /// als vorhanden, ohne Plattformschalter und ohne den Zwischenstand in
  /// [_supported]. Ein Prüfstand, der den Kanal nachbildet, bekam unter
  /// Linux sonst nie ein Bild: [isSupported] sagte dort sofort `false`,
  /// ohne ihn zu fragen.
  @visibleForTesting
  static bool? kanalFuerTests;

  /// Prüft (und cached), ob der native macOS-Kanal verfügbar ist (Swift-Datei
  /// muss dafür manuell ins Xcode-Projekt eingebunden sein, siehe README).
  ///
  /// Unter Linux und Windows gibt es diesen Kanal nicht – dort übernimmt
  /// [DesktopImageTools] über Kommandozeilenwerkzeuge, siehe
  /// [_ueberWerkzeuge].
  static Future<bool> isSupported() async {
    if (kanalFuerTests case final vorgabe?) return vorgabe;
    if (_supported != null) return _supported!;
    if (!Platform.isMacOS) {
      _supported = false;
      return false;
    }
    try {
      await _channel.invokeMethod('ping');
      _supported = true;
    } catch (_) {
      _supported = false;
    }
    return _supported!;
  }

  /// Ob auf dieser Plattform der Werkzeug-Weg gilt statt des nativen
  /// Kanals.
  ///
  /// Bewusst als Verneinung von macOS geschrieben und nicht als Aufzählung
  /// von Linux und Windows: Der native Kanal ist die Ausnahme, nicht die
  /// Regel. Stünde hier eine Aufzählung, hätte jede weitere Plattform
  /// stillschweigend gar keine Bildumwandlung – so wie Windows es bis
  /// hierher hatte.
  ///
  /// Mit [kanalFuerTests] gilt auf jedem System der Kanal, wie am Mac. Bis
  /// #795 galt der Haken nur in [isSupported]: Unter Linux gingen
  /// [convertToJpegBytes] und die Entwicklung trotzdem über die Werkzeuge,
  /// und sechs Export-Tests, die den Kanal nachbilden, sahen dort keinen
  /// Aufruf.
  static bool get _ueberWerkzeuge =>
      kanalFuerTests == null && !Platform.isMacOS;

  /// Welche Fähigkeiten hier verfügbar sind – für Diagnose und um in der
  /// UI ehrlich anzuzeigen, was fehlt. Leere Map = alles über den nativen
  /// Kanal (macOS).
  static Future<Map<String, bool>> verfuegbareWerkzeuge() async =>
      _ueberWerkzeuge
      ? await DesktopImageTools.pruefeWerkzeuge()
      : const <String, bool>{};

  /// Ob die Bildumwandlung hier arbeiten kann – und was ihr gegebenenfalls
  /// fehlt.
  ///
  /// Der Werkzeuge-Bildschirm fragte dafür bisher [isSupported], und das
  /// liefert ausserhalb von macOS grundsätzlich `false`. Unter Linux stand
  /// dort deshalb „inaktiv", während HEIC, RAW und Video nachweislich
  /// funktionierten – eine falsche Auskunft, und noch dazu mit dem Rat,
  /// eine Swift-Datei ins Xcode-Projekt einzubinden. Unter Windows gilt
  /// seit der Werkzeugschicht dasselbe.
  static Future<({bool bereit, List<String> fehlende})>
  bildwerkzeugstand() async {
    if (_ueberWerkzeuge) {
      final vorhanden = await DesktopImageTools.pruefeWerkzeuge();
      final fehlende = [
        for (final e in vorhanden.entries)
          if (!e.value) e.key,
      ]..sort();
      return (bereit: fehlende.isEmpty, fehlende: fehlende);
    }
    return (bereit: await isSupported(), fehlende: const <String>[]);
  }

  /// Was die Objektivkorrektur für eine bestimmte Datei leisten kann.
  ///
  /// Gemessen an der echten Bibliothek war die bisherige Auskunft („nur
  /// wirksam für RAW-Fotos, deren Kamera unterstützt wird") für die meisten
  /// Fotos irreführend: Von vier Kameras mit RAW-Dateien kannte Apples
  /// Datenbank genau eine. Bei Apples ProRAW-DNGs ist das kein Mangel – die
  /// Korrektur steckt bereits in der Datei –, bei einer nicht lesbaren
  /// RAW-Datei dagegen schon.
  static Future<Objektivkorrekturstand> lensCorrectionStatus(File file) async {
    if (_ueberWerkzeuge) return _objektivkorrekturOhneKanal(file);
    if (!await isSupported()) return Objektivkorrekturstand.unbekannt;
    try {
      final antwort = await _channel.invokeMethod<String>(
        'lensCorrectionStatus',
        {'path': file.path},
      );
      return switch (antwort) {
        'keinRaw' => Objektivkorrekturstand.keinRaw,
        'verfuegbar' => Objektivkorrekturstand.verfuegbar,
        'nichtInDatenbank' => Objektivkorrekturstand.nichtInDatenbank,
        'nichtLesbar' => Objektivkorrekturstand.nichtLesbar,
        _ => Objektivkorrekturstand.unbekannt,
      };
    } on PlatformException {
      return Objektivkorrekturstand.unbekannt;
    } on MissingPluginException {
      return Objektivkorrekturstand.unbekannt;
    }
  }

  /// Der Stand unter Linux und Windows: Korrigiert wird nur nach den Daten,
  /// die Sony-Kameras in die Datei schreiben (objektivkorrektur.dart).
  /// Eine Objektivdatenbank gibt es dort nicht.
  @visibleForTesting
  static Future<Objektivkorrekturstand> objektivkorrekturOhneKanal(File file) =>
      _objektivkorrekturOhneKanal(file);

  static Future<Objektivkorrekturstand> _objektivkorrekturOhneKanal(
    File file,
  ) async {
    final endung = p.extension(file.path).toLowerCase();
    if (!rawImageExtensions.contains(endung)) {
      return Objektivkorrekturstand.keinRaw;
    }
    if (endung == '.arw' && await compute(_traegtSonyKorrektur, file.path)) {
      return Objektivkorrekturstand.ausDerDatei;
    }
    return Objektivkorrekturstand.nichtInDatenbank;
  }

  /// Welche Endungen überhaupt eine Tiefenkarte tragen können.
  ///
  /// Gebraucht, um unter Linux und Windows den richtigen Satz zu sagen:
  /// Dort lässt sich nicht nachsehen, ob eine Datei eine Tiefenkarte hat,
  /// also wird nach dem Format entschieden. Bei einem JPEG wäre der
  /// Hinweis „hier ginge etwas, nur nicht auf dieser Plattform" schlicht
  /// falsch – Tiefendaten kommen aus dem HEIC-Container der
  /// iPhone-Porträtaufnahme.
  static const tiefenFaehigeEndungen = {'.heic', '.heif'};

  /// Die Tiefenkarte eines Fotos als Maske.
  ///
  /// macOS liest über ImageIO, Linux und Windows über die mitgelieferte
  /// libheif-Werkzeugschicht. Beide Wege ergeben dieselbe Grauwertmaske.
  ///
  /// Das Ergebnis ist ein Graustufen-PNG, wie es `DevelopMasks` ohnehin
  /// erwartet – hell ist nah. Es entsteht also keine neue Maskenart, nur
  /// eine neue Quelle für dieselbe.
  static Future<Tiefenmaske> tiefenmaske(File file) async {
    final endung = p.extension(file.path).toLowerCase();
    if (_ueberWerkzeuge) {
      final png = await DesktopImageTools.tiefenmaske(file);
      return (
        stand: png != null
            ? Tiefenmaskenstand.verfuegbar
            : (tiefenFaehigeEndungen.contains(endung)
                  ? Tiefenmaskenstand.nichtAufDieserPlattform
                  : Tiefenmaskenstand.keineTiefendaten),
        png: png,
      );
    }
    if (!await isSupported()) {
      return (stand: Tiefenmaskenstand.keineTiefendaten, png: null);
    }
    try {
      final antwort = await _channel.invokeMapMethod<String, dynamic>(
        'depthMask',
        {'path': file.path},
      );
      final stand = switch (antwort?['stand']) {
        'verfuegbar' => Tiefenmaskenstand.verfuegbar,
        'keineTiefendaten' => Tiefenmaskenstand.keineTiefendaten,
        _ => Tiefenmaskenstand.nichtLesbar,
      };
      // Ohne Bild ist „verfuegbar" gelogen – dann lieber „nicht lesbar".
      final png = antwort?['png'] as Uint8List?;
      if (stand == Tiefenmaskenstand.verfuegbar && png == null) {
        return (stand: Tiefenmaskenstand.nichtLesbar, png: null);
      }
      return (stand: stand, png: png);
    } on PlatformException {
      return (stand: Tiefenmaskenstand.nichtLesbar, png: null);
    } on MissingPluginException {
      return (stand: Tiefenmaskenstand.keineTiefendaten, png: null);
    }
  }

  /// Aufnahmewerte samt Aufnahmezeitpunkt über den nativen Weg.
  ///
  /// Der Rückfall für Dateien, aus denen `package:exif` nichts
  /// herausbekommt. Konkret: CR3, Canons neueres RAW-Format. Es ist ein
  /// ISO-BMFF-Container wie MP4, kein TIFF – `package:exif` liest dort
  /// NULL Tags, gemessen an echten Dateien. Die Folge war nicht nur eine
  /// leere Info-Ansicht: Auch das Aufnahmedatum fehlte und fiel auf den
  /// Zeitstempel der Datei zurück, was 56 % einer Beispielbibliothek in
  /// den falschen Monat einsortierte.
  ///
  /// macOS liest über ImageIO, Linux und Windows über `raw-identify`.
  /// Beide wurden an derselben Datei gegeneinander gehalten und liefern
  /// dieselben Werte – bis auf die Belichtungskorrektur, die
  /// `raw-identify` nicht ausgibt.
  static Future<Aufnahmedaten> readCameraMetadata(File file) async {
    if (_ueberWerkzeuge) return DesktopImageTools.leseAufnahmedaten(file);
    if (!await isSupported()) return Aufnahmedaten.leer;
    try {
      final antwort = await _channel.invokeMapMethod<String, dynamic>(
        'cameraMetadata',
        {'path': file.path},
      );
      if (antwort == null) return Aufnahmedaten.leer;
      return _ausImageIo(antwort);
    } on PlatformException {
      return Aufnahmedaten.leer;
    } on MissingPluginException {
      return Aufnahmedaten.leer;
    }
  }

  static Aufnahmedaten _ausImageIo(Map<String, dynamic> m) {
    String? text(String k) {
      final v = m[k];
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty ? null : t;
    }

    double? zahl(String k) => (m[k] as num?)?.toDouble();

    final kb = zahl('FocalLenIn35mmFilm');
    return Aufnahmedaten(
      CameraInfo(
        make: text('Make'),
        model: text('Model'),
        lensModel: text('LensModel'),
        focalLengthMm: zahl('FocalLength'),
        fNumber: zahl('FNumber'),
        iso: zahl('ISO')?.round(),
        exposureTimeSeconds: zahl('ExposureTime'),
        exposureBiasEv: zahl('ExposureBiasValue'),
        // 0 heisst hier „nicht überliefert", nicht „0 mm".
        focalLength35mm: (kb == null || kb == 0) ? null : kb,
      ),
      exifDatumAusText(text('DateTimeOriginal')),
    );
  }

  /// Ob diese Plattform den eigenen Standort ermitteln kann.
  ///
  /// macOS über CoreLocation, Windows über `Windows.Devices.Geolocation`
  /// (im Hilfsprogramm `pv_standort`, siehe [DesktopImageTools.standort]).
  ///
  /// **Linux fehlt mit Absicht.** GeoClue wäre da und ist sogar schon auf
  /// beacondb umgestellt, den Nachfolger der abgeschalteten
  /// Mozilla-Datenbank. Nur kannte beacondb am 25.08.2026 im Test keinen
  /// einzigen der 13 Zugangspunkte in der Umgebung – HTTP 404. Übrig
  /// bliebe der IP-Rückfall, und der lag 271 km daneben bei behaupteten
  /// 25 km. Ein Knopf, der zuverlässig die falsche Stadt zeigt, ist
  /// schlechter als keiner. Siehe docs/ortung.md.
  static bool get standortMoeglich => Platform.isMacOS || Platform.isWindows;

  /// Der aktuelle Standort, einmalig abgefragt.
  ///
  /// `null` heisst „nicht zu ermitteln" – kein Recht erteilt, keine
  /// Ortung verfügbar oder die Abfrage lief in ihre Zeitgrenze. Der
  /// Aufrufer sagt das dem Nutzer, statt es zu verschlucken.
  static Future<({double breite, double laenge, double genauigkeit})?>
  aktuellerStandort() async {
    if (!standortMoeglich) return null;
    if (Platform.isWindows) {
      final ort = await DesktopImageTools.standort();
      if (ort == null) return null;
      return (
        breite: ort.breite,
        laenge: ort.laenge,
        genauigkeit: ort.genauigkeit,
      );
    }
    if (!await isSupported()) return null;
    try {
      final antwort = await _channel.invokeMapMethod<String, dynamic>(
        'currentLocation',
      );
      if (antwort == null) return null;
      final breite = (antwort['breite'] as num?)?.toDouble();
      final laenge = (antwort['laenge'] as num?)?.toDouble();
      if (breite == null || laenge == null) return null;
      return (
        breite: breite,
        laenge: laenge,
        genauigkeit: (antwort['genauigkeit'] as num?)?.toDouble() ?? -1,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Grenze, die keine ist – grösser als jeder existierende Bildsensor.
  ///
  /// Beide nativen Wege verkleinern nur (`downscale` gibt das Bild
  /// unverändert zurück, wenn es ohnehin kleiner ist; der RAW-Weg deckelt
  /// `scaleFactor` auf 1). Ein hinreichend grosser Wert heisst dort also
  /// tatsächlich „nicht begrenzen", statt das Bild aufzublasen. Der Wert
  /// steht hier, damit die Aufrufer schlicht `null` übergeben können.
  static const _ohneBegrenzung = 1 << 20;

  /// Konvertiert eine Bilddatei (z.B. HEIC oder DNG) zu JPEG-Bytes, skaliert
  /// auf maximal [maxDimension] Pixel an der längeren Seite; `null` rendert
  /// in voller Auflösung. Gibt `null` zurück, falls die native Anbindung
  /// fehlt oder die Datei nicht dekodiert werden konnte.
  static Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) async {
    final grenze = maxDimension ?? _ohneBegrenzung;
    if (_ueberWerkzeuge) {
      return DesktopImageTools.convertToJpeg(
        file,
        maxDimension: grenze,
        quality: (quality * 100).round(),
        objektivkorrektur: objektivkorrektur,
      );
    }
    if (!await isSupported()) return null;
    try {
      final result = await _channel.invokeMethod<Uint8List>('convertToJpeg', {
        'path': file.path,
        'maxDimension': grenze,
        'quality': quality,
      });
      return result;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Ob [convertToJpegMitGainMap] hier etwas liefern kann (#669): Core
  /// Image schreibt eine Gain Map erst ab macOS 15. Unter Linux und
  /// Windows nie.
  static Future<bool> kannGainMapSchreiben() async {
    if (!await _gainMapKanal()) return false;
    try {
      return await _channel.invokeMethod<bool>('canWriteGainMap') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Nur der native Kanal schreibt eine Gain Map; [kanalFuerTests] nimmt
  /// ihn auch hier auf jedem System als vorhanden.
  static Future<bool> _gainMapKanal() async =>
      !_ueberWerkzeuge && await isSupported();

  /// Wie [convertToJpegBytes], aber die HDR-Fassung geht als Gain Map mit
  /// (#669). Das JPEG trägt keine Angaben aus der Quelle, auch keine
  /// Ausrichtung: Es ist schon gedreht. `null`, wenn [file] keine Gain Map
  /// trägt, das System keine schreiben kann oder etwas scheitert.
  static Future<Uint8List?> convertToJpegMitGainMap(
    File file, {
    int? maxDimension,
    double quality = 0.9,
  }) async {
    if (!await _gainMapKanal()) return null;
    try {
      return await _channel
          .invokeMethod<Uint8List>('convertToJpegWithGainMap', {
            'path': file.path,
            'maxDimension': maxDimension ?? _ohneBegrenzung,
            'quality': quality,
          });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Wie [convertToJpegBytes], aber verlustfrei als PNG – nur über die
  /// Werkzeuge unter Linux und Windows, siehe
  /// [DesktopImageTools.verlustfreiesZwischenbild] (#681). Unter macOS
  /// `null`: Dort rechnet Core Image aus dem Original.
  static Future<Uint8List?> verlustfreiesZwischenbild(
    File file, {
    int maxDimension = 2048,
    bool objektivkorrektur = true,
  }) async {
    if (!_ueberWerkzeuge) return null;
    return DesktopImageTools.verlustfreiesZwischenbild(
      file,
      maxDimension: maxDimension,
      objektivkorrektur: objektivkorrektur,
    );
  }

  /// Rendert eine Bilddatei mit nicht-destruktiven Entwicklungs-Anpassungen
  /// (siehe DevelopScreen) zu JPEG-Bytes. Für RAW-Dateien über
  /// CIRAWFilter-Eigenschaften, für alle anderen Formate über eine
  /// äquivalente CIFilter-Kette – beides in [ImageConverter.swift]s
  /// `developImage`. [masks] (siehe MaskEditor/DevelopMasks) werden NACH
  /// [adjustments] der Reihe nach übereinandergelegt, jede wirksam nur
  /// innerhalb ihrer eigenen Alphamaske. Gibt `null` zurück, falls die
  /// native Anbindung fehlt oder die Datei nicht gerendert werden konnte.
  ///
  /// Zuschnitt und Drehung ([DevelopAdjustments.zuschnitt]) rechnet der
  /// Renderer selbst, und [maxDimension] ist die lange Kante des
  /// zugeschnittenen Ergebnisses (#656). Bis 3.87 schnitt hier ein zweiter
  /// Schritt das fertige JPEG der Core-Image-Seite: Ein halber Ausschnitt
  /// kam mit der halben Zielkante heraus, und über 40 MP scheiterte das
  /// Entrauschen.
  ///
  /// [ausschnittAus]: Der Render ist ein Ausschnitt aus dem Bild, das mit
  /// diesem Zuschnitt und dieser Kante gespeichert würde – die Ansicht in
  /// echter Pixelgrösse (#662). Core Image braucht das nicht, es rechnet
  /// ohnehin aus dem Original; der Weg über den Shader wandelt RAW und
  /// HEIC dann so wie beim Speichern.
  static Future<Uint8List?> developImage(
    File file, {
    required DevelopAdjustments adjustments,
    List<MaskAdjustmentLayer> masks = const [],
    int maxDimension = 2048,
    double quality = 0.9,
    ({Bildzuschnitt zuschnitt, int kante})? ausschnittAus,
  }) async {
    // Das Lensfun-Profil der Aufnahme (#792) – hier, weil jeder Render
    // hier vorbeikommt, auf jedem System.
    adjustments = await Objektivprofile.haengeAn(file, adjustments);
    // Ausserhalb von macOS gibt es kein Core Image. Dort rechnet derselbe
    // Shader, der auch die Live-Vorschau zeichnet – siehe DevelopRender.
    // Vorher war das der einzige Regler-Satz der App, der auf manchen
    // Plattformen schlicht wirkungslos blieb.
    if (DevelopRender.istMassgeblich) {
      return DevelopRender.rendere(
        file,
        adjustments: adjustments,
        masks: masks,
        maxDimension: maxDimension,
        quality: (quality * 100).round().clamp(1, 100),
        ausschnittAus: ausschnittAus,
      );
    }
    if (!await isSupported()) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('developImage', {
        'path': file.path,
        'maxDimension': maxDimension,
        'quality': quality,
        ...adjustments.toChannelMap(),
        'masks': masks.map((m) => m.toChannelMap()).toList(),
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// [developImage] mit 16 Bit je Kanal, für das 16-Bit-TIFF mit
  /// Entwicklung (#788) – dieselben Regler, Masken und derselbe Zuschnitt,
  /// nur ohne die Rundung auf 8 Bit.
  ///
  /// Nur über Core Image: Der Shader unter Linux und Windows rechnet mit
  /// 8 Bit (#681), dort `null`. [ausgabeprofil] ist das ICC-Profil, in dem
  /// die Werte stehen sollen; mit [srgb] statt dessen sRGB, ohne beides
  /// Display P3 wie beim JPEG.
  static Future<Bild16?> developImage16(
    File file, {
    required DevelopAdjustments adjustments,
    List<MaskAdjustmentLayer> masks = const [],
    required int maxDimension,
    Uint8List? ausgabeprofil,
    bool srgb = false,
  }) async {
    if (DevelopRender.istMassgeblich) return null;
    if (!await isSupported()) return null;
    adjustments = await Objektivprofile.haengeAn(file, adjustments);
    try {
      final antwort = await _channel.invokeMethod<Uint8List>('developImage', {
        'path': file.path,
        'maxDimension': maxDimension,
        'quality': 1.0,
        ...adjustments.toChannelMap(),
        'masks': masks.map((m) => m.toChannelMap()).toList(),
        'sechzehnBit': true,
        'ausgabeprofil': ?ausgabeprofil,
        if (srgb) 'ausgabeSrgb': true,
      });
      return antwort == null ? null : Bild16.aus(antwort);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Extrahiert einen Frame aus einer Videodatei (über AVFoundation) als
  /// JPEG-Thumbnail, inklusive der Videolänge. Gibt `null` zurück, falls die
  /// native Anbindung fehlt oder das Video nicht gelesen werden konnte.
  ///
  /// [anteil] ist die Stelle in der Laufzeit, 0 bis 1. Ohne Angabe wird
  /// wie bisher kurz nach dem Start gegriffen; mit Angabe entstehen die
  /// weiteren Standbilder eines laengeren Videos (siehe
  /// `services/videostandbilder.dart`).
  ///
  /// [hoheQualitaet] für ein Standbild, das als eigenes Foto gesichert
  /// wird: stärker komprimiert reicht nur für Vorschauen.
  static Future<VideoThumbnailResult?> generateVideoThumbnail(
    File file, {
    int maxDimension = 800,
    double? anteil,
    bool hoheQualitaet = false,
  }) async {
    if (_ueberWerkzeuge) {
      final r = await DesktopImageTools.videoThumbnail(
        file,
        maxDimension: maxDimension,
        anteil: anteil,
        hoheQualitaet: hoheQualitaet,
      );
      return r == null ? null : VideoThumbnailResult(r.jpeg, r.dauerSekunden);
    }
    if (!await isSupported()) return null;
    try {
      final result = await _channel
          .invokeMethod<Map<Object?, Object?>>('videoThumbnail', {
            'path': file.path,
            'maxDimension': maxDimension,
            'anteil': ?anteil,
            if (hoheQualitaet) 'hoheQualitaet': true,
          });
      if (result == null) return null;
      final jpeg = result['jpeg'] as Uint8List?;
      if (jpeg == null) return null;
      final duration = (result['durationSeconds'] as num?)?.toDouble();
      return VideoThumbnailResult(
        jpeg,
        (duration != null && duration > 0) ? duration : null,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// [anzahl] Bilder gleichmässig über die ganze Länge von [file], als
  /// JPEG mit höchstens [maxKante] Punkten an der langen Seite – für die
  /// Live-Effekte (#542). `null`, wenn sich das Video nicht lesen lässt.
  ///
  /// Unter macOS je Bild über [generateVideoThumbnail] mit Anteil: Dort
  /// greift AVFoundation genau das Bild an der Stelle, nicht das nächste
  /// Schlüsselbild. Sonst in einem Durchgang über ffmpeg
  /// ([DesktopImageTools.videobilder]).
  static Future<List<Uint8List>?> videobilder(
    File file, {
    required int anzahl,
    int maxKante = 1920,
  }) async {
    if (anzahl < 1) return null;
    if (_ueberWerkzeuge) {
      return DesktopImageTools.videobilder(
        file,
        anzahl: anzahl,
        maxKante: maxKante,
      );
    }
    final bilder = <Uint8List>[];
    for (var i = 0; i < anzahl; i++) {
      final r = await generateVideoThumbnail(
        file,
        maxDimension: maxKante,
        anteil: (i + 0.5) / anzahl,
        hoheQualitaet: true,
      );
      if (r == null) return null;
      bilder.add(r.jpegBytes);
    }
    return bilder;
  }

  /// Die Tonspur eines Videos als 16-kHz-Mono-PCM (16 Bit) für die
  /// Spracherkennung – unter macOS über AVFoundation, sonst über ffmpeg.
  ///
  /// `null`, wenn es keine Tonspur gibt oder sie sich nicht lesen lässt;
  /// eine leere Liste, wenn sie leer ist. [hoechstensSekunden] begrenzt
  /// die Länge.
  static Future<Int16List?> videoTon(
    File file, {
    int hoechstensSekunden = 0,
  }) async {
    final Uint8List? roh;
    if (_ueberWerkzeuge) {
      roh = await DesktopImageTools.videoTon(
        file,
        hoechstensSekunden: hoechstensSekunden,
      );
    } else {
      if (!await isSupported()) return null;
      try {
        roh = await _channel.invokeMethod<Uint8List>('videoTon', {
          'path': file.path,
          'hoechstensSekunden': hoechstensSekunden,
        });
      } on PlatformException {
        return null;
      } on MissingPluginException {
        return null;
      }
    }
    return roh == null ? null : pcmAusBytes(roh);
  }

  /// Erkennt Text in einer Bilddatei über Apples Vision-Framework (rein
  /// on-device, siehe `ImageConverter.swift`s `recognizeText`). Gibt bei
  /// keinem gefundenen Text eine leere Liste zurück, `null` nur, wenn die
  /// native Anbindung fehlt oder die Erkennung selbst fehlgeschlagen ist.
  ///
  /// Der Unterschied zwischen „leer" und `null` trägt: Ein Foto ohne Text ist
  /// fertig bearbeitet, ein fehlgeschlagener Aufruf muss erneut dran (siehe
  /// `LibraryState.backfillOcrText`).
  static Future<List<Textstelle>?> recognizeText(File file) async {
    if (!await isSupported()) return null;
    try {
      final roh = await _channel.invokeMapMethod<String, Object?>(
        'recognizeText',
        {'path': file.path},
      );
      if (roh == null) return null;
      final stellen = roh['stellen'];
      if (stellen is! List) return const [];
      return textstellenAusJson(jsonEncode(stellen));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Schneidet ein Video nicht-destruktiv auf [startSeconds, endSeconds] zu
  /// (über AVAssetExportSession, siehe `ImageConverter.swift`s `trimVideo`)
  /// und schreibt das Ergebnis nach [outputPath]. Gibt `true` bei Erfolg
  /// zurück, `false` falls die native Anbindung fehlt oder der Export
  /// fehlgeschlagen ist – der Export selbst kann je nach Videolänge einige
  /// Sekunden dauern, es gibt bewusst keine Fortschrittsanzeige (MVP).
  static Future<bool> trimVideo(
    File file, {
    required double startSeconds,
    required double endSeconds,
    required String outputPath,
  }) async {
    if (_ueberWerkzeuge) {
      return DesktopImageTools.trimVideo(
        file,
        startSekunden: startSeconds,
        endSekunden: endSeconds,
        zielPfad: outputPath,
      );
    }
    if (!await isSupported()) return false;
    try {
      final success = await _channel.invokeMethod<bool>('trimVideo', {
        'path': file.path,
        'outputPath': outputPath,
        'startSeconds': startSeconds,
        'endSeconds': endSeconds,
      });
      return success ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Videos über Start und Ende hinaus bearbeiten (#542) – siehe
/// [Videobearbeitung]. Eine eigene Klasse neben [NativeImageConverter],
/// damit Tests den Weg ersetzen können (siehe [videobearbeitungErsatz]).
abstract final class Videobearbeiten {
  /// Was sich hier an einem Video bearbeiten lässt: unter macOS das, was
  /// AVFoundation kann, sonst das, was das mitgelieferte ffmpeg kann.
  static Future<Videomoeglichkeiten> moeglichkeiten() async {
    final ersatz = videomoeglichkeitenErsatz;
    if (ersatz != null) return ersatz;
    if (!Platform.isMacOS) return ffmpegMoeglichkeiten();
    return await NativeImageConverter.isSupported()
        ? Videomoeglichkeiten.avFoundation
        : Videomoeglichkeiten.keine;
  }

  /// Rechnet [quelle] von [start] bis [ende] mit [bearbeitung] nach
  /// [zielPfad]. Ohne Bearbeitung bleibt es beim Schnitt, wie er war (unter
  /// Linux und Windows verlustfrei, ohne neu zu kodieren).
  static Future<bool> rechne(
    File quelle, {
    required double start,
    required double ende,
    required Videobearbeitung bearbeitung,
    required String zielPfad,
  }) async {
    final ersatz = videobearbeitungErsatz;
    if (ersatz != null) {
      return ersatz(quelle, start, ende, bearbeitung, zielPfad);
    }
    if (bearbeitung.istNeutral) {
      return NativeImageConverter.trimVideo(
        quelle,
        startSeconds: start,
        endSeconds: ende,
        outputPath: zielPfad,
      );
    }
    if (!Platform.isMacOS) {
      return bearbeiteVideoMitFfmpeg(
        quelle,
        start: start,
        ende: ende,
        b: bearbeitung,
        zielPfad: zielPfad,
      );
    }
    if (!await NativeImageConverter.isSupported()) return false;
    try {
      final a = bearbeitung.ausschnitt;
      return await NativeImageConverter._channel.invokeMethod<bool>(
            'bearbeiteVideo',
            {
              'path': quelle.path,
              'outputPath': zielPfad,
              'startSeconds': start,
              'endSeconds': ende,
              'drehung': bearbeitung.drehung % 4,
              'stumm': bearbeitung.stumm,
              'tempo': bearbeitung.tempo,
              if (a != null && !a.istGanz)
                'ausschnitt': [a.links, a.oben, a.breite, a.hoehe],
              if (bearbeitung.hatZeitlupe)
                'zeitlupe': bearbeitung.zeitlupe!.alsListe,
            },
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Für Tests: ersetzt [Videobearbeiten.moeglichkeiten].
@visibleForTesting
Videomoeglichkeiten? videomoeglichkeitenErsatz;

/// Für Tests: ersetzt das Rechnen in [Videobearbeiten.rechne].
@visibleForTesting
Future<bool> Function(
  File quelle,
  double start,
  double ende,
  Videobearbeitung bearbeitung,
  String zielPfad,
)?
videobearbeitungErsatz;

/// Der Weg der App für Import und Auswertungen im Kern: unter macOS der
/// native Kanal, sonst die Werkzeuge – genau das, was [NativeImageConverter]
/// selbst tut. `main()` setzt ihn als [Bildwerkzeuge.standard].
class AppBildwerkzeuge implements Bildwerkzeuge {
  const AppBildwerkzeuge();

  /// Erzwingt im Test, ob ein JPEG ohne libvips über den Dekoder der
  /// Oberfläche verkleinert wird ([verkleinertesJpeg]); `null` folgt der
  /// Plattform: überall ausser macOS.
  @visibleForTesting
  static bool? jpegUeberDekoderFuerTests;

  /// Wie viele Miniaturen der Dekoder der Oberfläche geliefert hat
  /// ([_jpegUeberDekoder]) – damit ein Test unter jedem System sieht,
  /// welcher Weg es war (#690). Am Ergebnis allein erkennt er es nicht:
  /// Ausserhalb von macOS liefert auch der bisherige Weg ein Bild.
  @visibleForTesting
  static int vomDekoderFuerTests = 0;

  @override
  Future<Uint8List?> convertToJpegBytes(
    File file, {
    int? maxDimension = 2048,
    double quality = 0.9,
    bool objektivkorrektur = true,
  }) async {
    if (maxDimension != null &&
        (jpegUeberDekoderFuerTests ?? !Platform.isMacOS)) {
      final schnell = await _jpegUeberDekoder(file, maxDimension, quality);
      if (schnell != null) return schnell;
    }
    return NativeImageConverter.convertToJpegBytes(
      file,
      maxDimension: maxDimension,
      quality: quality,
      objektivkorrektur: objektivkorrektur,
    );
  }

  /// **Ein JPEG ohne libvips verkleinert der Dekoder der Oberfläche**
  /// (#683). Seit #675 macht der Wandler beim Import die Miniatur eines
  /// JPEG; unter Linux und Windows heisst das `vipsthumbnail`, und das
  /// liegt weder im Flatpak noch im Windows-Paket. Ohne es dekodierte
  /// Dart wieder das ganze Original, etwas langsamer als vorher. Ist
  /// libvips da, bleibt es dabei: Es verkleinert im linearen Licht.
  /// `null` heisst: der bisherige Weg.
  static Future<Uint8List?> _jpegUeberDekoder(
    File file,
    int maxDimension,
    double quality,
  ) async {
    try {
      if (await DesktopImageTools.aufruf('vipsthumbnail') != null) return null;
      // Erst der Kopf: Ein RAW oder Video ganz zu lesen, nur um zu sehen,
      // dass es kein JPEG ist, kostete mehr als alles hier spart.
      final griff = await file.open();
      final List<int> kopf;
      try {
        kopf = await griff.read(kennungBytes);
      } finally {
        await griff.close();
      }
      if (kennungAus(kopf) != '.jpg') return null;
      final bytes = await file.readAsBytes();
      final jpeg = await verkleinertesJpeg(
        bytes,
        kante: maxDimension,
        qualitaet: (quality * 100).round().clamp(1, 100),
      );
      if (jpeg != null) vomDekoderFuerTests++;
      return jpeg;
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<VideoThumbnailResult?> generateVideoThumbnail(
    File file, {
    int maxDimension = 800,
    double? anteil,
    bool hoheQualitaet = false,
  }) => NativeImageConverter.generateVideoThumbnail(
    file,
    maxDimension: maxDimension,
    anteil: anteil,
    hoheQualitaet: hoheQualitaet,
  );

  @override
  Future<Aufnahmedaten> readCameraMetadata(File file) =>
      NativeImageConverter.readCameraMetadata(file);

  @override
  Future<Int16List?> videoTon(File file, {int hoechstensSekunden = 0}) =>
      NativeImageConverter.videoTon(
        file,
        hoechstensSekunden: hoechstensSekunden,
      );

  @override
  Future<List<Textstelle>?> recognizeText(File file) =>
      NativeImageConverter.recognizeText(file);

  @override
  bool get liestTextSelbst => Platform.isMacOS;
}

bool _traegtSonyKorrektur(String pfad) {
  try {
    return leseSonyVerzeichnung(File(pfad).readAsBytesSync()) != null;
  } catch (_) {
    return false;
  }
}
