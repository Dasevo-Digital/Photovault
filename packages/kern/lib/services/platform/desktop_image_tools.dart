import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

import '../../berechne.dart';
import '../../protokoll.dart';
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../dateikennung.dart';
import '../dateikopf.dart';
import '../objektivkorrektur.dart';
import '../raw_identify_parser.dart';
import '../standort_parser.dart';

/// Die Bildfähigkeiten für alle Plattformen ohne Apples ImageIO – also
/// Linux und Windows.
///
/// Dort gibt es weder ImageIO noch AVFoundation. Statt eigene FFI-Wrapper
/// für libheif/LibRaw/libavcodec zu bauen (für keine dieser Bibliotheken
/// existiert ein brauchbares Dart-Paket, siehe docs/plan_linux.md), werden
/// die etablierten Kommandozeilenwerkzeuge aufgerufen. Ausgeliefert als
/// Flatpak bzw. im Windows-Programmordner sind sie mitgeliefert und damit
/// vorhanden.
///
/// Die beiden Plattformen unterscheiden sich an genau drei Stellen, und
/// alle drei stecken in der Werkzeugsuche: die Endung `.exe`, der Trenner
/// im `PATH` (`;` statt `:`) und das fehlende Ausführungsbit. Die Aufrufe
/// selbst sind gleich – sie laufen über `Process.run` mit Argumentlisten,
/// nicht über eine Shell, weshalb Leerzeichen und Laufwerksbuchstaben in
/// Pfaden bereits richtig behandelt sind.
///
/// Jede Funktion gibt `null`/`false` zurück, wenn das jeweilige Werkzeug
/// fehlt – die App bleibt dann benutzbar, nur diese eine Fähigkeit fehlt.
class DesktopImageTools {
  /// LibRaw schreibt unmittelbar lineares RGB16. Die Quelle liegt nur als
  /// eigene temporäre Kopie vor; kein Wandler darf neben Originalen schreiben.
  static Future<Uint8List?> rawLinear16(File original) async {
    final tool = await aufruf('dcraw_emu');
    if (tool == null) return null;
    final temp = await Directory.systemTemp.createTemp('pv_raw16_');
    try {
      final input = p.join(temp.path, 'quelle${p.extension(original.path)}');
      await original.copy(input);
      final result = await _laufe(tool, [
        '-w',
        '-6',
        '-W',
        '-g',
        '1',
        '1',
        '-o',
        '1',
        '-T',
        input,
      ]);
      final output = File('$input.tiff');
      if (result?.exitCode != 0 || !await output.exists()) return null;
      // Begrenzt auch bösartige/fehlerhafte Konverter-Ausgaben vor readAsBytes.
      if (await output.length() > 768 * 1024 * 1024) return null;
      return await output.readAsBytes();
    } finally {
      await temp.delete(recursive: true);
    }
  }

  DesktopImageTools._();

  /// Wo die Werkzeuge gefunden wurden – `null`, wo keins gefunden wurde.
  static Map<String, String?>? _gefunden;

  /// Gebrauchte Werkzeuge und wofür.
  ///
  /// `ffprobe` steht einzeln dabei, obwohl es meist zusammen mit `ffmpeg`
  /// installiert wird: [videoDauer] ruft ausschliesslich ffprobe auf. Nur
  /// ffmpeg zu prüfen hiesse, eine Verfügbarkeit zu behaupten, die man
  /// nicht geprüft hat – und die Videolänge fiele still auf null zurück.
  static const werkzeuge = <String, String>{
    'heif-dec': 'HEIC/HEIF-Fotos (Linux: Paket libheif-examples)',
    'dcraw_emu': 'RAW-Fotos (Linux: Paket libraw-bin)',
    'raw-identify': 'Kamera/Objektiv aus RAW-Fotos (Linux: Paket libraw-bin)',
    'ffmpeg': 'Video-Vorschaubilder und Videoschnitt',
    'ffprobe': 'Videolänge (Teil von ffmpeg)',
  };

  /// Werkzeuge, die es schneller oder besser machen, ohne die nichts fehlt –
  /// sie stehen deshalb nicht in [werkzeuge] und in keiner Warnung.
  ///
  /// `vipsthumbnail` (libvips, #274): Verkleinern im linearen Licht wie
  /// Immich 3.3, mit einem Bruchteil des Speichers. Gemessen am Server an
  /// einem Foto mit 24 MP: die volle Auflösung in 0,12 s und 62 MB statt
  /// Sekunden und bis zu 1,4 GB über Dart. Fehlt es, rechnet Dart wie
  /// bisher.
  ///
  /// `djxl` (libjxl, #276): JPEG XL, wo libvips fehlt oder ohne libjxl
  /// gebaut ist. Ohne beides bleiben nur JPEG-XL-Fotos ohne Vorschau.
  static const freiwilligeWerkzeuge = <String, String>{
    'vipsthumbnail': 'Schnelles Verkleinern (Linux: Paket libvips-tools)',
    'djxl': 'JPEG-XL-Fotos ohne libvips (Linux: Paket libjxl-tools)',
    'darktable-cli': 'darktable-Bearbeitungen rendern (Linux: Paket darktable)',
  };

  /// Unter welchen Namen ein Werkzeug auftreten kann, in Suchreihenfolge.
  ///
  /// libheif hat sein Umwandlungsprogramm mit Fassung 1.18 von
  /// `heif-convert` in `heif-dec` umbenannt. Debian legt beim Einspielen
  /// noch einen Symlink unter dem alten Namen an – die MSYS2-Pakete für
  /// Windows nicht, dort gibt es ausschliesslich `heif-dec.exe`. Wer nur
  /// nach `heif-convert` sucht, findet unter Windows also gar nichts, und
  /// jedes iPhone-Foto bliebe unsichtbar.
  ///
  /// Genau dieser Symlink war unter Linux schon einmal die Ursache eines
  /// Ausfalls: Beim Aufräumen des Flatpak-Bündels fiel `heif-dec` weg und
  /// `heif-convert` zeigte ins Leere. Beide Namen zu kennen ist deshalb
  /// nicht nur eine Windows-Frage.
  @visibleForTesting
  static const alternativNamen = <String, List<String>>{
    'heif-dec': ['heif-dec', 'heif-convert'],
  };

  /// Welche Endungen über libheif laufen – und nicht über den
  /// RAW-Entwickler.
  ///
  /// Nicht nur HEIC: AVIF ist derselbe Container mit AV1 statt HEVC, und
  /// der dav1d-Dekoder liegt im selben Bündel. Vorher stand hier nur
  /// `.heic`/`.heif`, und alles andere ging an `dcraw_emu` – auch
  /// `.avif`, das in [heicAndRawExtensions] ausdrücklich aufgeführt ist.
  /// Ein RAW-Entwickler kann kein AVIF: gemessen kam `null` zurück, also
  /// gar keine Vorschau, während `heif-dec` dieselbe Datei anstandslos
  /// auspackte. Betrifft Linux genauso; unter macOS fällt es nicht auf,
  /// weil ImageIO AVIF selbst kann.
  static const libheifEndungen = {'.heic', '.heif', '.avif', '.avifs'};

