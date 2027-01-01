import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'raw_praezision.dart';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:uuid/uuid.dart';
import 'package:image/image.dart' as img;

import 'package:kern/db/database.dart';
import 'package:kern/services/bildzuschnitt.dart';
import '../state/library_state.dart';
import 'develop_render.dart';
import 'entwicklung_aus_original.dart';
import 'export_naming.dart';
import 'fotobuch.dart' show jpegOhneBeipackzettel;
import 'wasserzeichen_einrechnen.dart';
import 'native_image_converter.dart';
import 'tiff16_export.dart';
import 'package:kern/services/storage_paths.dart';
import 'package:kern/services/jpeg_angaben.dart';
import 'package:kern/services/textstellen.dart';
import '../l10n/app_localizations.dart';
import 'package:kern/services/xmp_regionen.dart';
import 'xmp_writer.dart';
import 'package:kern/services/xmp_einmischen.dart';
import 'farbverwaltung.dart';
import 'package:farbverwaltung/farbverwaltung.dart' show FarbprofilFehler;
import 'package:kern/services/jpeg_icc.dart';
import 'package:kern/services/wasserzeichen.dart';
import 'package:kern/services/gesichterwahl.dart';
import 'package:kern/services/gain_map.dart' show jpegHatGainMap;
import 'package:kern/db/rasterzeile.dart' show hdrFassung;
export 'package:kern/services/gesichterwahl.dart' show Gesichterwahl;

/// Größe und Format, in denen exportiert wird.
///
/// [Exportgroesse.original] kopiert die Datei unverändert – der bisherige
/// und weiterhin voreingestellte Fall, und der einzige, der RAW, Videos und
/// alle übrigen Formate unangetastet lässt. Die übrigen Stufen rendern nach
/// JPEG mit begrenzter langer Kante, für Versand und Hochladen.
///
/// Bewusst eine feste, kurze Liste statt frei benannter Voreinstellungen:
/// Die drei Grössen decken die üblichen Fälle ab, und eine Verwaltung
/// eigener Voreinstellungen wäre ein eigenes Stück Oberfläche.
enum Exportgroesse {
  original(null),
  raw16(null),

  /// Volle Auflösung, 16 Bit je Kanal, mit Entwicklung (#788) – nur, wo
  /// Core Image rechnet ([tiff16MitEntwicklungMoeglich]).
  tiff16(null),
  gross(4096),
  web(2048),
  email(1024);

  const Exportgroesse(this.maxKante);
  final int? maxKante;
}

/// Die Beschriftung einer Ausgabegrösse in der Oberflächensprache.
///
/// Wie beim Modellkatalog steht sie nicht im Enum selbst: Enum-Werte sind
/// `const`, ein übersetzter Text braucht den Kontext. Und zwei Fassungen
/// desselben Textes – eine hier, eine in den Sprachdateien – laufen
/// verlässlich auseinander.
String exportgroesseBezeichnung(AppTexte t, Exportgroesse g) => switch (g) {
  Exportgroesse.original => t.exportOriginal,
  Exportgroesse.raw16 => t.exportRaw16,
  Exportgroesse.tiff16 => t.exportTiff16,
  Exportgroesse.gross => t.exportGross,
  Exportgroesse.web => t.exportWeb,
  Exportgroesse.email => t.exportEmail,
};

/// Die Erklärung unter dem Namen einer Ausgabegrösse – eine Stelle für den
/// Exportdialog und die Mehrfachwahl. „Unverändert, mit XMP daneben“ gilt
/// nur für das Original; das 16-Bit-TIFF aus dem RAW ist eine neue Datei.
String exportgroesseText(AppTexte t, Exportgroesse g) => switch (g) {
  Exportgroesse.original => t.exportUnveraendert,
  Exportgroesse.raw16 => t.exportRaw16Text,
  Exportgroesse.tiff16 => t.exportTiff16Text,
  Exportgroesse.gross ||
  Exportgroesse.web ||
  Exportgroesse.email => t.exportJpegKante(g.maxKante!),
};

/// Alles, was ein Export-Lauf über die Ausgabe wissen muss.
///
/// Steht zwischen den beiden Wegen, auf denen ein Export ausgelöst werden
/// kann: der schnellen Auswahl einer der vier festen [Exportgroesse]n und
/// einer gespeicherten Voreinstellung aus der Datenbank. Der Dienst kennt
/// nur noch dieses eine Gebilde – sonst müsste jede neue Einstellung an
/// zwei Stellen durchgereicht werden.
class Exportvorgabe {
  /// Nach JPEG rendern statt die Datei zu kopieren.
  ///
  /// Ohne das bleibt die Datei Bit für Bit, wie sie ist – der einzige Weg,
  /// der RAW, Videos und alles Übrige unangetastet lässt.
  final bool nachJpeg;
  final bool raw16;

  /// Gerendert als 16-Bit-TIFF statt als JPEG (#788): in der Zielgrösse,
  /// mit Entwicklung, Zuschnitt und Masken, Aufnahmeangaben, Wasserzeichen
  /// und im Ausgabeprofil – was der JPEG-Weg auch tut, nur ohne die
  /// Rundung auf 8 Bit und ohne JPEG-Verlust. Nur mit [nachJpeg], nicht
  /// beim Datenschutzexport; [qualitaet] gilt dafür nicht.
  ///
  /// Anders als [raw16]: Das ist die Entwicklung des Systems ohne die
  /// Regler, nur für RAW, und unverändert ohne Zeichen und Angaben.
  final bool tiff16;

  /// Längere Bildkante in Pixeln, `null` = nicht begrenzen. Ohne
  /// [nachJpeg] ohne Bedeutung.
  final int? maxKante;

  final double qualitaet;

  /// Siehe `export_naming.dart`. Der Vorgabewert übernimmt den bisherigen
  /// Dateinamen unverändert.
  final String namensmuster;

  /// Die `.xmp`-Beistelldatei mitschreiben.
  final bool xmpDaneben;

  /// Entfernt eingebettete Metadaten durch Neurendern und unterdrückt die
  /// XMP-Beilage. [gesichterVerdecken] nutzt die lokal gespeicherten
  /// Gesichtsrechtecke; es findet kein Upload und keine neue Analyse statt.
  final bool metadatenEntfernen;
  final bool gesichterVerdecken;

  /// Welche Gesichter [gesichterVerdecken] meint (#604); Vorgabe: alle.
  /// Kennzeichen werden immer verdeckt.
  final Gesichterwahl gesichterwahl;

