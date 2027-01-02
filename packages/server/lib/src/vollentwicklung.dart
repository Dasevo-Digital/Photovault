import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:kern/db/database.dart';
import 'package:kern/protokoll.dart';
import 'package:kern/services/asset_format.dart' show bildendung;
import 'package:kern/services/bildwerkzeuge.dart' show heicAndRawExtensions;
import 'package:kern/services/entwickeln_cpu/entwicklung.dart';
import 'package:kern/services/entwicklungsauftrag.dart';
import 'package:kern/services/entwicklungswerte.dart';
import 'package:kern/services/farbtabellen.dart';
import 'package:kern/services/nachbarregler.dart' show brauchtNachbarn;
import 'package:kern/services/objektivprofil.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;

import 'bibliothek.dart';
import 'objektivprofile.dart' show Serverobjektivprofile;
import 'fassungen_aufraeumen.dart';

/// Wandelt ein RAW oder HEIC in ein verlustfreies Ausgangsbild (PNG) in
/// voller Grösse – mit der Objektivkorrektur des Wandlers, wenn
/// [objektivkorrektur] gesetzt ist. `null`, wenn es nicht geht.
typedef Zwischenbildwandler =
    Future<Uint8List?> Function(File datei, {required bool objektivkorrektur});

/// Das Lensfun-Profil für eine Aufnahme (#792), oder `null`, wenn es für
/// [aufnahme] keins gibt. [original] ist die Datei, aus der gerechnet
/// wird. Gefragt wird nur mit eingeschalteter Objektivkorrektur; das
/// Profil hängt an den Reglern ([DevelopAdjustments.mitObjektivprofil]),
/// und [Prozessorentwicklung.entwickleZuJpeg] entzerrt damit vor allen
/// Reglern. Siehe [Serverobjektivprofile].
typedef Objektivprofilsuche =
    Future<Objektivprofil?> Function(AssetData aufnahme, File original);

/// Was [Vollentwicklungen] zu einer Aufnahme sagt.
sealed class Vollentwicklung {
  const Vollentwicklung();
}

/// Die Entwicklung aus dem Original liegt fertig in [datei].
final class AusOriginal extends Vollentwicklung {
  const AusOriginal(this.datei);

  final File datei;
}

/// Sie liess sich nicht rechnen; es gilt die gespeicherte Fassung
/// (höchstens [entwicklungSpeicherkante] Punkte). [grund] ist einer der
/// Codes aus [Vollentwicklungen] (`maske_fehlt`, `farbtabelle_fehlt` …).
final class NurGespeichert extends Vollentwicklung {
  const NurGespeichert(this.grund);

  final String grund;
}

/// Sie wird gerade gerechnet (oder wartet darauf), zu [anteil] fertig.
final class InArbeit extends Vollentwicklung {
  const InArbeit(this.anteil);

  final double anteil;
}

/// Für diese Aufnahme gibt es nichts aus dem Original zu rechnen: Sie ist
/// nicht entwickelt, restauriert, oder die gespeicherte Fassung ist
/// schon so gross wie der Ausschnitt des Originals.
final class Unnoetig extends Vollentwicklung {
  const Unnoetig();
}