  /// Die Abtastrate, mit der die Spracherkennung rechnet.
  static const whisperTonrate = 16000;

  /// Wie lange eine einzelne Bildwandlung höchstens laufen darf (#263).
  ///
  /// Am Server wandelt [Vollbilder] immer nur ein Foto auf einmal; hing
  /// dcraw_emu oder heif-dec an einer kaputten Datei, wartete jede weitere
  /// Vollansicht dahinter – für immer. Zwei Minuten reichen für ein RAW mit
  /// 100 Megapixeln auf einer langsamen CPU mit Abstand.
  static Duration wandlungsgrenze = const Duration(minutes: 2);

  /// [Process.run] mit [wandlungsgrenze]: Läuft das Werkzeug länger, wird
  /// es beendet, und es kommt `null` zurück wie bei jedem anderen
  /// Fehlschlag. Nur für Bildwerkzeuge – ihre Ausgabe ist Text, das Bild
  /// geht in eine Datei.
  static Future<ProcessResult?> _laufe(
    String werkzeug,
    List<String> argumente,
  ) => laufeBegrenzt(werkzeug, argumente, grenze: wandlungsgrenze);

  /// Wie lange ffprobe für eine Auskunft und ffmpeg für ein Standbild
  /// höchstens brauchen dürfen (#596).
  static Duration auskunftsgrenze = const Duration(seconds: 30);

  /// Wie lange ffmpeg ein ganzes Video lesen darf – Ton für die
  /// Spracherkennung, Bilder für die Live-Effekte, ein Schnitt ohne
  /// Neukodierung (#596).
  static Duration videogrenze = const Duration(minutes: 15);

  /// [Process.run] mit einer [grenze] (#596): Läuft das Werkzeug länger,
  /// wird es beendet, und es kommt `null` zurück. Bis 3.84 liefen ffmpeg
  /// und ffprobe ohne – ein Video, an dem ffmpeg hing, hielt Import und
  /// Auswertung für immer an. Mit [binaer] kommt stdout als Bytes.
  static Future<ProcessResult?> laufeBegrenzt(
    String werkzeug,
    List<String> argumente, {
    required Duration grenze,
    String? arbeitsordner,
    bool binaer = false,
  }) async {
    final prozess = await Process.start(
      werkzeug,
      argumente,
      workingDirectory: arbeitsordner,
    );
    // stdin zu: ffmpeg wartet sonst womöglich auf eine Eingabe.
    unawaited(prozess.stdin.close().then((_) {}, onError: (_) {}));
    final Future<Object> aus = binaer
        ? prozess.stdout
              .fold<BytesBuilder>(
                BytesBuilder(copy: false),
                (b, teil) => b..add(teil),
              )
              .then((b) => b.takeBytes())
        : prozess.stdout.transform(systemEncoding.decoder).join();
    final fehler = prozess.stderr.transform(systemEncoding.decoder).join();
    final int code;
    try {
      code = await prozess.exitCode.timeout(grenze);
    } on TimeoutException {
      prozess.kill(ProcessSignal.sigkill);
      protokoll(
        '${p.basename(werkzeug)} nach ${grenze.inSeconds} s '
        'abgebrochen: ${argumente.isEmpty ? '' : argumente.first}',
      );
      // Die Ströme enden mit dem Prozess; nicht auf sie warten.
      unawaited(aus.then((_) {}, onError: (_) {}));
      unawaited(fehler.then((_) {}, onError: (_) {}));
      return null;
    }
    return ProcessResult(prozess.pid, code, await aus, await fehler);
  }

  /// Was Dart selbst dekodiert und deshalb kein Werkzeug braucht.
  static const dartEndungen = {
    '.jpg',
    '.jpeg',
    '.jpe',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
    '.tif',
    '.tiff',
    '.psd',
  };

  /// Liest Kamera, Objektiv, Aufnahmewerte und Aufnahmezeitpunkt aus einer
  /// RAW-Datei über `raw-identify` (LibRaw).
  ///
  /// Gebraucht wird das, weil `package:exif` nur TIFF/JPEG kann. Canons
  /// CR3 ist ein ISO-BMFF-Container wie MP4 – dort kamen gemessen NULL
  /// Tags heraus, und damit fehlten Kamera, Objektiv UND das
  /// Aufnahmedatum. `raw-identify` gehört zu demselben Paket wie
  /// `dcraw_emu`, war aus dem Flatpak aber ausdrücklich wegaufgeräumt.
  ///
  /// Gibt [Aufnahmedaten.leer] zurück, wenn das Werkzeug fehlt oder die
  /// Datei nichts hergibt – nie eine Ausnahme.
  static Future<Aufnahmedaten> leseAufnahmedaten(File datei) async {
    final pfad = await aufruf('raw-identify');
    if (pfad == null) return Aufnahmedaten.leer;
    try {
      final ergebnis = await _laufe(pfad, ['-v', datei.path]);
      if (ergebnis == null || ergebnis.exitCode != 0) return Aufnahmedaten.leer;
      return parseRawIdentify(ergebnis.stdout as String);
    } on ProcessException {
      return Aufnahmedaten.leer;
    }
  }

  /// Der Ortungshelfer, der neben der Anwendung liegt.
  ///
  /// Bewusst **nicht** in [werkzeuge]: Diese Liste ist die gemeinsame
  /// Werkzeugdiagnose für Linux und Windows. Den Helfer gibt es nur unter
  /// Windows – in der Linux-Diagnose stünde er auf ewig als „fehlt", und
  /// eine Prüfliste, die dauerhaft rot ist, liest irgendwann niemand mehr.
  static const standortHelfer = 'pv_standort';