  /// Ob der Ort mit hinausgeht – in der Datei **und** in der XMP-Beilage,
  /// immer in beiden oder in keiner (BEA-128).
  ///
  /// Vorher schrieb der Grössenexport ein JPEG ohne Ort und legte eine
  /// Beilage mit GPS daneben: Wer nur die Bilder weitergab, behielt den
  /// Ort für sich, wer den Ordner weitergab, nicht – ohne es zu sehen.
  ///
  /// Ohne Angabe gilt, was die Datei selbst tut: Eine unverändert kopierte
  /// Datei trägt ihren Ort ohnehin, ein gerendertes Bild bekommt keinen
  /// (siehe `mitAufnahmeangaben`). Eine gespeicherte Vorgabe mit „Nach
  /// JPEG rendern“ sagt es selbst (Schalter „Ort mitgeben“,
  /// `ExportPresets.ortMitgeben`). Der Datenschutzexport gibt nie einen
  /// Ort mit. Was sich nicht wandeln lässt (etwa ein Video), geht auch bei
  /// einer Grössenvorgabe unverändert hinaus – mit dem Ort, den die Datei
  /// selbst trägt; die Beilage folgt trotzdem dieser Einstellung.
  final bool ortMitgeben;

  /// Das Wasserzeichen, das in jedes gerenderte Bild eingerechnet wird
  /// (#497); `null` = keines.
  ///
  /// **Nur beim Rendern.** Eine Vorgabe ohne [nachJpeg] verspricht, die
  /// Datei Bit für Bit zu kopieren – RAW, Videos und alles Übrige
  /// unangetastet. Ein Wasserzeichen dort hiesse entweder, das Versprechen
  /// stillschweigend zu brechen (aus „Originale“ würden JPEGs), oder es für
  /// alles, was sich nicht wandeln lässt, doch wieder ohne Zeichen
  /// hinauszugeben. Beides überrascht. Deshalb gilt es nur zusammen mit
  /// [nachJpeg]; der Editor sperrt den Schalter ohne „Nach JPEG rendern“
  /// und sagt warum (`wasserzeichenNurGerendert`).
  ///
  /// Was sich auch mit [nachJpeg] nicht rendern lässt – ein Video, ein
  /// Bild, dessen Umwandlung scheitert –, geht bei einer Vorgabe mit
  /// Wasserzeichen **nicht** unverändert hinaus, sondern wird ausgelassen
  /// und gezählt ([WasserzeichenNichtMoeglich]), wie beim
  /// Datenschutzexport: Wer ein Zeichen einstellt, will kein Bild ohne
  /// hinausgeben.
  final Wasserzeichen? wasserzeichen;

  /// Fotos mit Gain Map bleiben im gerenderten JPEG HDR (#669), Schalter
  /// „HDR erhalten“.
  ///
  /// Nur, wo zwischen Wandler und Datei nichts mehr neu kodiert: ohne
  /// Wasserzeichen, ohne Datenschutz, ohne verdeckte Gesichter – und beim
  /// Export nur mit dem Ausgabeprofil „Original“ und nur ohne Entwicklung
  /// und Restaurierung (siehe `hdrFassung`). Jedes Neukodieren dekodiert
  /// das Basisbild allein, und die Gain Map fiele weg. Wo es nicht geht,
  /// wird wie bisher gerendert.
  final bool mitHdr;

  const Exportvorgabe({
    this.nachJpeg = false,
    this.raw16 = false,
    bool tiff16 = false,
    this.maxKante,
    this.qualitaet = 0.9,
    this.namensmuster = '{name}',
    this.xmpDaneben = true,
    this.metadatenEntfernen = false,
    this.gesichterVerdecken = false,
    this.gesichterwahl = const Gesichterwahl.alle(),
    bool? ortMitgeben,
    Wasserzeichen? wasserzeichen,
    bool mitHdr = false,
  }) : ortMitgeben =
           !metadatenEntfernen && (ortMitgeben ?? (!nachJpeg && !raw16)),
       tiff16 = tiff16 && nachJpeg && !raw16 && !metadatenEntfernen,
       wasserzeichen = nachJpeg && !raw16 ? wasserzeichen : null,
       mitHdr =
           mitHdr &&
           nachJpeg &&
           !raw16 &&
           !tiff16 &&
           !metadatenEntfernen &&
           !gesichterVerdecken &&
           wasserzeichen == null;

  /// Die Entsprechung einer der vier festen Grössen – damit der schnelle
  /// Weg und der Voreinstellungs-Weg denselben Code durchlaufen.
  factory Exportvorgabe.ausGroesse(Exportgroesse g, {bool mitHdr = false}) =>
      Exportvorgabe(
        nachJpeg: g.maxKante != null || g == Exportgroesse.tiff16,
        maxKante: g.maxKante,
        raw16: g == Exportgroesse.raw16,
        tiff16: g == Exportgroesse.tiff16,
        mitHdr: mitHdr,
      );

  factory Exportvorgabe.datenschutz({
    Gesichterwahl gesichter = const Gesichterwahl.alle(),
  }) => Exportvorgabe(
    nachJpeg: true,
    maxKante: 2048,
    qualitaet: 0.9,
    xmpDaneben: false,
    metadatenEntfernen: true,
    gesichterVerdecken: true,
    gesichterwahl: gesichter,
    ortMitgeben: false,
  );

  /// Der Schalter „Ort mitgeben“ gilt nur für eine gerenderte Vorgabe: Eine
  /// unverändert kopierte Datei behält ihren Ort, und die Beilage folgt
  /// ihr – sonst ginge der Ort in der Datei hinaus und fehlte nur daneben.
  ///
  /// Das Wasserzeichen ebenso nur beim Rendern (siehe [wasserzeichen]);
  /// eine Vorgabe von vor Schema 104 hat keines.
  factory Exportvorgabe.ausPreset(ExportPresetData p, {bool mitHdr = false}) =>
      Exportvorgabe(
        nachJpeg: p.nachJpeg,
        tiff16: p.format == exportformatTiff16,
        maxKante: p.maxKante,
        qualitaet: p.qualitaet,
        namensmuster: p.namensmuster,
        xmpDaneben: p.xmpDaneben,
        ortMitgeben: p.nachJpeg ? p.ortMitgeben : null,
        wasserzeichen: p.nachJpeg ? vorgabeWasserzeichen(p) : null,
        mitHdr: mitHdr,
      );
}

/// `ExportPresets.format` einer Vorgabe, die als 16-Bit-TIFF mit
/// Entwicklung hinausgeht (#788). `NULL` ist JPEG.
const exportformatTiff16 = 'tiff16';

/// Ob dieses System das 16-Bit-TIFF mit Entwicklung rechnen kann (#788):
/// nur über Core Image. Der Shader unter Linux und Windows rechnet mit
/// 8 Bit (#681) – dort gibt es das Format nicht zur Wahl, und eine
/// gespeicherte Vorgabe damit lässt sich nicht ausführen.
bool get tiff16MitEntwicklungMoeglich => !DevelopRender.istMassgeblich;

/// Das gespeicherte Wasserzeichen einer Vorgabe – `null`, wenn sie keines
/// hat oder es nichts Einrechenbares beschreibt (ein leerer Text, ein
/// Logo, das fehlt).
Wasserzeichen? vorgabeWasserzeichen(ExportPresetData p) {
  final w = Wasserzeichen.ausKodiert(p.wasserzeichen);
  return w != null && w.vollstaendig ? w : null;
}