/// „JPEG – volle Grösse“ eines entwickelten Fotos, aus dem Original
/// gerechnet (#793).
///
/// **Warum.** Die gespeicherte Entwicklung ist höchstens
/// [entwicklungSpeicherkante] Punkte gross. Browser und Handy bekamen für
/// „volle Grösse“ bis hierher genau sie – ein Foto mit 45 Megapixeln kam
/// mit 4096 Punkten an der langen Seite, während der Rechner es seit #788
/// in voller Auflösung aus dem Original exportiert. Der Server rechnet
/// jetzt dieselbe Kette ohne Grafikkarte ([Prozessorentwicklung]): alle
/// Regler, Kurve, Mischer, Farbtabelle, Masken, Zuschnitt und Drehung.
///
/// **Nur auf Wunsch.** Gerechnet wird nur, wenn die Anfrage es verlangt
/// (`entwicklung=voll`). Ein älteres Handy oder ein älterer Browser wartet
/// nicht Minuten auf eine Datei, die vorher in Sekunden kam.
///
/// **Einmal gerechnet, begrenzt aufgehoben.** Der Name der Datei trägt
/// einen Schlüssel aus allem, was das Ergebnis bestimmt: Stand der
/// Rechnung, Pfad, Grösse und Zeit des Originals, die Einstellungen der
/// Entwicklung, Farbtabelle und Masken samt Dateien, die Qualität. Ändert
/// sich eins davon, passt der Name nicht mehr, und es wird neu gerechnet;
/// die alte Datei geht dabei. Die Dateien liegen im Kontoordner unter
/// [ordnerIn], zusammen höchstens [grenze] Bytes – sie zählen zur
/// Belegung als Fassungen.
///
/// **Einer nach dem anderen.** Bei 45 Megapixeln braucht die Kette um
/// 650 MB und alle [helfer] Kerne für zehn bis zwanzig Sekunden; zwei davon
/// nebeneinander hülfen niemandem. Was länger als [frist] braucht, bricht
/// ab.
///
/// **Was nicht geht, fällt zurück.** Fehlt das Original, eine Maske oder
/// die Farbtabelle, lässt sich das Original nicht lesen oder nicht
/// wandeln, ist es grösser als [hoechstensPunkte] oder läuft die Zeit ab,
/// gilt die gespeicherte Fassung ([NurGespeichert] mit Grund) – wie am
/// Rechner seit #788. Ebenso, wenn die gespeicherte Fassung gar nicht aus
/// den Reglern stammt (`fremd`, etwa aus darktable): Aus dem Original käme
/// dann ein anderes Bild.
class Vollentwicklungen {
  Vollentwicklungen({
    this.grenze = 2 * 1024 * 1024 * 1024,
    this.frist = const Duration(minutes: 10),
    this.hoechstensPunkte = 120 * 1000 * 1000,
    int? helfer,
    Zwischenbildwandler? zwischenbild,
    this.objektivprofil,
  }) : helfer =
           helfer ?? math.max(1, math.min(8, Platform.numberOfProcessors - 1)),
       zwischenbild = zwischenbild ?? _zwischenbildDerWerkzeuge;

  /// Die Codes, mit denen [NurGespeichert] sagt, warum.
  static const maskeFehlt = 'maske_fehlt';
  static const farbtabelleFehlt = 'farbtabelle_fehlt';
  static const originalFehlt = 'original_fehlt';
  static const nichtLesbar = 'nicht_dekodierbar';
  static const zuGross = 'zu_gross';
  static const zeit = 'zeit';
  static const fremd = 'fremd';
  static const fehler = 'fehler';

  /// Bytes im Ordner eines Kontos, höchstens.
  final int grenze;

  /// Wie lange eine Rechnung samt Wandlung höchstens dauert.
  final Duration frist;

  /// Über so vielen Punkten im Original wird nicht gerechnet: Die Kette
  /// braucht gut 14 Bytes je Punkt.
  final int hoechstensPunkte;

  /// Wie viele Kerne eine Rechnung nimmt. Einer bleibt frei – für die
  /// Anfragen, die derweil kommen.
  final int helfer;

  final Zwischenbildwandler zwischenbild;

  /// Die Objektivprofile aus #792. Ohne sie gelten nur die Handregler des
  /// Objektivs (und für RAW die Korrektur des Wandlers).
  final Objektivprofilsuche? objektivprofil;

  static Future<Uint8List?> _zwischenbildDerWerkzeuge(
    File datei, {
    required bool objektivkorrektur,
  }) => DesktopImageTools.verlustfreiesZwischenbild(
    datei,
    maxDimension: 1 << 20,
    objektivkorrektur: objektivkorrektur,
  );

  /// Wo die Entwicklungen der Bibliothek im Kontoordner [ordner] liegen.
  static Directory ordnerIn(Directory ordner) =>
      Directory(p.join(ordner.path, 'entwicklung'));

  static final _name = RegExp(r'^(.+)-q(\d+)-([0-9a-f]{16})\.jpg$');

  /// Die Kennung der Aufnahme aus dem Namen einer Datei in [ordnerIn].
  static String? kennungAus(String name) => _name.firstMatch(name)?.group(1);