  /// Der aktuelle Standort über Windows' eigene Ortung.
  ///
  /// `null` heisst „nicht zu ermitteln": kein Helfer, keine Erlaubnis,
  /// keine Antwort – oder eine Antwort, der nicht zu trauen ist. Die
  /// Beurteilung steckt in [parseStandort]; hier wird nur aufgerufen.
  ///
  /// Unter Linux gibt es das nicht. GeoClue wäre da, endet aber bei
  /// beacondb, und das kannte im Test keinen einzigen Zugangspunkt der
  /// Umgebung – siehe docs/ortung.md.
  static Future<Ortung?> standort() async {
    if (!Platform.isWindows) return null;
    final pfad = await _findePfad(standortHelfer);
    if (pfad == null) return null;
    try {
      // Der Helfer bricht nach zwölf Sekunden selbst ab; die Grenze hier
      // ist nur der Notnagel, falls er gar nicht erst hochkommt. Deshalb
      // genügt es, das Warten zu beenden – ein Prozess, der sich selbst
      // begrenzt, muss nicht auch noch erschlagen werden.
      final ergebnis = await Process.run(
        pfad,
        const <String>[],
      ).timeout(const Duration(seconds: 20));
      return parseStandort(ergebnis.stdout as String);
    } on ProcessException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  /// Verwirft das gemerkte Ergebnis – für Tests und für den Fall, dass
  /// jemand ein Werkzeug nachinstalliert, ohne die App neu zu starten.
  static void vergissWerkzeuge() => _gefunden = null;

  /// Setzt das Suchergebnis von aussen – **nur für Tests**.
  ///
  /// Nötig, weil die echte Suche den `PATH` der Maschine liest, auf der
  /// der Test läuft. Ein Test, der behauptet „hier gibt es kein ffmpeg",
  /// prüfte auf einem Entwicklerrechner mit Homebrew genau nichts – er
  /// ginge durch, egal was der Quelltext tut. Genau daran ist mir die
  /// erste Fassung der Videoprüfung vorbeigelaufen.
  @visibleForTesting
  static void stelleWerkzeuge(Map<String, String?> werte) =>
      _gefunden = Map.of(werte);

  /// Sucht einmalig jedes Werkzeug und merkt sich, **wo** es liegt.
  ///
  /// Nicht nur ob: Ein Werkzeug im Programmordner steht nicht im `PATH`,
  /// ein Aufruf über den blossen Namen liefe dann ins Leere. Gemerkt wird
  /// deshalb der vollständige Pfad, und [Process.run] bekommt genau den.
  static Future<Map<String, String?>> _suche() async {
    if (_gefunden != null) return _gefunden!;
    final ergebnis = <String, String?>{};
    for (final werkzeug in [...werkzeuge.keys, ...freiwilligeWerkzeuge.keys]) {
      String? pfad;
      for (final name in alternativNamen[werkzeug] ?? [werkzeug]) {
        pfad = await _findePfad(name);
        if (pfad != null) break;
      }
      ergebnis[werkzeug] = pfad;
    }
    return _gefunden = ergebnis;
  }

  /// Welche Werkzeuge vorhanden sind – für die Anzeige und die Diagnose.
  static Future<Map<String, bool>> pruefeWerkzeuge() async => {
    for (final e in (await _suche()).entries)
      if (werkzeuge.containsKey(e.key)) e.key: e.value != null,
  };

  /// Der vollständige Pfad, unter dem [werkzeug] gefunden wurde, oder
  /// `null`, wenn es fehlt.
  ///
  /// Die Aufrufe unten gehen alle hierdurch. Damit kann die Suche nichts
  /// finden, was der Aufruf nicht startet – und umgekehrt.
  ///
  /// **Nicht mehr nur für Tests.** Der Videoexport
  /// (`services/flugvideo.dart`) startet ffmpeg selbst und mit eigenen
  /// Schaltern; er braucht den Pfad, nicht einen weiteren Helfer hier.
  /// Der Weg über diese Stelle bleibt trotzdem der einzige – auch für
  /// ihn gilt: Was die Suche nicht findet, startet niemand.
  static Future<String?> aufruf(String werkzeug) async =>
      (await _suche())[werkzeug];

  /// Ob [befehl] aufrufbar ist – im Programmordner oder im `PATH`.
  ///
  /// Selbst nachgesehen statt `which` aufzurufen. `which` ist ein eigenes
  /// Programm (debianutils), kein eingebauter Befehl – in einem knapp
  /// geschnürten Flatpak- oder Container-Abbild fehlt es leicht. Dann
  /// meldete diese Prüfung „kein einziges Werkzeug vorhanden", obwohl alle
  /// da sind, und die halbe App schaltete sich grundlos ab. Unter Windows
  /// gäbe es ohnehin kein `which`. Nebenbei entfällt ein Prozessstart je
  /// Werkzeug.
  @visibleForTesting
  static Future<bool> imPfad(String befehl) async =>
      await _findePfad(befehl) != null;

  /// Der Dateiname, unter dem [befehl] auf dieser Plattform zu finden ist.
  ///
  /// Unter Windows heißt `ffmpeg` als Datei `ffmpeg.exe`. Suche und Aufruf
  /// benutzen beide diese Funktion – sonst könnte die Suche etwas finden,
  /// das der Aufruf nicht startet, oder umgekehrt. Eine bereits vorhandene
  /// Endung bleibt unangetastet, damit ein vollständiger Pfad nicht zu
  /// `ffmpeg.exe.exe` wird.
  @visibleForTesting
  static String dateiname(String befehl) =>
      Platform.isWindows && p.extension(befehl).isEmpty
      ? '$befehl$_windowsEndung'
      : befehl;

  /// Die einzige Endung, die hier als ausführbar gilt.
  ///
  /// Bewusst nicht `PATHEXT`: `.bat` und `.cmd` lassen sich mit
  /// `Process.run` gar nicht starten (Windows braucht dafür `cmd.exe`), und
  /// sie als gefunden zu melden hiesse, eine Fähigkeit zu behaupten, die
  /// beim ersten Aufruf scheitert.
  static const _windowsEndung = '.exe';

  /// Wo gesucht wird, in dieser Reihenfolge.
  ///
  /// Offen für Tests, weil der Programmordner-Zweig sonst unbelegt bliebe:
  /// `Platform.resolvedExecutable` zeigt unter `flutter test` auf den
  /// Testläufer, nicht auf die App – ein Werkzeug dorthin zu legen prüfte
  /// also nichts, was im Betrieb gilt.
  @visibleForTesting
  static List<String> suchpfade() => _suchpfade();

  static List<String> _suchpfade() {
    final ordner = <String>[];
    // Zuerst neben der Anwendung. Unter Windows gibt es keine Paketquelle,
    // aus der sich heif-convert nachinstallieren liesse – die Werkzeuge
    // liegen deshalb im Programmordner (siehe docs/plan_windows.md,
    // Phase 6). Unter Linux schadet der Blick nicht: Im Flatpak liegen sie
    // in /app/bin und damit ohnehin im PATH.
    try {
      final neben = p.dirname(Platform.resolvedExecutable);
      ordner
        ..add(neben)
        ..add(p.join(neben, 'tools'));
    } catch (_) {
      // Kein Programmpfad ermittelbar – dann eben nur der PATH.
    }
    final pfad = Platform.environment['PATH'];
    if (pfad != null && pfad.isNotEmpty) {
      // Windows trennt mit Semikolon. Mit Doppelpunkt zu trennen zerlegte
      // dort jeden Eintrag am Laufwerksbuchstaben („C", „\\Programme\\…").
      for (final teil in pfad.split(Platform.isWindows ? ';' : ':')) {
        // Einträge mit Leerzeichen stehen unter Windows gelegentlich in
        // Anführungszeichen. Blieben sie stehen, zeigte der Pfad ins Leere.
        final sauber = teil.trim().replaceAll('"', '');
        if (sauber.isNotEmpty) ordner.add(sauber);
      }
    }
    return ordner;
  }

  /// Wo [befehl] liegt, oder `null`.
  static Future<String?> _findePfad(String befehl) async {
    final datei = dateiname(befehl);
    // Ein Pfad im Namen wäre keine PATH-Suche mehr – dann direkt prüfen.
    // Beide Trenner, weil Windows auch Schrägstriche akzeptiert.
    if (datei.contains('/') || datei.contains(r'\')) {
      return await _istAusfuehrbar(datei) ? datei : null;
    }
    for (final ordner in _suchpfade()) {
      final voll = p.join(ordner, datei);
      if (await _istAusfuehrbar(voll)) return voll;
    }
    return null;
  }

  static Future<bool> _istAusfuehrbar(String pfad) async {
    try {
      // Vorhanden genügt nicht – ein Verzeichnis gleichen Namens darf nicht
      // als Werkzeug gelten. Symlinks werden dabei verfolgt: Im Flatpak ist
      // heif-convert einer.
      if (await FileSystemEntity.type(pfad) != FileSystemEntityType.file) {
        return false;
      }
      if (Platform.isWindows) {
        // Windows kennt kein Ausführungsbit; ausführbar ist, was die Endung
        // sagt. Sie steht durch [dateiname] normalerweise schon dran – hier
        // wird sie geprüft, damit ein absoluter Pfad auf eine Textdatei
        // nicht durchgeht.
        return p.extension(pfad).toLowerCase() == _windowsEndung;
      }
      final rechte = (await File(pfad).stat()).mode;
      return rechte & 0x49 != 0; // --x--x--x
    } catch (_) {
      return false;
    }
  }

  /// Wandelt HEIC/HEIF/AVIF oder RAW in JPEG-Bytes, skaliert auf
  /// [maxDimension].
  ///
  /// Die Werkzeuge können selbst nicht skalieren, deshalb wird die
  /// Zwischendatei anschließend mit dem `image`-Paket verkleinert – in
  /// einem Isolate, damit die UI nicht blockiert (Muster: der bestehende
  /// Thumbnail-Pfad in import_service.dart).
  /// **Zum Farbraum.** Was hier herauskommt, trägt das Profil, das das
  /// Werkzeug hineingeschrieben hat: `heif-dec` reicht das ICC-Profil einer
  /// HEIC durch, und das `image`-Paket trägt es beim Verkleinern und
  /// Kodieren weiter (nachgemessen). `dcraw_emu` dagegen entwickelt
  /// voreingestellt nach sRGB – RAW-Vorschauen sind auf Linux und Windows
  /// also sRGB, während sie auf macOS seit der Umstellung Display P3 sind
  /// (siehe `ausgabefarbraum` in ImageConverter.swift).
  ///
  /// Bewusst nicht angeglichen: `dcraw_emu -o 7` gäbe DCI-P3-Zahlen aus,
  /// und die TIFF-Ausgabe trägt kein Profil dazu. Weite Farben ohne Profil
  /// sind schlechter als enge mit – sie werden als sRGB gelesen und sehen
  /// dann falsch aus, statt nur blass.
  ///
  /// **Objektivkorrektur.** Mit [objektivkorrektur] (Vorgabe) wird eine
  /// Sony-ARW nach den Korrekturdaten entzerrt, die die Kamera in die
  /// Datei schreibt (objektivkorrektur.dart) – wie CIRAWFilter es unter
  /// macOS tut, dort für Vorschauen immer und beim Entwickeln nach dem
  /// Schalter.
  static Future<Uint8List?> convertToJpeg(
    File datei, {
    int maxDimension = 2048,
    int quality = 90,
    bool objektivkorrektur = true,
  }) => _wandle(
    datei,
    maxDimension: maxDimension,
    quality: quality,
    objektivkorrektur: objektivkorrektur,
    verlustfrei: false,
  );

  /// Wie [convertToJpeg], aber ohne verlustbehaftete Stufe: das Ergebnis
  /// als PNG (#681). Für das Ausgangsbild, aus dem der Entwickeln-
  /// Bildschirm unter Linux und Windows speichert (`DevelopRender`).
  ///
  /// **Warum.** Bis 3.89 entstand das gespeicherte Ergebnis aus einem JPEG
  /// in Qualität 90 mit halbierten Farbauflösungen. Starkes Aufhellen
  /// oder Anheben der Schatten zog dessen Blöcke und Abrisse sichtbar
  /// heraus; am Mac rechnet Core Image auf den Rohdaten.
  ///
  /// **Woher die Stufen kommen.** `dcraw_emu` schreibt ohnehin ein TIFF,
  /// verlustfrei. `heif-dec` schreibt PNG, wenn es mit libpng gebaut ist
  /// (Flatpak und Windows-Paket bringen libpng mit); kann es das nicht,
  /// schreibt es ein JPEG in Qualität 100. Verkleinert wird wie sonst über
  /// libvips oder Dart, kodiert dann als PNG.
  ///
  /// Gerechnet wird weiter in acht Bit je Kanal: Der Shader bekommt sein
  /// Bild vom Dekoder der Oberfläche, und der liefert acht.
  static Future<Uint8List?> verlustfreiesZwischenbild(
    File datei, {
    int maxDimension = 2048,
    bool objektivkorrektur = true,
  }) => _wandle(
    datei,
    maxDimension: maxDimension,
    quality: 100,
    objektivkorrektur: objektivkorrektur,
    verlustfrei: true,
  );

  /// Die Umwandlung hinter [convertToJpeg] und
  /// [verlustfreiesZwischenbild]. [verlustfrei] kodiert am Ende PNG statt
  /// JPEG und fragt heif-dec nach PNG.
  static Future<Uint8List?> _wandle(
    File datei, {
    required int maxDimension,
    required int quality,
    required bool objektivkorrektur,
    required bool verlustfrei,
  }) async {
    // **Die Bytes schlagen den Namen** (#523). Das Telefon schickte ein
    // HEIC unter dem Namen `IMG_6549.DNG`; nach der Endung ging es an
    // dcraw_emu, das kein HEIC kann. Es entstand keine Vorschau, und jede
    // Auswertung scheiterte danach bei jedem Lauf erneut an dem Foto. Wo
    // die ersten Bytes nichts Sicheres sagen (TIFF und die RAWs darauf),
    // bleibt es bei der Endung, siehe [kennungAus].
    final endung =
        await _inhaltsendung(datei) ?? p.extension(datei.path).toLowerCase();

    // **Was Dart lesen kann, braucht kein Werkzeug.** Bis hierher ging
    // alles ausser HEIF an dcraw_emu – das ist für RAW gebaut und lehnt
    // ein JPEG oder PNG ab. Die Wandlung lieferte dafür unter Linux und
    // Windows nichts: Der Export in kleinerer Grösse kopierte das
    // Original, der Datenschutzexport brach bei jedem gewöhnlichen Foto
    // ab. Steckt hinter der Endung etwas anderes, versuchen es danach die
    // Werkzeuge.
    if (endung == '.jxl') {
      return _jxl(datei, maxDimension, quality, png: verlustfrei);
    }
    if (vipsEndungen.contains(endung)) {
      final schnell = await _mitVips(
        datei.path,
        maxDimension,
        quality,
        drehen: true,
        png: verlustfrei,
      );
      if (schnell != null) return schnell;
    }
    if (dartEndungen.contains(endung)) {
      try {
        final direkt = await berechne(
          _skaliereUndKodiere,
          _SkalierAuftrag(
            await datei.readAsBytes(),
            maxDimension,
            quality,
            drehen: true,
            png: verlustfrei,
          ),
        );
        if (direkt != null) return direkt;
      } catch (_) {
        // Weiter mit den Werkzeugen.
      }
    }

    // **ProRAW und andere DNGs mit eigenem Bild.** Ein lineares DNG ist
    // schon entwickelt; wie es aussieht, legen Grundbelichtung, Tonkurve
    // und eine örtliche Aufhellung fest, und LibRaw liest keine davon –
    // dcraw_emu machte aus iPhone-ProRAW ein fast zwei Blenden zu dunkles
    // Bild mit dunklen Ecken (siehe dateikopf.dart). Das JPEG, das die
    // Kamera hineinlegt, ist das Bild, das sie selbst zeigt. Bei einem
    // gewöhnlichen DNG nur, wenn es mindestens so gross ist wie verlangt.
    double? grundbelichtung;
    if (endung == '.dng') {
      final kopf = leseRohkopf(datei);
      final jpeg = kopf?.groesstes;
      if (kopf != null &&
          jpeg != null &&
          (kopf.linear || jpeg.laengsteKante >= maxDimension)) {
        try {
          final eingebettet = await _lies(datei, jpeg.offset, jpeg.laenge);
          final r = await berechne(
            _skaliereUndKodiere,
            _SkalierAuftrag(
              eingebettet,
              maxDimension,
              quality,
              // Nennt das JPEG eine eigene Lage, dreht es der Decoder
              // schon danach.
              ausrichtung: jpegExifLage(eingebettet) == null
                  ? kopf.ausrichtung
                  : null,
              png: verlustfrei,
            ),
          );
          if (r != null) return r;
        } catch (_) {
          // Weiter über LibRaw.
        }
      }
      grundbelichtung = kopf?.grundbelichtung;
    }

    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_convert_');
      final ziel = p.join(temp.path, 'out.jpg');
      String? korrekturQuelle;

      if (libheifEndungen.contains(endung)) {
        final werkzeug = await aufruf('heif-dec');
        if (werkzeug == null) return null;
        // Verlustfrei zuerst als PNG; kann heif-dec das nicht, als JPEG in
        // Qualität 100 (#681). Gelesen wird beides nach dem Inhalt, der
        // Name der Zwischendatei spielt danach keine Rolle mehr.
        final gelungen =
            (verlustfrei &&
                await _heifDec(werkzeug, datei, temp, 'out.png', ziel: ziel)) ||
            await _heifDec(
              werkzeug,
              datei,
              temp,
              'out.jpg',
              ziel: ziel,
              optionen: verlustfrei ? const ['-q', '100'] : const [],
            );
        if (!gelungen) return null;
      } else {
        final werkzeug = await aufruf('dcraw_emu');
        if (werkzeug == null) return null;
        // -w Kamera-Weißabgleich, -T TIFF (dcraw_emu kann kein JPEG),
        // -Z - schreibt neben die Eingabe; deshalb in den Temp-Ordner
        // kopieren, damit die Bibliothek unangetastet bleibt.
        final kopie = p.join(temp.path, p.basename(datei.path));
        await datei.copy(kopie);
        // Die Grundbelichtung des DNG, die LibRaw selbst übergeht – als
        // Verstärkung, in den Grenzen, die dcraw_emu annimmt.
        final be = grundbelichtung;
        final verstaerkung = be == null || be.abs() < 0.05
            ? null
            : math.pow(2, be).clamp(0.25, 8.0).toStringAsFixed(3);
        final r = await _laufe(werkzeug, [
          '-w',
          if (verstaerkung != null) ...['-aexpo', verstaerkung, '0'],
          '-T',
          kopie,
        ]);
        if (r == null || r.exitCode != 0) return null;
        final tiff = '$kopie.tiff';
        if (!await File(tiff).exists()) return null;
        await File(tiff).rename(ziel);
        if (objektivkorrektur && endung == '.arw') korrekturQuelle = kopie;
      }

      // Schon gedreht (siehe _SkalierAuftrag.drehen); die Sony-Korrektur
      // kann nur Dart.
      if (korrekturQuelle == null) {
        final schnell = await _mitVips(
          ziel,
          maxDimension,
          quality,
          drehen: false,
          png: verlustfrei,
        );
        if (schnell != null) return schnell;
      }
      final rohBytes = await File(ziel).readAsBytes();
      // await ist wichtig: ohne würde das Future erst NACH dem catch
      // abgeschlossen und ein Fehler im Isolate entkäme der Fehlerbehandlung.
      return await berechne(
        _skaliereUndKodiere,
        _SkalierAuftrag(
          rohBytes,
          maxDimension,
          quality,
          korrekturQuelle: korrekturQuelle,
          png: verlustfrei,
        ),
      );
    } catch (_) {
      return null;
    } finally {
      // Zwischendateien immer aufräumen, auch bei Fehlern.
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Lässt heif-dec [datei] nach [name] in [temp] auspacken und legt das
  /// Ergebnis unter [ziel] ab. `false`, wenn es scheitert oder nichts
  /// schreibt.
  ///
  /// Enthält die Datei mehrere Bilder (Serienaufnahmen, Live Photos),
  /// schreibt heif-dec nicht "out.jpg", sondern "out-1.jpg" usw. Dann
  /// das erste davon nehmen, statt an der fehlenden out.jpg zu scheitern.
  static Future<bool> _heifDec(
    String werkzeug,
    File datei,
    Directory temp,
    String name, {
    required String ziel,
    List<String> optionen = const [],
  }) async {
    final aus = p.join(temp.path, name);
    final r = await _laufe(werkzeug, [...optionen, datei.path, aus]);
    if (r == null || r.exitCode != 0) return false;
    if (!await File(aus).exists()) {
      final stamm = '${p.basenameWithoutExtension(name)}-';
      final endung = p.extension(name);
      final erstes = temp.listSync().whereType<File>().where((f) {
        final n = p.basename(f.path);
        return n.startsWith(stamm) && n.endsWith(endung);
      }).toList()..sort((a, b) => a.path.compareTo(b.path));
      if (erstes.isEmpty) return false;
      await erstes.first.rename(aus);
    }
    if (aus != ziel) await File(aus).rename(ziel);
    return true;
  }

  /// Das Format, das die ersten Bytes von [datei] behaupten, als Endung –
  /// oder `null`, wenn sie nichts Sicheres sagen oder die Datei nicht zu
  /// lesen ist (dann scheitert die Wandlung gleich danach von selbst).
  static Future<String?> _inhaltsendung(File datei) async {
    try {
      final griff = await datei.open();
      try {
        return kennungAus(await griff.read(kennungBytes));
      } finally {
        await griff.close();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// JPEG XL (#276): libvips liest es selbst, wenn es mit libjxl gebaut
  /// ist – am Server ja, und es kennt die Lage aus dem Datenstrom. Sonst
  /// packt `djxl` es in ein PNG aus, schon gedreht: Der Dekoder von libjxl
  /// wendet die Lage an, solange man ihn nicht ausdrücklich bittet, sie
  /// stehen zu lassen.
  static Future<Uint8List?> _jxl(
    File datei,
    int maxDimension,
    int quality, {
    bool png = false,
  }) async {
    final schnell = await _mitVips(
      datei.path,
      maxDimension,
      quality,
      drehen: true,
      png: png,
    );
    if (schnell != null) return schnell;
    final werkzeug = await aufruf('djxl');
    if (werkzeug == null) return null;
    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_jxl_');
      final ausgepackt = p.join(temp.path, 'out.png');
      final r = await _laufe(werkzeug, [datei.path, ausgepackt]);
      if (r == null || r.exitCode != 0 || !await File(ausgepackt).exists()) {
        return null;
      }
      final ueberVips = await _mitVips(
        ausgepackt,
        maxDimension,
        quality,
        drehen: false,
        png: png,
      );
      if (ueberVips != null) return ueberVips;
      return await berechne(
        _skaliereUndKodiere,
        _SkalierAuftrag(
          await File(ausgepackt).readAsBytes(),
          maxDimension,
          quality,
          png: png,
        ),
      );
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Was libvips für [_mitVips] liest: die Formate aus [dartEndungen], für
  /// die es einen Lader mitbringt. GIF, BMP und PSD bleiben bei Dart.
  static const vipsEndungen = {
    '.jpg',
    '.jpeg',
    '.jpe',
    '.png',
    '.webp',
    '.tif',
    '.tiff',
  };

  /// Ab dieser Kante wird nicht verkleinert – nur gedreht und kodiert.
  static const _vipsOhneGrenze = 1 << 16;

  /// Nur der Weg über libvips, in voller Grösse und ohne Rückfall auf
  /// Dart: für Ergebnisse aus anderen Programmen (#499), deren Farbprofil
  /// und Kompression `package:image` nicht immer richtig liest. `null`,
  /// wenn das Werkzeug fehlt oder scheitert; dann entscheidet der
  /// Aufrufer, ob Dart es versuchen darf.
  static Future<Uint8List?> nurMitVips(File datei, {int quality = 95}) =>
      _mitVips(datei.path, _vipsOhneGrenze, quality, drehen: true);

  /// Verkleinert und kodiert [quelle] mit `vipsthumbnail` (#274) – im
  /// linearen Licht, wie Immich 3.3, und mit einem Bruchteil des Speichers
  /// von Dart. `null`, wenn das Werkzeug fehlt oder scheitert; dann
  /// rechnet Dart.
  ///
  /// Wie [_skaliereUndKodiere]: höchstens [maxDimension] an der langen
  /// Seite, nie vergrössert, das Farbprofil bleibt, alles andere geht –
  /// `keep=icc`. heif-dec reicht das EXIF einer HEIC samt Ort weiter;
  /// wer gewandelte Bytes bekommt, verlässt sich darauf, dass nichts davon
  /// mitkommt. [drehen] wendet die Lage aus dem EXIF an; die Bilder von
  /// heif-dec und dcraw_emu liegen schon richtig. Mit [png] verlustfrei
  /// als PNG statt als JPEG in [quality] (#681).
  static Future<Uint8List?> _mitVips(
    String quelle,
    int maxDimension,
    int quality, {
    required bool drehen,
    bool png = false,
  }) async {
    final werkzeug = await aufruf('vipsthumbnail');
    if (werkzeug == null) return null;
    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_vips_');
      final ziel = p.join(temp.path, png ? 'aus.png' : 'aus.jpg');
      final kante = math.min(maxDimension, _vipsOhneGrenze);
      final r = await _laufe(werkzeug, [
        quelle,
        '--size',
        '${kante}x$kante>',
        // Lineares Licht kostet nur beim Verkleinern etwas.
        if (maxDimension < _vipsOhneGrenze) '--linear',
        if (!drehen) '--no-rotate',
        '-o',
        // Schnell gepackt: Das PNG lebt nur bis zum nächsten Dekodieren.
        png ? '$ziel[compression=1,keep=icc]' : '$ziel[Q=$quality,keep=icc]',
      ]);
      if (r == null || r.exitCode != 0) return null;
      final aus = File(ziel);
      if (!await aus.exists()) return null;
      final bytes = await aus.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  static Future<Uint8List> _lies(File datei, int offset, int laenge) async {
    final f = await datei.open();
    try {
      await f.setPosition(offset);
      return await f.read(laenge);
    } finally {
      await f.close();
    }
  }

  /// Holt die Tiefen-Hilfsebene aus einer HEIC/HEIF-Datei.
  ///
  /// libheif schreibt mit `--with-aux` das Hauptbild und jedes Auxiliary
  /// Image. iPhone-Porträts legen die Distanzkarte genau dort ab. Der
  /// Dateiname ist zwischen libheif-Fassungen nicht stabil, deshalb wählen
  /// wir ein zusätzlich erzeugtes, als Bild dekodierbares Ergebnis aus und
  /// normalisieren es zu der Grauwertmaske, die [DevelopMasks] erwartet.
  static Future<Uint8List?> tiefenmaske(File datei) async {
    if (!libheifEndungen.contains(p.extension(datei.path).toLowerCase())) {
      return null;
    }
    final werkzeug = await aufruf('heif-dec');
    if (werkzeug == null) return null;
    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_depth_');
      final hauptbild = p.join(temp.path, 'primary.png');
      final result = await _laufe(werkzeug, [
        '--with-aux',
        datei.path,
        hauptbild,
      ]);
      if (result == null || result.exitCode != 0) return null;
      final kandidaten =
          temp
              .listSync()
              .whereType<File>()
              .where((f) => p.normalize(f.path) != p.normalize(hauptbild))
              .toList()
            ..sort((a, b) {
              final aDepth = _istTiefenname(a.path);
              final bDepth = _istTiefenname(b.path);
              if (aDepth != bDepth) return aDepth ? -1 : 1;
              return a.path.compareTo(b.path);
            });
      for (final kandidat in kandidaten) {
        final decoded = img.decodeImage(await kandidat.readAsBytes());
        if (decoded == null) continue;
        final png = _normalisiereTiefenbild(decoded);
        if (png != null) return png;
      }
      return null;
    } on ProcessException {
      return null;
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  @visibleForTesting
  static bool istTiefenname(String pfad) => _istTiefenname(pfad);

  static bool _istTiefenname(String pfad) {
    final name = p.basenameWithoutExtension(pfad).toLowerCase();
    return name.contains('depth') || name.contains('aux');
  }

  static Uint8List? _normalisiereTiefenbild(img.Image source) {
    var min = 255.0;
    var max = 0.0;
    for (final pixel in source) {
      final luminanz = pixel.luminance.toDouble();
      if (luminanz < min) min = luminanz;
      if (luminanz > max) max = luminanz;
    }
    // Eine einfarbige Hilfsebene kann keine Auswahl beschreiben; sie ist
    // z.B. ein Alpha-Bild oder eine leere Hersteller-Metadatenebene.
    if (max - min < 2) return null;
    final target = img.Image(
      width: source.width,
      height: source.height,
      numChannels: 4,
    );
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final wert =
            ((source.getPixel(x, y).luminance - min) * 255 / (max - min))
                .round()
                .clamp(0, 255);
        target.setPixelRgba(x, y, wert, wert, wert, 255);
      }
    }
    return Uint8List.fromList(img.encodePng(target));
  }

  /// Extrahiert ein Vorschaubild aus einem Video plus dessen Länge.
  /// Ein Standbild aus einem Video.
  ///
  /// [anteil] ist die Stelle in der Laufzeit, 0 bis 1. Ohne Angabe wird
  /// wie bisher eine Sekunde hinein gegriffen; mit Angabe entstehen die
  /// weiteren Standbilder, aus denen die Auswertung eines laengeren
  /// Videos besteht (siehe `videostandbilder.dart`).
  static Future<({Uint8List jpeg, double? dauerSekunden})?> videoThumbnail(
    File datei, {
    int maxDimension = 800,
    double? anteil,
    bool hoheQualitaet = false,
  }) async {
    final werkzeug = await aufruf('ffmpeg');
    if (werkzeug == null) return null;

    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_thumb_');
      final ziel = p.join(temp.path, 'frame.jpg');
      // Eine Sekunde hinein statt bei 0: der allererste Frame ist bei
      // vielen Videos schwarz.
      Future<bool> greifeFrame(String position) async {
        final r = await laufeBegrenzt(werkzeug, grenze: auskunftsgrenze, [
          '-y',
          '-ss',
          position,
          '-i',
          datei.path,
          '-frames:v',
          '1',
          '-vf',
          "scale='min($maxDimension,iw)':-2",
          // Ohne Angabe nimmt ffmpeg für JPEG eine Vorgabe, die für ein
          // Vorschaubild reicht, für ein Foto aber sichtbar blockt.
          if (hoheQualitaet) ...['-q:v', '2'],
          ziel,
        ]);
        return r != null && r.exitCode == 0 && await File(ziel).exists();
      }

      if (anteil != null) {
        final dauer = await videoDauer(datei);
        if (dauer == null || dauer <= 0) return null;
        final stelle = (anteil.clamp(0, 1) * dauer);
        // `-ss` VOR `-i` ist der schnelle Sprung: ffmpeg setzt am
        // naechsten Keyframe auf, statt bis dorthin zu dekodieren.
        if (!await greifeFrame(stelle.toStringAsFixed(3))) return null;
        return (jpeg: await File(ziel).readAsBytes(), dauerSekunden: dauer);
      }

      // Sekunde 1 statt 0, weil der allererste Frame bei vielen Videos
      // schwarz ist – bei Videos unter einer Sekunde gibt es dort aber
      // keinen Frame mehr, dann von vorn.
      if (!await greifeFrame('1') && !await greifeFrame('0')) return null;
      final jpeg = await File(ziel).readAsBytes();
      return (jpeg: jpeg, dauerSekunden: await videoDauer(datei));
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Die Tonspur eines Videos als 16-kHz-Mono-PCM (16 Bit, little
  /// endian) über ffmpeg, für die Spracherkennung.
  ///
  /// `null` ohne ffmpeg, ohne Tonspur oder wenn ffmpeg scheitert.
  static Future<Uint8List?> videoTon(
    File datei, {
    int hoechstensSekunden = 0,
  }) async {
    final werkzeug = await aufruf('ffmpeg');
    if (werkzeug == null) return null;
    try {
      final r = await laufeBegrenzt(
        werkzeug,
        grenze: videogrenze,
        binaer: true,
        [
          '-nostdin',
          '-hide_banner',
          '-loglevel',
          'error',
          '-i',
          datei.path,
          if (hoechstensSekunden > 0) ...['-t', '$hoechstensSekunden'],
          // Nur der Ton, gemischt auf einen Kanal, umgerechnet auf 16 kHz.
          '-vn',
          '-ac',
          '1',
          '-ar',
          '$whisperTonrate',
          '-f',
          's16le',
          '-',
        ],
      );
      if (r == null || r.exitCode != 0) return null;
      final bytes = r.stdout as List<int>;
      return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  /// [anzahl] Bilder gleichmässig über die ganze Länge von [datei], als
  /// JPEG mit höchstens [maxKante] Punkten an der langen Seite – für die
  /// Live-Effekte (#542). `null`, wenn sich das Video nicht lesen lässt.
  ///
  /// **Ein Aufruf für alle Bilder.** [videoThumbnail] je Bild hiesse je
  /// zwei Prozesse (Länge und Bild), bei 90 Bildern eines Abprallers gut
  /// zwanzig Sekunden; so dekodiert ffmpeg das Video einmal durch. Der
  /// Filter `fps` nimmt dabei das Bild, das der gewünschten Stelle am
  /// nächsten liegt. Gedreht wird nach den Metadaten (ffmpeg tut es von
  /// selbst), die Bilder stehen also aufrecht.
  static Future<List<Uint8List>?> videobilder(
    File datei, {
    required int anzahl,
    int maxKante = 1920,
  }) async {
    if (anzahl < 1) return null;
    final werkzeug = await aufruf('ffmpeg');
    if (werkzeug == null) return null;
    final dauer = await videoDauer(datei);
    if (dauer == null) return null;
    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('pv_videobilder_');
      final r = await laufeBegrenzt(werkzeug, grenze: videogrenze, [
        '-nostdin',
        '-v',
        'error',
        '-y',
        '-i',
        datei.path,
        '-vf',
        'fps=${(anzahl / dauer).toStringAsFixed(6)},'
            "scale='min($maxKante,iw)':'min($maxKante,ih)'"
            ':force_original_aspect_ratio=decrease',
        '-frames:v',
        '$anzahl',
        '-q:v',
        '2',
        p.join(temp.path, 'b%04d.jpg'),
      ]);
      if (r == null || r.exitCode != 0) return null;
      final dateien = temp.listSync().whereType<File>().where((d) {
        return d.path.endsWith('.jpg');
      }).toList()..sort((a, b) => a.path.compareTo(b.path));
      if (dateien.isEmpty) return null;
      return [for (final d in dateien) await d.readAsBytes()];
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Videolänge in Sekunden über ffprobe (Teil von ffmpeg).
  static Future<double?> videoDauer(File datei) async {
    final werkzeug = await aufruf('ffprobe');
    if (werkzeug == null) return null;
    try {
      final r = await laufeBegrenzt(werkzeug, grenze: auskunftsgrenze, [
        '-v',
        'error',
        '-show_entries',
        'format=duration',
        '-of',
        'default=noprint_wrappers=1:nokey=1',
        datei.path,
      ]);
      if (r == null || r.exitCode != 0) return null;
      final d = double.tryParse((r.stdout as String).trim());
      return (d != null && d > 0) ? d : null;
    } catch (_) {
      return null;
    }
  }

  /// Schneidet [datei] verlustfrei zwischen [startSekunden] und
  /// [endSekunden] – ohne Neukodierung (`-c copy`), entspricht damit dem
  /// nicht-destruktiven Verhalten unter macOS.
  static Future<bool> trimVideo(
    File datei, {
    required double startSekunden,
    required double endSekunden,
    required String zielPfad,
  }) async {
    final werkzeug = await aufruf('ffmpeg');
    if (werkzeug == null) return false;
    if (endSekunden <= startSekunden) return false;
    try {
      final r = await laufeBegrenzt(werkzeug, grenze: videogrenze, [
        '-y',
        '-ss',
        startSekunden.toStringAsFixed(3),
        '-to',
        endSekunden.toStringAsFixed(3),
        '-i',
        datei.path,
        '-c',
        'copy',
        zielPfad,
      ]);
      return r != null && r.exitCode == 0 && await File(zielPfad).exists();
    } catch (_) {
      return false;
    }
  }
}

class _SkalierAuftrag {
  final Uint8List bytes;
  final int maxDimension;
  final int quality;

  /// Die RAW-Datei, deren Korrekturdaten angewendet werden, oder `null`.
  final String? korrekturQuelle;

  /// Ob die Lage aus dem EXIF anzuwenden ist. Nur für Dateien, die Dart
  /// selbst liest: dcraw_emu und heif-dec liefern ihr Bild schon gedreht.
  final bool drehen;

  /// Eine Lage von aussen (1 bis 8) – für das JPEG in einer Rohdatei, das
  /// so liegt wie der Sensor und dessen Lage im Kopf der Rohdatei steht.
  final int? ausrichtung;

  /// PNG statt JPEG in [quality] (#681).
  final bool png;
  const _SkalierAuftrag(
    this.bytes,
    this.maxDimension,
    this.quality, {
    this.korrekturQuelle,
    this.drehen = false,
    this.ausrichtung,
    this.png = false,
  });
}

/// Top-Level-Funktion für [berechne] – verkleinert auf die längste Kante
/// und kodiert als JPEG, mit [_SkalierAuftrag.png] als PNG.
Uint8List? _skaliereUndKodiere(_SkalierAuftrag a) {
  final gelesen = img.decodeImage(a.bytes);
  if (gelesen == null) return null;
  // Das Farbprofil gleich festhalten: Apple legt ProRAW-Vorschauen in
  // Display P3 ab, und ohne Profil sähen sie blass aus.
  final profil = gelesen.iccProfile;
  final lage = a.ausrichtung;
  final img.Image bild;
  if (lage != null) {
    gelesen.exif.imageIfd.orientation = lage;
    bild = img.bakeOrientation(gelesen);
  } else {
    bild = a.drehen ? img.bakeOrientation(gelesen) : gelesen;
  }
  final laengsteKante = bild.width > bild.height ? bild.width : bild.height;
  final fertig = laengsteKante > a.maxDimension
      ? img.copyResize(
          bild,
          width: bild.width >= bild.height ? a.maxDimension : null,
          height: bild.height > bild.width ? a.maxDimension : null,
          interpolation: img.Interpolation.average,
        )
      : bild;
  // Nach dem Verkleinern entzerren: Die Kurve hängt am Radius in halben
  // Diagonalen, nicht an Pixeln, und so rechnet es ein Bruchteil der
  // Punkte.
  final quelle = a.korrekturQuelle;
  final verzeichnung = quelle == null
      ? null
      : leseSonyVerzeichnung(File(quelle).readAsBytesSync());
  final ausgabe = verzeichnung == null
      ? fertig
      : entzerre(fertig, verzeichnung);
  // Ohne Beipackzettel: `encodeJpg` schriebe den gelesenen EXIF-Anhang
  // wieder hinaus, samt Aufnahmeort. Wer gewandelte Bytes bekommt – der
  // Datenschutzexport, das Fotobuch –, verlässt sich darauf, dass nichts
  // davon mitkommt. heif-dec etwa reicht das EXIF einer HEIC weiter.
  ausgabe.exif = img.ExifData();
  ausgabe.iccProfile ??= profil;
  if (a.png) {
    // Schnell gepackt wie bei libvips; acht Bit genügen dem Dekoder, der
    // es danach liest (siehe verlustfreiesZwischenbild).
    final achtBit = ausgabe.bitsPerChannel > 8
        ? ausgabe.convert(format: img.Format.uint8)
        : ausgabe;
    achtBit.iccProfile ??= ausgabe.iccProfile;
    return Uint8List.fromList(img.encodePng(achtBit, level: 1));
  }
  return Uint8List.fromList(img.encodeJpg(ausgabe, quality: a.quality));
}