/// Eine Aufnahme, deren Metadaten sich nicht entfernen lassen.
///
/// Der Datenschutzexport streift die Metadaten ab, indem er das Bild **neu
/// rendert**. Was sich nicht rendern lässt – jedes Video, und jedes Bild,
/// dessen Umwandlung scheitert –, kann diesen Weg nicht gehen.
///
/// Vorher wurde in diesem Fall die Originaldatei kopiert. Bei einer
/// Grössenvorgabe ist das freundlich: „nichts auslassen, nur weil eine
/// Vorgabe nicht anwendbar ist". Bei einer **Zusage** kehrt sich derselbe
/// Satz um – aus „nichts auslassen" wird „alles preisgeben, was wir nicht
/// verarbeiten können". Ein Video trägt Ort, Gerät und Zeit im Behälter;
/// der Export hiess „ohne EXIF, GPS oder XMP" und lieferte alles davon aus.
///
/// Deshalb: auslassen und benennen, statt durchreichen und schweigen.
class DatenschutzNichtMoeglich implements Exception {
  const DatenschutzNichtMoeglich(this.dateiname);

  /// Der Name, unter dem der Nutzer die Aufnahme wiedererkennt.
  final String dateiname;

  // Wie die uebrigen Ausnahmen im Haus: Klassenname und Felder, kein Satz.
  // Ein Satz waere hier doppelt falsch - er sieht fuer
  // `keine_festen_texte_test` wie Oberflaechentext aus, und angezeigt wird
  // ohnehin `datenschutzAusgelassen`, nicht diese Zeile.
  @override
  String toString() => 'DatenschutzNichtMoeglich($dateiname)';
}

/// Eine Aufnahme, in die sich das Wasserzeichen einer Vorgabe nicht
/// einrechnen lässt – ein Video, ein Bild, dessen Umwandlung scheitert,
/// ein Zeichen, das sich nicht lesen lässt (#497).
///
/// Dieselbe Abwägung wie bei [DatenschutzNichtMoeglich]: Bei einer reinen
/// Grössenvorgabe geht so etwas unverändert hinaus. Wer aber ein Zeichen
/// einstellt, will damit gerade verhindern, dass ein Bild ohne seinen
/// Namen weitergegeben wird – also auslassen und zählen statt durchreichen.
class WasserzeichenNichtMoeglich implements Exception {
  const WasserzeichenNichtMoeglich(this.dateiname);

  final String dateiname;

  @override
  String toString() => 'WasserzeichenNichtMoeglich($dateiname)';
}

/// Eine Aufnahme aus einer Privatzone (#542), aus der sich der Ort nicht
/// entfernen lässt – ein Video, ein Bild, dessen Umwandlung scheitert.
///
/// Dieselbe Abwägung wie bei [DatenschutzNichtMoeglich]: Die Privatzone
/// verspricht, dass der Ort beim Weitergeben fehlt. Was sich nur samt Ort
/// kopieren liesse, wird ausgelassen und gezählt.
class OrtNichtEntfernbar implements Exception {
  const OrtNichtEntfernbar(this.dateiname);

  final String dateiname;

  @override
  String toString() => 'OrtNichtEntfernbar($dateiname)';
}

/// Exportiert Original-Dateien aus der verwalteten Bibliothek zurück in
/// einen normalen Ordner – z.B. um ein Foto extern weiterzubearbeiten oder zu
/// teilen. Bewusst von [BackupService] getrennt: ein Backup sichert die
/// GESAMTE Bibliothek (inkl. Metadaten-Export, Delta-Abgleich), ein Export
/// legt gezielt einzelne Original-Dateien an einem frei gewählten Ort ab.
/// Ein Export, den der Nutzer abgebrochen hat, ehe diese Aufnahme fertig
/// war (#659). Von ihr bleibt am Zielort nichts liegen.
class ExportAbgebrochen implements Exception {
  const ExportAbgebrochen();

  @override
  String toString() => 'ExportAbgebrochen';
}

/// Die Namen, die ein Export-Lauf im Zielordner schon vergeben hat (#659).
///
/// Ob ein Name frei ist, prüft [ExportService.exportAsset] am Zielort; die
/// Datei entsteht aber erst danach. Exportieren mehrere Aufnahmen
/// nebeneinander, fänden zwei gleichnamige denselben freien Namen, und die
/// zweite überschriebe die erste. Wer hier einträgt, hält den Namen fest,
/// bis der Lauf endet. Gross und klein zählen gleich, wie unter macOS und
/// Windows im Dateisystem.
class Zielnamen {
  final _vergeben = <String>{};

  bool vergeben(String pfad) => _vergeben.contains(pfad.toLowerCase());

  void vergib(String pfad) => _vergeben.add(pfad.toLowerCase());
}

class ExportService {
  const ExportService(this._paths, {this._library});

  final StoragePaths _paths;
  final LibraryState? _library;

  /// Liefert die tatsächliche Quelldatei eines Assets – gesperrte
  /// (verschlüsselte) Assets werden dafür einmalig über
  /// [LibraryState.decryptForViewing] entschlüsselt (dafür muss [library]
  /// beim Erzeugen übergeben worden sein und der gesperrte Ordner für diese
  /// Sitzung bereits entsperrt sein). Gemeinsam genutzt von [exportAsset]
  /// (Kopie in einen Ordner) und dem nativen Teilen-Dialog in
  /// AssetViewerScreen (Kopie an eine andere App wie Mail/AirDrop).
  Future<File> resolveSourceFile(AssetData asset) =>
      _dateiZu(asset, asset.relativePath);

  /// [asset] mit den Angaben, nach denen es hinausgeht – bei einer
  /// gesperrten Aufnahme Name, Zeit und Kamera aus dem Tresor statt
  /// „Private Aufnahme“ (BEA-132, siehe
  /// [LibraryState.mitEchtenNamensangaben]).
  Future<AssetData> benannt(AssetData asset) async =>
      asset.isLocked && _library != null
      ? await _library.mitEchtenNamensangaben(asset)
      : asset;

  /// Ob [asset] in einer Privatzone der Bibliothek liegt (#542) – die
  /// Entscheidung trifft der Kern (`AppDatabase.inPrivatzone`), dieselbe
  /// wie auf dem Server. Ohne Bibliothek (Prüfstände) nie.
  Future<bool> imPrivatzone(AssetData asset) async =>
      _library != null && await _library.db.inPrivatzone(asset);

  /// Die Datei, die beim Weitergeben von [asset] hinausgeht (Teilen-Dialog,
  /// Paket zum sicheren Teilen), und ihr Name: das Original – liegt die
  /// Aufnahme in einer Privatzone (#542), ein Export ohne Ort in den
  /// Ordner, den [ordner] erst dann anlegt (siehe [exportAsset]). Wirft
  /// [OrtNichtEntfernbar] für ein Video darin.
  Future<({File datei, String name, bool ohneOrt})> zumWeitergeben(
    AssetData asset,
    Future<Directory> Function() ordner,
  ) async {
    if (!await imPrivatzone(asset)) {
      return (
        datei: await resolveSourceFile(asset),
        name: (await benannt(asset)).originalFileName,
        ohneOrt: false,
      );
    }
    final ziel = await ordner();
    final name = await exportAsset(
      asset,
      ziel.path,
      vorgabe: const Exportvorgabe(xmpDaneben: false),
    );
    return (datei: File(p.join(ziel.path, name)), name: name, ohneOrt: true);
  }