  final _laufend = <String, _Lauf>{};
  final _wartend = Queue<Completer<void>>();
  var _belegt = false;

  /// Was scheiterte: Schlüssel → Grund. Der Schlüssel enthält den Stand
  /// von allem, was zählt; ändert sich etwas, wird es wieder versucht.
  final _gescheitert = <String, String>{};

  final _seitBegrenzung = <String, int>{};

  /// Wie es um [a] steht, ohne zu warten: fertig, gescheitert, unnötig –
  /// oder in Arbeit; dann ist die Rechnung angestossen.
  Future<Vollentwicklung> frage(
    Bibliothek b,
    AssetData a, {
    required int qualitaet,
  }) async {
    final plan = await _plane(b, a, qualitaet);
    if (plan case final Vollentwicklung v) return v;
    final lauf = _starte(b, a, plan as _Plan);
    return lauf.ergebnis ?? InArbeit(lauf.anteil);
  }

  /// Das Ergebnis für [a]; rechnet, wenn nötig, und wartet darauf.
  Future<Vollentwicklung> hole(
    Bibliothek b,
    AssetData a, {
    required int qualitaet,
  }) async {
    final plan = await _plane(b, a, qualitaet);
    if (plan case final Vollentwicklung v) return v;
    return _starte(b, a, plan as _Plan).fertig;
  }

  /// Ob es etwas zu rechnen gibt, und wenn ja, unter welchem Namen. Liest
  /// nur die Datenbank und den Stand der Dateien – das geht bei jeder
  /// Nachfrage des Browsers schnell.
  Future<Object> _plane(Bibliothek b, AssetData a, int qualitaet) async {
    if (a.type != 'IMAGE' ||
        a.restoredRelativePath != null ||
        a.developedRelativePath == null) {
      return const Unnoetig();
    }
    final db = b.db;
    final einstellungen = await db.developSettingsForAsset(a.id);
    final masken = await db.masksForAsset(a.id);
    final regler = einstellungen == null
        ? DevelopAdjustments.neutral
        : reglerAusEinstellungen(einstellungen);
    final vollkante = vollkanteNachZuschnitt(a, regler.zuschnitt);
    if (!entwicklungAusOriginalNoetig(vollkante: vollkante)) {
      return const Unnoetig();
    }
    // Nichts in den Reglern, und doch eine entwickelte Fassung: Die kam
    // von anderswo (darktable legt neutrale Einstellungen an). Aus dem
    // Original entstünde das unbearbeitete Foto.
    if (masken.isEmpty &&
        einstellungen?.lutPath == null &&
        _nichtsZuTun(regler)) {
      return const NurGespeichert(fremd);
    }
    final w = a.widthPx, h = a.heightPx;
    if (w != null && h != null && w * h > hoechstensPunkte) {
      return const NurGespeichert(zuGross);
    }
    final original = b.pfade.absolute(a.relativePath);
    if (!p.isWithin(b.pfade.root.path, original.path)) {
      return const NurGespeichert(originalFehlt);
    }
    final stand = await original.stat();
    if (stand.type != FileSystemEntityType.file) {
      return const NurGespeichert(originalFehlt);
    }
    final profil = regler.lensCorrectionEnabled
        ? await objektivprofil?.call(a, original)
        : null;
    Future<List<Object?>> dateistand(String? relativ) async {
      if (relativ == null) return const [];
      final s = await b.pfade.absolute(relativ).stat();
      return [relativ, s.size, s.modified.millisecondsSinceEpoch];
    }

    final schluessel = jsonEncode({
      'stand': prozessorentwicklungStand,
      'original': [
        a.relativePath,
        stand.size,
        stand.modified.millisecondsSinceEpoch,
      ],
      // Ohne den Zeitpunkt: „Entwickelte Fotos neu rendern“ speichert
      // dieselben Regler noch einmal.
      'regler': {...?einstellungen?.toJson()}..remove('updatedAt'),
      'farbtabelle': await dateistand(farbtabellenpfad(einstellungen?.lutPath)),
      'masken': [
        for (final m in masken)
          [
            {...m.toJson()}..remove('updatedAt'),
            await dateistand(m.maskRelativePath),
          ],
      ],
      'qualitaet': qualitaet,
      // Das Profil selbst, nicht der Stand der Datenbank: Eine neuere
      // Fassung, die für dieses Objektiv dasselbe sagt, rechnet nicht neu.
      'objektiv': profil?.alsKanalwerte(),
    });
    final pruefteil = sha256
        .convert(utf8.encode(schluessel))
        .toString()
        .substring(0, 16);
    final ziel = File(
      p.join(ordnerIn(b.ordner).path, '${a.id}-q$qualitaet-$pruefteil.jpg'),
    );
    if (await ziel.exists()) return AusOriginal(ziel);
    if (_gescheitert[ziel.path] case final grund?) {
      return NurGespeichert(grund);
    }
    return _Plan(ziel, original, qualitaet, profil);
  }