  /// [quelle] als JPEG mit Gain Map und den Aufnahmeangaben, fertig zum
  /// Schreiben (#669); `null`, wenn es so nicht geht – dann rendert der
  /// Export wie bisher, in SDR.
  ///
  /// Ein Ausgabeprofil rechnet das JPEG in Dart um und kodiert dabei nur
  /// das Basisbild neu; deshalb nur mit „Original“ (dem Display-P3 des
  /// Wandlers). Die Aufnahmeangaben ersetzen den EXIF-Block, den Core
  /// Image vor das MPF setzt; die Abstände darin zählen ab dem MPF und
  /// bleiben so gültig. Ob die Gain Map danach noch zu finden ist, wird
  /// nachgesehen, statt es anzunehmen.
  Future<Uint8List?> _mitGainMap(
    AssetData asset,
    File quelle,
    Exportvorgabe v, {
    required bool mitOrt,
  }) async {
    final farbe = await Farbverwaltung.fuer(_paths);
    if (await farbe.exportziel() != null) return null;
    final roh = await NativeImageConverter.convertToJpegMitGainMap(
      quelle,
      maxDimension: v.maxKante,
      quality: v.qualitaet,
    );
    if (roh == null) return null;
    final fertig = mitAufnahmeangaben(roh, asset, mitOrt: mitOrt);
    return await jpegHatGainMap(fertig) ? fertig : null;
  }

  Future<File> _dateiZu(AssetData asset, String relativ) async {
    return asset.isLocked && _library != null
        ? await _library.decryptForViewing(relativ)
        : await _paths.bereit(relativ);
  }