  /// Ob die Regler nichts ändern. Das Lensfun-Profil zählt dabei nicht:
  /// Die Objektivkorrektur ist von sich aus an, auch für eine Entwicklung
  /// aus darktable. Die Handregler des Objektivs zählen.
  static bool _nichtsZuTun(DevelopAdjustments r) =>
      Prozessorentwicklung.istNeutralerDurchgang(r) &&
      !brauchtNachbarn(r) &&
      r.zuschnitt.istGanz &&
      r.mitObjektivprofil(null).objektiv.istNeutral;

  _Lauf _starte(Bibliothek b, AssetData a, _Plan plan) =>
      _laufend.putIfAbsent(plan.ziel.path, () {
        final lauf = _Lauf();
        lauf.fertig = () async {
          await _platz();
          try {
            // Wer gewartet hat, findet es vielleicht fertig – oder eine
            // Nachfrage kam, als die Rechnung davor gerade endete.
            if (await plan.ziel.exists()) {
              return lauf.ergebnis = AusOriginal(plan.ziel);
            }
            if (_gescheitert[plan.ziel.path] case final grund?) {
              return lauf.ergebnis = NurGespeichert(grund);
            }
            final grund = await _rechne(b, a, plan, lauf);
            if (grund != null) _gescheitert[plan.ziel.path] = grund;
            return lauf.ergebnis = grund == null
                ? AusOriginal(plan.ziel)
                : NurGespeichert(grund);
          } finally {
            _frei();
            _laufend.remove(plan.ziel.path);
          }
        }();
        return lauf;
      });

  Future<void> _platz() {
    if (!_belegt) {
      _belegt = true;
      return Future.value();
    }
    final c = Completer<void>();
    _wartend.add(c);
    return c.future;
  }

  void _frei() {
    if (_wartend.isNotEmpty) {
      _wartend.removeFirst().complete();
    } else {
      _belegt = false;
    }
  }

  /// Rechnet [plan] und legt das Ergebnis ab. `null`, wenn es gelang,
  /// sonst der Grund.
  Future<String?> _rechne(
    Bibliothek b,
    AssetData a,
    _Plan plan,
    _Lauf lauf,
  ) async {
    var vorbei = false;
    final uhr = Timer(frist, () => vorbei = true);
    Rechenkreis? kreis;
    try {
      final Entwicklungsauftrag? auftrag;
      try {
        auftrag = await entwicklungsauftrag(
          b.db,
          b.pfade,
          a,
          streng: true,
          abgebrochen: () => vorbei,
        );
      } on FarbtabelleFehlt {
        return farbtabelleFehlt;
      } on FileSystemException catch (e) {
        return e.message == 'pv_maske_fehlt' ? maskeFehlt : fehler;
      }
      if (auftrag == null) return zeit;
      // RAW und HEIC liest nur ein Werkzeug; den Rest Dart selbst. Das
      // Format nach dem Inhalt: ein HEIC unter einem Videonamen (#265).
      final endung = bildendung(a.relativePath, a.dateiformat);
      Uint8List? zwischen;
      if (heicAndRawExtensions.contains(endung)) {
        zwischen = await _wandle(
          plan.original,
          endung,
          objektivkorrektur: auftrag.regler.lensCorrectionEnabled,
        ).timeout(frist, onTimeout: () => null);
        if (vorbei) return zeit;
        if (zwischen == null) return nichtLesbar;
        lauf.anteil = 0.2;
      }
      final anfang = lauf.anteil;
      kreis = await Rechenkreis.oeffne(helfer: helfer);
      final jpeg =
          await Prozessorentwicklung(
            kreis,
            abgebrochen: () => vorbei,
            fortschritt: (x) => lauf.anteil = anfang + (1 - anfang) * x,
          ).entwickleZuJpeg(
            quelle: zwischen == null ? plan.original.path : null,
            bytes: zwischen,
            regler: auftrag.regler.mitObjektivprofil(plan.profil),
            masken: [
              for (final m in auftrag.masken)
                Prozessormaske(m.maskFilePath, m.adjustments),
            ],
            qualitaet: plan.qualitaet,
            hoechstensPunkte: hoechstensPunkte,
          );
      await _lege(plan.ziel, jpeg);
      return null;
    } on EntwicklungAbgebrochen {
      return zeit;
    } on MaskeNichtLesbar {
      return maskeFehlt;
    } on BildNichtLesbar {
      return nichtLesbar;
    } on BildZuGross {
      return zuGross;
    } catch (e) {
      protokoll('Entwicklung aus dem Original: ${a.id} gescheitert: $e');
      return fehler;
    } finally {
      uhr.cancel();
      await kreis?.schliesse();
    }
  }