  /// Exportiert die Originaldatei eines Assets in [destinationDir] und gibt
  /// den verwendeten Dateinamen zurück (bei einer Namenskollision am
  /// Zielort mit angehängter Nummerierung). Legt zusätzlich eine
  /// `.xmp`-Sidecar-Datei mit den Metadaten daneben (siehe xmp_writer.dart)
  /// – anders als beim Bulk-Export/Backup werden hier bewusst AUCH gesperrte
  /// Assets mit einbezogen: der Nutzer hat das Entschlüsseln/Exportieren an
  /// dieser Stelle bereits aktiv angestoßen (siehe [resolveSourceFile]).
  ///
  /// Mit [groesse] ungleich [Exportgroesse.original] wird das Foto nach JPEG
  /// gerendert. Videos und alles, was sich nicht konvertieren lässt, werden
  /// dabei kopiert statt übersprungen – ein Export soll nichts auslassen,
  /// nur weil eine Grössenvorgabe darauf nicht anwendbar ist. Ein
  /// geschnittenes oder bearbeitetes Video geht dabei so hinaus, wie man es
  /// sieht (#542), „Original“ bleibt die unveränderte Datei.
  /// [nummer] ist die laufende Nummer innerhalb des Export-Laufs (ab 1) und
  /// wird nur gebraucht, wenn das Namensmuster `{nr}` enthält.
  ///
  /// Für einen Lauf mit mehreren Aufnahmen nebeneinander (#659, siehe
  /// `Exportlauf`): [zielnamen] hält vergebene Namen fest, und sagt
  /// [abgebrochen] ja, endet der Export mit [ExportAbgebrochen], ohne am
  /// Zielort etwas zu hinterlassen.
  ///
  /// [nurGespeicherteFassung] hört, wenn ein entwickeltes Foto grösser
  /// hinausgehen sollte, als seine gespeicherte Entwicklung ist, sich aber
  /// nicht aus dem Original rechnen liess (#788) – es kam dann in der
  /// gespeicherten Fassung.
  Future<String> exportAsset(
    AssetData asset,
    String destinationDir, {
    Exportgroesse groesse = Exportgroesse.original,
    Exportvorgabe? vorgabe,
    int nummer = 1,
    Zielnamen? zielnamen,
    bool Function()? abgebrochen,
    void Function()? nurGespeicherteFassung,
  }) async {
    if (abgebrochen?.call() ?? false) throw const ExportAbgebrochen();
    final v = vorgabe ?? Exportvorgabe.ausGroesse(groesse);
    final sourceFile = await resolveSourceFile(asset);
    // **Privatzone (#542).** Liegt die Aufnahme in einer, geht der Ort
    // nicht mit – auch nicht mit „Ort mitgeben“. Ein Foto, das sonst Bit
    // für Bit kopiert würde, wird dafür gerendert wie mit „Nach JPEG“ (in
    // voller Grösse, mit Aufnahmezeit und Kamera); das Original trüge den
    // Ort im EXIF. Ein Video bleibt liegen ([OrtNichtEntfernbar]).
    final privat = await imPrivatzone(asset);
    final mitOrt = v.ortMitgeben && !privat;

    // `maxDimension: null` heisst für den nativen Wandler „nicht
    // begrenzen" – so lässt sich auch in voller Auflösung nach JPEG
    // rendern, was mit der alten Aufzählung nicht ging.
    if (v.raw16 &&
        (v.nachJpeg ||
            v.metadatenEntfernen ||
            v.gesichterVerdecken ||
            asset.type != 'IMAGE')) {
      throw const FormatException('pv_raw16_vorgabe');
    }
    // Die 16-Bit-Fassung kommt vom RAW-Werkzeug des Systems und kann den
    // Ort in ihren TIFF-Angaben tragen; sie lässt sich hier nicht säubern.
    if (privat && v.raw16) throw OrtNichtEntfernbar(asset.originalFileName);
    // Eine gespeicherte Vorgabe kommt auch auf ein System, das kein
    // 16-Bit-TIFF mit Entwicklung rechnen kann; dort lieber auslassen als
    // stillschweigend ein JPEG oder das Original schreiben.
    if (v.tiff16 && !tiff16MitEntwicklungMoeglich) {
      throw const FormatException('pv_tiff16_nicht_hier');
    }
    Uint8List? gerendert;
    // Trägt schon alles, was hinausgeht (#669), siehe [_mitGainMap].
    var mitGainMap = false;
    if (v.raw16) gerendert = await RawPraezision.entwickle(sourceFile);
    if (v.tiff16 && asset.type == 'IMAGE') {
      gerendert = await _alsTiff16(
        asset,
        sourceFile,
        v,
        mitOrt: mitOrt,
        nurGespeicherteFassung: nurGespeicherteFassung,
        abgebrochen: abgebrochen,
      );
    } else if ((v.nachJpeg || v.metadatenEntfernen || privat) &&
        asset.type == 'IMAGE') {
      // **Gerendert wird, was man sieht** (#212): restauriert, sonst
      // entwickelt, sonst das Original – wie beim Herunterladen als JPEG
      // im Browser und auf dem Telefon. Kopiert wird weiterhin das
      // Original.
      //
      // **Entwickelt in der Zielgrösse** (#788): Die gespeicherte
      // Entwicklung ist höchstens 4096 px gross. Bis 3.91 kam ein
      // entwickeltes 45-MP-RAW deshalb auch mit „volle Auflösung“ mit
      // einem Viertel der Punkte heraus. Wird der Export grösser als sie,
      // rechnet er die Entwicklung aus dem Original, mit denselben Reglern
      // und Masken. Eine Restaurierung geht weiter vor.
      if (asset.restoredRelativePath == null &&
          asset.developedRelativePath != null) {
        gerendert = await _entwicklungAusOriginal(
          asset,
          sourceFile,
          v,
          nurGespeicherteFassung: nurGespeicherteFassung,
          abgebrochen: abgebrochen,
        );
      }
      if (gerendert == null) {
        final bearbeitet =
            asset.restoredRelativePath ?? asset.developedRelativePath;
        final renderQuelle = bearbeitet == null
            ? sourceFile
            : await _dateiZu(asset, bearbeitet);
        // HDR erhalten (#669): nur ohne Entwicklung und Restaurierung,
        // siehe [hdrFassung] – der Weg darüber kommt hier nie an.
        if (v.mitHdr && hdrFassung(asset)) {
          gerendert = await _mitGainMap(asset, renderQuelle, v, mitOrt: mitOrt);
          mitGainMap = gerendert != null;
        }
        gerendert ??= await NativeImageConverter.convertToJpegBytes(
          renderQuelle,
          maxDimension: v.maxKante,
          quality: v.qualitaet,
          // Die bearbeitete Fassung ist schon entzerrt.
          objektivkorrektur: bearbeitet == null,
        );
      }
      if (gerendert != null) {
        final boxes = await _zuVerdecken(asset, v);
        if (boxes.isNotEmpty) {
          gerendert = await compute(verdeckeGesichter, (
            bytes: gerendert,
            boxen: boxes,
          ));
        }
      }
    }

    // Das 16-Bit-TIFF hat Farbraum, Zeichen und Angaben schon
    // ([_alsTiff16]), das JPEG mit Gain Map ebenso ([_mitGainMap]); alles
    // Weitere hier ist gewöhnliches JPEG.
    if (gerendert != null && !v.raw16 && !v.tiff16 && !mitGainMap) {
      final farbe = await Farbverwaltung.fuer(_paths);
      if (v.wasserzeichen case final zeichen?) {
        // Das Wasserzeichen im selben Durchgang wie die Farbumrechnung:
        // eingerechnet in das Bild, wie es hinausgeht, ein Logo umgerechnet
        // in den Ausgabefarbraum – und nur einmal neu kodiert. Vor den
        // Aufnahmeangaben, weil das Einrechnen neu kodiert.
        try {
          gerendert = await exportiereMitWasserzeichen(
            farbe,
            gerendert,
            zeichen,
            datenschutz: v.metadatenEntfernen,
            qualitaet: (v.qualitaet * 100).round(),
          );
        } on FarbprofilFehler {
          // Wie ohne Zeichen: ein Fehler der Umrechnung, nicht des Zeichens.
          rethrow;
        } catch (_) {
          throw WasserzeichenNichtMoeglich(asset.originalFileName);
        }
      } else {
        gerendert = await farbe.exportiere(
          gerendert,
          datenschutz: v.metadatenEntfernen,
        );
      }
      if (!v.metadatenEntfernen) {
        gerendert = mitAufnahmeangaben(gerendert, asset, mitOrt: mitOrt);
      }
    }

    // Der Datenschutzexport verspricht ein JPEG ohne EXIF. Der Wandler
    // unter macOS (ImageIO) legt beim Kodieren trotzdem einen EXIF-Block
    // (Farbraum, Bildmasse) und einen leeren IPTC-Block an (BEA-139).
    // Beides fällt hier weg, auf jedem System gleich; das Farbprofil
    // bleibt.
    if (gerendert != null && !v.raw16 && v.metadatenEntfernen) {
      gerendert = jpegOhneBeipackzettel(gerendert);
    }

    // **Der Riegel vor dem Kopieren.** Ab hier gilt: Wurde nichts
    // gerendert, wird die Originaldatei kopiert. Genau das darf der
    // Datenschutzexport nicht – siehe [DatenschutzNichtMoeglich]. Der
    // Abbruch steht VOR dem Anlegen der Zieldatei, damit am Zielort keine
    // halbe Kopie zurückbleibt, die aussieht wie ein Ergebnis.
    if (v.metadatenEntfernen && gerendert == null) {
      throw DatenschutzNichtMoeglich(asset.originalFileName);
    }
    // Derselbe Riegel für das Wasserzeichen: Ein Video oder ein Bild, das
    // sich nicht rendern liess, ginge sonst ohne Zeichen hinaus.
    if (v.wasserzeichen != null && gerendert == null) {
      throw WasserzeichenNichtMoeglich(asset.originalFileName);
    }
    // Und für die Privatzone: lieber auslassen als den Ort hinausgeben.
    if (privat && gerendert == null) {
      throw OrtNichtEntfernbar(asset.originalFileName);
    }

    // **Auch beim Video, was man sieht** (#542): Gedreht, stumm, im
    // Ausschnitt, schneller oder nur geschnitten liegt es als eigene Datei
    // vor – dieselbe, die Browser und Telefon abspielen. Gerendert wird
    // dafür nichts; mit „Original“ geht weiterhin die unveränderte Datei.
    // Ein gesperrtes Video spielt auch die Ansicht im Original ab, und
    // nur das liegt verschlüsselt im Tresor.
    final bearbeitetesVideo =
        asset.type == 'VIDEO' && v.nachJpeg && !asset.isLocked
        ? asset.trimmedRelativePath
        : null;
    final videofassung = gerendert == null && bearbeitetesVideo != null
        ? await _dateiZu(asset, bearbeitetesVideo)
        : null;

    // Die Endung richtet sich danach, was WIRKLICH geschrieben wird: Ist
    // das Rendern fehlgeschlagen (oder war es ein Video), wird kopiert –
    // dann darf dort auch kein `.jpg` stehen.
    final mitNamen = await benannt(asset);
    final endung = gerendert != null
        ? v.raw16 || v.tiff16
              ? '.tiff'
              : '.jpg'
        : videofassung != null
        ? p.extension(bearbeitetesVideo!)
        : p.extension(mitNamen.originalFileName);
    final zielName = dateiname(
      v.namensmuster,
      mitNamen,
      nummer: nummer,
      endung: endung,
    );
    final mitBeilage = v.xmpDaneben && !v.metadatenEntfernen;
    // Das Rendern kann Sekunden dauern; wer inzwischen abgebrochen hat,
    // bekommt diese Aufnahme nicht mehr.
    if (abgebrochen?.call() ?? false) throw const ExportAbgebrochen();
    final targetPath = _uniqueDestinationPath(
      destinationDir,
      zielName,
      mitBeilage: mitBeilage,
      zielnamen: zielnamen,
    );
    // **Erst unter einem Zwischennamen, dann umbenannt** (#659): Was unter
    // dem Zielnamen liegt, ist ganz. Bis hierher entstand die Datei gleich
    // dort, und ein Abbruch oder Absturz mitten im Schreiben hinterliess
    // eine halbe, die aussah wie ein Ergebnis. Im selben Ordner, weil nur
    // dort das Umbenennen nichts mehr kopiert.
    final zwischen = File(
      p.join(
        destinationDir,
        '.${p.basename(targetPath)}.pv-${const Uuid().v4()}.tmp',
      ),
    );
    try {
      if (gerendert != null) {
        await zwischen.writeAsBytes(gerendert);
      } else {
        await (videofassung ?? sourceFile).copy(zwischen.path);
      }
      if (abgebrochen?.call() ?? false) throw const ExportAbgebrochen();
      await zwischen.rename(targetPath);
    } on Object {
      try {
        if (await zwischen.exists()) await zwischen.delete();
      } on FileSystemException {
        // Der ursprüngliche Fehler sagt mehr.
      }
      rethrow;
    }

    if (mitBeilage) {
      final tagNames = _library != null
          ? (await _library.db.tagsForAsset(
              asset.id,
            )).map((t) => t.name).toList()
          : const <String>[];
      // Die benannten Gesichter gehen mit: Genau dafür exportiert man mit
      // Beipackzettel – damit das Zielprogramm die Namen übernimmt, statt
      // sie ein zweites Mal von Hand zu vergeben.
      final gesichter = _library != null
          ? await _library.db.gesichtsregionenVon(asset.id)
          : const <Gesichtsregion>[];
      final xmp = buildXmpPacket(
        asset,
        tagNames,
        gesichter: gesichter,
        mitOrt: mitOrt,
      );
      // Der Name folgt dem eindeutigen Zielpfad, der auch die Beilage
      // freihielt (siehe [_uniqueDestinationPath]); geschrieben wird
      // trotzdem einmischend und atomar wie beim Werkzeug.
      await schreibeXmpBeilage(File(_paths.xmpSidecarPath(targetPath)), xmp);
    }

    return p.basename(targetPath);
  }

  /// Die Entwicklung von [asset] aus dem [original] gerechnet, in der
  /// Grösse, die [v] verlangt (#788) – `null`, wenn die gespeicherte
  /// Fassung reicht ([entwicklungAusOriginalNoetig]) oder sich das Original
  /// nicht rendern lässt. Im zweiten Fall hört [nurGespeicherteFassung]
  /// davon, und der Export nimmt die gespeicherte Fassung wie bisher.
  ///
  /// Nicht ohne die Farbtabelle (#739) und nicht ohne eine der Masken:
  /// Das Bild wiche sonst von dem ab, was man sieht, und das soll ein
  /// Export nicht stillschweigend tun.
  Future<Uint8List?> _entwicklungAusOriginal(
    AssetData asset,
    File original,
    Exportvorgabe v, {
    void Function()? nurGespeicherteFassung,
    bool Function()? abgebrochen,
  }) async {
    final library = _library;
    if (library == null) return null;
    var zuschnitt = Bildzuschnitt.ganz;
    try {
      zuschnitt = Bildzuschnitt.aus(
        (await library.db.developSettingsForAsset(asset.id))?.cropJson,
      );
    } on FormatException {
      // So, wie das Entwickeln einen unlesbaren Zuschnitt auch nähme.
    }
    if (!entwicklungAusOriginalNoetig(
      zielkante: v.maxKante,
      vollkante: vollkanteNachZuschnitt(asset, zuschnitt),
    )) {
      return null;
    }
    Uint8List? bytes;
    try {
      final auftrag = await entwicklungsauftrag(
        library.db,
        _paths,
        asset,
        streng: true,
        abgebrochen: abgebrochen,
      );
      if (auftrag == null) throw const ExportAbgebrochen();
      bytes = await NativeImageConverter.developImage(
        original,
        adjustments: auftrag.regler,
        masks: auftrag.masken,
        maxDimension: renderkanteFuer(asset, zielkante: v.maxKante),
        quality: v.qualitaet,
      );
    } on ExportAbgebrochen {
      rethrow;
    } catch (e) {
      debugPrint(
        'Entwicklung von ${asset.originalFileName} nicht aus dem Original: $e',
      );
    }
    if (bytes == null) nurGespeicherteFassung?.call();
    return bytes;
  }

  /// Die Rechtecke, die [v] verdeckt haben will: Gesichter nach
  /// [Exportvorgabe.gesichterwahl] und Kennzeichen – leer ohne
  /// [Exportvorgabe.gesichterVerdecken].
  Future<List<(double, double, double, double)>> _zuVerdecken(
    AssetData asset,
    Exportvorgabe v,
  ) async {
    final library = _library;
    if (!v.gesichterVerdecken || library == null) return const [];
    final faces = await library.db.facesForAsset(asset.id);
    final plateBoxes = kennzeichenBoxen(asset.ocrBoxen);
    final wahl = v.gesichterwahl;
    // Die Geburtstage nur, wenn nach dem Alter gefragt ist.
    final geburt = <String, DateTime?>{};
    if (wahl.kinderUnter != null) {
      final db = library.db;
      final ids = {for (final f in faces) ?f.personId}.toList();
      for (final person in await (db.select(
        db.people,
      )..where((t) => t.id.isIn(ids))).get()) {
        geburt[person.id] = person.geburtsdatum;
      }
    }
    return [
      for (final face in faces)
        if (wahl.verdeckt(
          personId: face.personId,
          geburt: geburt[face.personId],
          aufnahme: asset.anzeigeDatum,
        ))
          (face.boxX, face.boxY, face.boxW, face.boxH),
      ...plateBoxes,
    ];
  }