  /// Das Zwischenbild aus den Werkzeugen. Sie richten sich nach der
  /// Endung; trägt das Original eine falsche, bekommt es eine Verknüpfung
  /// mit der richtigen (wie `jpeg`, #265).
  Future<Uint8List?> _wandle(
    File original,
    String endung, {
    required bool objektivkorrektur,
  }) async {
    if (p.extension(original.path).toLowerCase() == endung) {
      return zwischenbild(original, objektivkorrektur: objektivkorrektur);
    }
    final ordner = await Directory.systemTemp.createTemp('pv_entwickeln_');
    final verweis = Link(p.join(ordner.path, 'quelle$endung'));
    try {
      await verweis.create(original.path);
      return await zwischenbild(
        File(verweis.path),
        objektivkorrektur: objektivkorrektur,
      );
    } finally {
      if (await verweis.exists()) await verweis.delete();
      await ordner.delete();
    }
  }

  /// Legt [jpeg] unter [ziel] ab und räumt die älteren Entwicklungen der
  /// Aufnahme in derselben Qualität weg: Ihr Stand gilt nicht mehr.
  Future<void> _lege(File ziel, Uint8List jpeg) async {
    final ordner = ziel.parent;
    await ordner.create(recursive: true);
    final teil = File('${ziel.path}.teil');
    await teil.writeAsBytes(jpeg, flush: true);
    await teil.rename(ziel.path);
    final eigen = _name.firstMatch(p.basename(ziel.path))!;
    await for (final e in ordner.list(followLinks: false)) {
      if (e is! File || e.path == ziel.path) continue;
      final m = _name.firstMatch(p.basename(e.path));
      if (m == null ||
          m.group(1) != eigen.group(1) ||
          m.group(2) != eigen.group(2)) {
        continue;
      }
      try {
        await e.delete();
      } on FileSystemException {
        // Schon weg.
      }
    }
    // Wie bei den Vollbildern: nicht nach jeder Datei den Ordner messen
    // (#618), sondern beim ersten Mal und je ein Fünfzigstel der Grenze.
    final seit = (_seitBegrenzung[ordner.path] ?? 0) + jpeg.length;
    if (seit >= grenze ~/ 50 || !_seitBegrenzung.containsKey(ordner.path)) {
      _seitBegrenzung[ordner.path] = 0;
      await begrenzeZwischenspeicher(ordner, grenze, behalten: ziel);
    } else {
      _seitBegrenzung[ordner.path] = seit;
    }
  }
}

/// Was zu rechnen ist: wohin, woraus, in welcher Qualität.
class _Plan {
  const _Plan(this.ziel, this.original, this.qualitaet, this.profil);

  final File ziel;
  final File original;
  final int qualitaet;
  final Objektivprofil? profil;
}

/// Eine laufende (oder wartende) Rechnung.
class _Lauf {
  late final Future<Vollentwicklung> fertig;

  /// Gesetzt, sobald sie durch ist.
  Vollentwicklung? ergebnis;
  double anteil = 0;
}