  /// Das 16-Bit-TIFF mit Entwicklung von [asset] (#788), fertig mit
  /// Farbprofil, verdeckten Gesichtern, Wasserzeichen und
  /// Aufnahmeangaben – `null`, wenn sich nichts rendern liess; dann wird
  /// kopiert wie beim JPEG-Weg (mit Wasserzeichen oder in der Privatzone
  /// ausgelassen).
  ///
  /// Gerechnet wird, was man sieht, in derselben Reihenfolge wie beim
  /// JPEG: die Restaurierung, sonst die Entwicklung aus dem Original (mit
  /// allen Reglern, Masken und dem Zuschnitt), sonst das Original. Fehlt
  /// für die Entwicklung etwas (Original, Maske, Farbtabelle), kommt die
  /// gespeicherte Fassung mit 16 Bit hinaus, und [nurGespeicherteFassung]
  /// hört davon.
  ///
  /// **Eines nach dem anderen.** Ein 45-MP-Foto braucht mit 16 Bit beim
  /// Zusammensetzen gut 800 MB; vier davon nebeneinander, wie der
  /// Exportlauf es bei JPEG tut (#659), wären zu viel. Die übrigen
  /// Aufnahmen des Laufs warten davor und sind abbrechbar.
  Future<Uint8List?> _alsTiff16(
    AssetData asset,
    File original,
    Exportvorgabe v, {
    required bool mitOrt,
    void Function()? nurGespeicherteFassung,
    bool Function()? abgebrochen,
  }) => _tiff16Nacheinander(() async {
    if (abgebrochen?.call() ?? false) throw const ExportAbgebrochen();
    // Das Ausgabeprofil der Farbverwaltung, wie beim JPEG; „original“
    // heisst Display P3, wie es Core Image auch dem JPEG gibt. Der Intent
    // gilt hier nicht: Core Image rechnet relativ farbmetrisch.
    final ziel = await (await Farbverwaltung.fuer(_paths)).exportziel();
    Future<Bild16?> rechne(File datei, Entwicklungsauftrag auftrag) =>
        NativeImageConverter.developImage16(
          datei,
          adjustments: auftrag.regler,
          masks: auftrag.masken,
          maxDimension: _kante16(asset, auftrag.zuschnitt, v.maxKante),
          ausgabeprofil: ziel?.ziel,
          srgb: ziel != null && ziel.ziel == null,
        );

    Bild16? bild;
    final restauriert = asset.restoredRelativePath;
    if (restauriert != null) {
      // Die Restaurierung trägt Entwicklung und Zuschnitt schon.
      bild = await rechne(
        await _dateiZu(asset, restauriert),
        const Entwicklungsauftrag(regler: DevelopAdjustments.neutral),
      );
    } else {
      Entwicklungsauftrag? auftrag = const Entwicklungsauftrag(
        regler: DevelopAdjustments.neutral,
      );
      if (_library case final library?) {
        try {
          auftrag = await entwicklungsauftrag(
            library.db,
            _paths,
            asset,
            streng: true,
            abgebrochen: abgebrochen,
          );
          if (auftrag == null) throw const ExportAbgebrochen();
        } on ExportAbgebrochen {
          rethrow;
        } catch (e) {
          debugPrint(
            'Entwicklung von ${asset.originalFileName} nicht aus dem '
            'Original: $e',
          );
          auftrag = null;
        }
      }
      if (auftrag != null) bild = await rechne(original, auftrag);
      final gespeichert = asset.developedRelativePath;
      if (bild == null && gespeichert != null) {
        bild = await rechne(
          await _dateiZu(asset, gespeichert),
          const Entwicklungsauftrag(regler: DevelopAdjustments.neutral),
        );
        if (bild != null) nurGespeicherteFassung?.call();
      }
    }
    if (bild == null) return null;
    if (abgebrochen?.call() ?? false) throw const ExportAbgebrochen();

    ({Zeichenpixel pixel, Wasserzeichen wasserzeichen})? zeichen;
    if (v.wasserzeichen case final w?) {
      final pixel = await wasserzeichenpixelFuer(
        w,
        bildBreite: bild.breite,
        zielprofil: bild.icc,
        intent: ziel?.intent ?? 1,
      );
      if (pixel == null) {
        throw WasserzeichenNichtMoeglich(asset.originalFileName);
      }
      zeichen = (pixel: pixel, wasserzeichen: w);
    }
    return compute(tiff16Schreiben, (
      bild: bild,
      verdecken: await _zuVerdecken(asset, v),
      zeichen: zeichen,
      angaben: v.metadatenEntfernen
          ? null
          : aufnahmeangabenExif(asset, mitOrt: mitOrt),
    ));
  });

  /// Die lange Kante für das 16-Bit-TIFF: die des Exports, aber nicht
  /// mehr als [tiff16HoechstensPixel] Punkte (ein grosses Panorama kommt
  /// dann entsprechend kleiner).
  static int _kante16(AssetData asset, Bildzuschnitt zuschnitt, int? ziel) {
    var kante = renderkanteFuer(asset, zielkante: ziel);
    final b = asset.widthPx, h = asset.heightPx;
    if (b != null && h != null && b > 0 && h > 0) {
      final m = masseNachZuschnitt(zuschnitt, b, h);
      final lang = math.max(m.breite, m.hoehe);
      final kurz = math.max(1, math.min(m.breite, m.hoehe));
      // Etwas Luft: Eine Drehung im Zuschnitt rundet auf.
      final hoechstens = math
          .sqrt(tiff16HoechstensPixel * .98 * lang / kurz)
          .floor();
      if (kante > hoechstens) kante = hoechstens;
    }
    return kante;
  }

  static Future<void> _tiff16Reihe = Future.value();

  static Future<T> _tiff16Nacheinander<T>(Future<T> Function() arbeit) {
    final vorher = _tiff16Reihe;
    final fertig = Completer<void>();
    _tiff16Reihe = fertig.future;
    return vorher.then((_) => arbeit()).whenComplete(fertig.complete);
  }

  /// Hängt bei einer bereits vorhandenen Datei gleichen Namens am Zielort
  /// "(1)", "(2)", … an den Dateinamen an, statt die vorhandene Datei
  /// stillschweigend zu überschreiben.
  ///
  /// Mit [mitBeilage] muss auch der Name der Beilage frei sein (#532). Sie
  /// ersetzt die Endung: `IMG_0001.CR3` und `IMG_0001.JPG` – zwei Fotos,
  /// zwei freie Dateinamen – teilten sich sonst `IMG_0001.xmp`, und die
  /// zweite Beilage überschrieb die erste. Ebenso eine fremde Beilage, die
  /// schon im Zielordner lag.
  ///
  /// [fileName] wird zusätzlich über `p.basename()` geführt – reine
  /// Verteidigung in der Tiefe: der Name stammt aus [AssetData.originalFileName],
  /// das schon beim Import bzw. beim Backup-Restore auf den Basisnamen
  /// reduziert wird, aber ein Export-Ziel sollte auch bei einer künftigen
  /// Änderung dieser Invariante nie außerhalb von [dir] landen können.
  ///
  /// Mit [zielnamen] gilt auch ein Name als belegt, den ein anderer Export
  /// desselben Laufs schon vergeben hat, und der gefundene wird dort
  /// eingetragen (#659). Das geschieht ohne Unterbrechung zwischen Prüfen
  /// und Eintragen – nebeneinander laufende Exporte teilen sich ein Isolat.
  String _uniqueDestinationPath(
    String dir,
    String fileName, {
    bool mitBeilage = false,
    Zielnamen? zielnamen,
  }) {
    bool frei(String pfad) =>
        !File(pfad).existsSync() && !(zielnamen?.vergeben(pfad) ?? false);
    bool belegt(String pfad) =>
        !frei(pfad) || (mitBeilage && !frei(_paths.xmpSidecarPath(pfad)));
    final safeName = p.basename(fileName);
    var candidate = p.join(dir, safeName);
    final stem = p.basenameWithoutExtension(safeName);
    final ext = p.extension(safeName);
    var i = 1;
    while (belegt(candidate)) {
      candidate = p.join(dir, '$stem ($i)$ext');
      i++;
    }
    zielnamen?.vergib(candidate);
    if (mitBeilage) zielnamen?.vergib(_paths.xmpSidecarPath(candidate));
    return candidate;
  }
}

/// So viele Pixel darf ein Export haben, in dem [verdeckeGesichter]
/// Gesichter und Kennzeichen verwischt – dieselbe Grenze wie bei der
/// Farbumrechnung ([farbumrechnungHoechstensPixel]) und beim Wasserzeichen.
/// Dekodiert wird im eigenen Isolat; bei 120 MP hält das Bild in drei
/// Kanälen rund 360 MB, wie bei den beiden anderen Wegen.
const verdeckenHoechstensPixel = farbumrechnungHoechstensPixel;

/// Rechtecke von Textzeilen, die Form und Inhalt eines europäischen
/// Kennzeichens haben. Das ist bewusst konservativ: mindestens ein Buchstabe
/// und eine Ziffer, höchstens zwölf sichtbare Zeichen und ein deutlich
/// breiteres als hohes Rechteck. Die Erkennung bleibt vollständig lokal und
/// nutzt die bereits gespeicherten OCR-Stellen.
List<(double, double, double, double)> kennzeichenBoxen(String? ocrBoxen) {
  const plateUmlauts = '\u00c4\u00d6\u00dc';
  final ergebnis = <(double, double, double, double)>[];
  for (final stelle in textstellenAusJson(ocrBoxen)) {
    final kompakt = stelle.text.toUpperCase().replaceAll(
      RegExp('[^A-Z0-9$plateUmlauts]'),
      '',
    );
    final hatBuchstabe = RegExp('[A-Z$plateUmlauts]').hasMatch(kompakt);
    final hatZahl = RegExp(r'[0-9]').hasMatch(kompakt);
    final breitGenug = stelle.hoehe > 0 && stelle.breite / stelle.hoehe >= 2;
    if (kompakt.length >= 4 &&
        kompakt.length <= 12 &&
        hatBuchstabe &&
        hatZahl &&
        breitGenug) {
      ergebnis.add((stelle.links, stelle.oben, stelle.breite, stelle.hoehe));
    }
  }
  return ergebnis;
}

/// Verwischt bekannte Gesichtsbereiche in einem bereits nach JPEG
/// gerenderten Export. Die Rechtecke sind normiert und bleiben daher auch
/// nach einer Größenänderung gültig.
///
/// Bis zu derselben Grösse wie Farbumrechnung und Wasserzeichen
/// ([verdeckenHoechstensPixel], #678). Bis 3.89 galt hier die Vorgabe von
/// [JpegIcc.masse], 32 MP: Seit #505 ging ein Export in voller Auflösung
/// einer 45-MP-Kamera oder ein Panorama ohne Verdecken durch und
/// scheiterte mit Verdecken an `pv_jpeg_masse`.
Uint8List verdeckeGesichter(
  ({Uint8List bytes, List<(double, double, double, double)> boxen}) args,
) {
  JpegIcc.masse(args.bytes, maxPixel: verdeckenHoechstensPixel);
  final profil = JpegIcc.lesen(args.bytes);
  final image = img.decodeImage(args.bytes);
  if (image == null) return args.bytes;
  verdeckeBereiche(image, args.boxen);
  image.iccProfile = null;
  return JpegIcc.schreiben(
    Uint8List.fromList(img.encodeJpg(image, quality: 90)),
    profil,
  );
}

/// Verwischt die normierten Rechtecke [boxen] in [image] – in jedem
/// Format des Bildpakets, auch mit 16 Bit je Kanal (das 16-Bit-TIFF,
/// #788).
void verdeckeBereiche(
  img.Image image,
  List<(double, double, double, double)> boxen,
) {
  for (final (bx, by, bw, bh) in boxen) {
    final marginX = bw * .12;
    final marginY = bh * .12;
    final x = ((bx - marginX) * image.width).floor().clamp(0, image.width - 1);
    final y = ((by - marginY) * image.height).floor().clamp(
      0,
      image.height - 1,
    );
    final right = ((bx + bw + marginX) * image.width).ceil().clamp(
      x + 1,
      image.width,
    );
    final bottom = ((by + bh + marginY) * image.height).ceil().clamp(
      y + 1,
      image.height,
    );
    final crop = img.copyCrop(
      image,
      x: x,
      y: y,
      width: right - x,
      height: bottom - y,
    );
    img.compositeImage(image, verwischterAusschnitt(crop), dstX: x, dstY: y);
  }
}

/// Auf so viele Pixel (längere Seite) rechnet [verwischterAusschnitt] einen
/// grösseren Ausschnitt herunter, bevor es ihn verwischt.
const verwischenArbeitsgroesse = 64;

/// [ausschnitt] so verwischt, dass die Stärke mit seiner Grösse wächst
/// (#678): verkleinert auf [verwischenArbeitsgroesse], dort mit Radius 8
/// verwischt und wieder auf die alte Grösse gebracht.
///
/// Vorher wurde in voller Grösse mit `(breite ~/ 10).clamp(8, 40)`
/// verwischt. Das ergibt in image 4.x höchstens sigma ≈ 27 px, und ein
/// Gesicht von 2500 px Breite blieb erkennbar. Jetzt ist sigma 1/12 der
/// längeren Seite. Bisher war es zwischen 80 und 400 px 1/15 der Breite,
/// darunter etwas mehr, darüber immer weniger; Ausschnitte bis 64 px
/// werden wie bisher in voller Grösse mit Radius 8 verwischt. Schwächer
/// verdeckt wird also keiner.
img.Image verwischterAusschnitt(img.Image ausschnitt) {
  // Die Kopie trägt die EXIF-Angaben des Bilds; eine Ausrichtung darin
  // würde copyResize den Ausschnitt drehen lassen.
  ausschnitt.exif = img.ExifData();
  final breite = ausschnitt.width, hoehe = ausschnitt.height;
  final laengere = breite > hoehe ? breite : hoehe;
  if (laengere <= verwischenArbeitsgroesse) {
    return img.gaussianBlur(ausschnitt, radius: 8);
  }
  final faktor = verwischenArbeitsgroesse / laengere;
  final klein = img.copyResize(
    ausschnitt,
    width: (breite * faktor).round().clamp(1, verwischenArbeitsgroesse),
    height: (hoehe * faktor).round().clamp(1, verwischenArbeitsgroesse),
    interpolation: img.Interpolation.average,
  );
  img.gaussianBlur(klein, radius: 8);
  return img.copyResize(
    klein,
    width: breite,
    height: hoehe,
    interpolation: img.Interpolation.linear,
  );
}
