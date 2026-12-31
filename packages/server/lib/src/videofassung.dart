import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kern/db/database.dart';
import 'package:kern/services/platform/desktop_image_tools.dart';
import 'package:path/path.dart' as p;

import 'fassungen_aufraeumen.dart';

/// Videos als H.264 für Browser, die das Original nicht abspielen.
///
/// **Warum.** Das iPhone filmt in HEVC, oft in HDR. Chrome unter Linux,
/// Firefox und manches Chromium spielen das nicht ab – das Video bleibt
/// schwarz oder meldet einen Fehler. Die Fassung hier spielt überall:
/// H.264 und AAC in MP4, höchstens 1920 Punkte an der langen Seite, HDR
/// auf SDR abgebildet, der Index vorn für sofortiges Abspielen.
///
/// **Erst beim ersten Abruf und im Hintergrund.** Eine Umwandlung dauert
/// bei langen Videos länger, als ein Proxy auf eine Antwort wartet.
/// Deshalb sagt [bereit] sofort, ob die Fassung schon da ist, und stösst
/// sie sonst an; der Browser fragt nach, bis sie fertig ist. Es wird
/// immer nur eine Datei auf einmal umgewandelt – der Server hat noch
/// anderes zu tun.
///
/// **Die Reihe gehört allen Konten (#643).** Bis 3.87 nahm sie jeden Abruf
/// ohne Grenze auf, und ffmpeg lief ohne Frist: Ein paar Sekunden Maus über
/// einer Reihe von Videos im Browser stellten Stunden an Umwandlungen vor
/// das Video, das danach jemand öffnete, und ein hängendes ffmpeg hielt die
/// Reihe bis zum Neustart an. Jetzt hat jede Umwandlung eine Frist
/// ([fristFuer]), eine Bibliothek hat höchstens [hoechstensJeBibliothek]
/// angefragte Umwandlungen in der Reihe, und was niemand mehr abfragt,
/// verfällt ([verwerfenNach]).
///
/// Die Fassungen liegen neben der Bibliothek, nicht in ihr: Die Sicherung
/// nimmt nur, was in der Datenbank steht, und ein Zwischenspeicher gehört
/// nicht aufs NAS. Zusammen höchstens [grenze] Bytes, die ältesten gehen
/// zuerst – bis 3.52 wuchs der Ordner ohne Ende (#261).
class Videofassungen {
  Videofassungen({
    this.ffmpeg = 'ffmpeg',
    this.ffprobe = 'ffprobe',
    this.grenze = 10 * 1024 * 1024 * 1024,
    this.mindestfrist = const Duration(minutes: 10),
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  final String ffmpeg;
  final String ffprobe;
  final int grenze;
  final DateTime Function() _uhr;

  /// Wie lange ffmpeg an einer Fassung mindestens rechnen darf (#643); bei
  /// langen Videos das [fristJeLaufzeit]-fache ihrer Dauer. Bis 3.87 lief
  /// ffmpeg ohne Grenze – hing es an einem Video, stand die Reihe für alle
  /// Konten bis zum Neustart. Für Vollbilder gilt das seit #263, für die
  /// Bildwerkzeuge seit #596. Danach gilt die Fassung als gescheitert.
  final Duration mindestfrist;

  /// Das Wievielfache seiner Laufzeit ein Video höchstens braucht. HDR mit
  /// Tonemapping auf kleiner CPU ist oft langsamer als Echtzeit, aber nicht
  /// dreimal so langsam.
  static const fristJeLaufzeit = 3;

  /// Die Frist für ein Video von [sekunden] Länge. Ohne bekannte Dauer
  /// (ffprobe sagt nichts) das Dreifache von [mindestfrist].
  Duration fristFuer(double? sekunden) {
    if (sekunden == null || !sekunden.isFinite || sekunden <= 0) {
      return mindestfrist * 3;
    }
    final nachDauer = Duration(
      milliseconds: (sekunden * fristJeLaufzeit * 1000).round(),
    );
    return nachDauer > mindestfrist ? nachDauer : mindestfrist;
  }

  /// Was angestossen ist oder gerade entsteht, je Fassung.
  final _laufend = <String, Future<File?>>{};

  /// Was noch auf die Umwandlung wartet, in der Reihenfolge des Anstossens.
  final _wartend = <String, _Auftrag>{};
  var _wandelt = false;

  /// Wie viele angefragte Umwandlungen eine Bibliothek (also ein Konto)
  /// höchstens in der Reihe hat (#643). Kommt eine weitere hinzu, geht die,
  /// nach der am längsten niemand gefragt hat: Wer durch Videos blättert,
  /// will das sehen, bei dem er stehen bleibt – nicht die, an denen er
  /// vorbeikam. Der Vorrat zählt nicht mit.
  static const hoechstensJeBibliothek = 3;

  /// Nach wie langer Zeit ohne Nachfrage eine angestossene Umwandlung
  /// verfällt, statt an die Reihe zu kommen (#643). Wer wartet, fragt jede
  /// Sekunde nach (Browser, Handy-App, geteilte Alben); was so lange
  /// niemand abfragt, hat jemand nur gestreift.
  static const verwerfenNach = Duration(seconds: 60);

  /// Der Stand der Umwandlung, im Namen jeder Fassung (#395). Steigt er,
  /// passt der Name einer älteren Fassung nicht mehr: Sie entsteht neu,
  /// und das Aufräumen nimmt die alte mit. Ohne ihn galt eine Fassung als
  /// aktuell, solange das Original nicht neuer war – auch eine ohne die
  /// Obergrenze von 8 Mbit/s, die über eine langsame Leitung so schlecht
  /// anlief wie das Original.
  ///
  /// 2: höchstens 8 Mbit/s (3.67.4, #393).
  static const stand = 2;

  /// Wo die Fassung von [id] liegt (oder liegen wird); mit [klein] die
  /// kleine Stufe.
  static File ziel(
    Directory zwischenspeicher,
    String id, {
    bool klein = false,
  }) => File(
    p.join(zwischenspeicher.path, '$id${klein ? kleinZusatz : ''}.s$stand.mp4'),
  );

  /// Die kleine Stufe (#726): höchstens 1280 Punkte an der langen Seite und
  /// rund 2 Mbit/s, für die Handy-App im Datensparmodus über Mobilfunk. Eine
  /// Minute kostet so rund 15 MB statt bis zu 60. Nur auf Anfrage
  /// (`abspielbar?stufe=klein`); ältere Apps fragen nicht danach und
  /// bekommen dieselbe Fassung wie bisher.
  static const kleinZusatz = '-klein';

  /// Die fertige Fassung – oder `null`, dann ist sie angestossen (oder
  /// gescheitert, siehe [gescheitert]). Jede Nachfrage hält eine wartende
  /// Umwandlung in der Reihe (siehe [verwerfenNach]).
  ///
  /// [gast]: Der Abruf kommt über einen geteilten Link. Solche Abrufe
  /// stossen höchstens [hoechstensFuerGaeste] Umwandlungen zugleich an;
  /// darüber bleibt es bei `null`, und der Besucher fragt später wieder.
  /// Die Reihe gehört allen Konten: Ein Besucher, der jedes Video eines
  /// grossen Albums abrief, stellte vorher Stunden an Umwandlungen vor die
  /// Videos, die die Besitzer selbst gerade ansehen wollten.
  Future<File?> bereit(
    Directory zwischenspeicher,
    String id,
    File original, {
    bool gast = false,
    bool klein = false,
  }) async {
    final datei = ziel(zwischenspeicher, id, klein: klein);
    if (await _aktuell(datei, original)) return datei;
    if (gescheitert.contains(datei.path)) return null;
    final jetzt = _uhr();
    final wartet = _wartend[datei.path];
    if (wartet != null && wartet.gefragt != null) wartet.gefragt = jetzt;
    if (_laufend.containsKey(datei.path)) return null;
    if (gast) {
      if (_fuerGaeste.length >= hoechstensFuerGaeste) return null;
      _fuerGaeste.add(datei.path);
    } else {
      _machePlatz(zwischenspeicher);
    }
    unawaited(
      _einreihen(
        zwischenspeicher,
        id,
        original,
        gefragt: jetzt,
        gast: gast,
        klein: klein,
      ),
    );
    return null;
  }

  /// Die fertige Fassung, ohne eine Umwandlung anzustossen – für die
  /// Schwebevorschau im Browser (#643), die nur spielt, was schon da ist.
  Future<File?> vorhanden(
    Directory zwischenspeicher,
    String id,
    File original, {
    bool klein = false,
  }) async {
    final datei = ziel(zwischenspeicher, id, klein: klein);
    return await _aktuell(datei, original) ? datei : null;
  }

  /// Wie viele Umwandlungen Abrufe über geteilte Links höchstens zugleich
  /// in der Reihe haben (siehe [bereit]).
  static const hoechstensFuerGaeste = 2;
  final _fuerGaeste = <String>{};

  /// Fassungen, die sich nicht erzeugen liessen – bis zum Neustart nicht
  /// noch einmal versucht.
  final gescheitert = <String>{};

  /// Ab welcher Datenrate ein Original als schwer gilt – wie in der
  /// Handy-App: Ein iPhone filmt 4K mit HDR und rund 50 Mbit/s, mehr, als
  /// der Upload daheim oder ein Mobilnetz verlässlich liefert (#393).
  static const schwerAbBitProSekunde = 20 * 1000 * 1000;

  /// Wie alt eine Aufnahme höchstens ist, damit sie schon nach dem Import
  /// eine Fassung bekommt ([vormerken]). Angesehen wird vor allem, was
  /// gerade aufgenommen wurde; ein Archiv alter Videos verdrängte sonst
  /// die Fassungen, die schon jemand abgespielt hat.
  static const vorratFrisch = Duration(days: 30);

  /// Ob [a] schon nach dem Import eine Fassung bekommen soll (#394): ein
  /// frisches, schweres Video, nicht gesperrt und nicht im Papierkorb.
  static bool lohntVorrat(AssetData a, {required DateTime jetzt}) {
    final dauer = a.durationSeconds;
    if (a.type != 'VIDEO' || a.isLocked || a.isTrashed) return false;
    if (dauer == null || dauer <= 0 || a.fileSizeBytes <= 0) return false;
    if (jetzt.difference(a.fileCreatedAt) > vorratFrisch) return false;
    return a.fileSizeBytes * 8 / dauer > schwerAbBitProSekunde;
  }

  /// Was schon vor dem ersten Abruf entstehen soll, in der Reihenfolge des
  /// Vormerkens.
  final _vorrat = <String, (Directory, String, File)>{};
  Future<void>? _vorratLauf;

  /// Bis der Vorrat abgearbeitet ist – für Tests.
  Future<void> get vorratAbgearbeitet => _vorratLauf ?? Future.value();

  /// Höchstens so viele Fassungen warten im Vorrat.
  static const vorratGrenze = 20;

  /// Merkt die Fassung von [id] vor, damit sie schon vor dem ersten Abruf
  /// entsteht (#394). Bis 3.67.5 entstand sie erst, wenn jemand das Video
  /// öffnete, und Handy und Browser warteten beim ersten Mal minutenlang
  /// auf die Umwandlung – auch ein kurzes Vorbeiwischen im Betrachter
  /// stiess sie an.
  ///
  /// Angefragte Fassungen gehen vor: Der Vorrat wartet, bis keine mehr
  /// ansteht, und wandelt dann eine nach der anderen. Er belegt höchstens
  /// die Hälfte von [grenze]; was schon jemand abgespielt hat, verdrängt
  /// er nicht.
  /// Wie viele Fassungen vorgemerkt sind oder gerade entstehen (#535).
  int get offen => _vorrat.length + _laufend.length;

  ///
  /// Auch, wenn die Fassung von [id] gerade entsteht (#767): Wird ihr
  /// Original während der Umwandlung getauscht – die Zeitlupe kommt
  /// Sekunden nach ihrem Clip –, verwirft [_wandle] das Ergebnis, und die
  /// Fassung der neuen Datei entsteht danach aus dem Vorrat.
  void vormerken(Directory zwischenspeicher, String id, File original) {
    final datei = ziel(zwischenspeicher, id);
    if (gescheitert.contains(datei.path) || _vorrat.length >= vorratGrenze) {
      return;
    }
    _vorrat[datei.path] = (zwischenspeicher, id, original);
    _vorratLauf ??= _arbeiteVorrat();
  }

  /// Läuft, bis der Vorrat leer ist. Das `finally` folgt dem letzten
  /// Durchgang ohne Pause; was danach vorgemerkt wird, startet neu.
  Future<void> _arbeiteVorrat() async {
    try {
      while (_vorrat.isNotEmpty) {
        while (_laufend.isNotEmpty) {
          await Future.wait(_laufend.values.toList());
        }
        final schluessel = _vorrat.keys.first;
        final (speicher, id, original) = _vorrat.remove(schluessel)!;
        try {
          if (await _aktuell(ziel(speicher, id), original)) continue;
          if (await _belegt(speicher) > grenze ~/ 2) continue;
          await erzeuge(speicher, id, original);
        } catch (_) {
          // Etwa das Original inzwischen gelöscht: dann eben beim Abruf.
        }
      }
    } finally {
      _vorratLauf = null;
    }
  }

  static Future<int> _belegt(Directory speicher) async {
    if (!await speicher.exists()) return 0;
    var summe = 0;
    await for (final e in speicher.list(followLinks: false)) {
      if (e is File) {
        try {
          summe += await e.length();
        } on FileSystemException {
          // Zwischen Auflisten und Messen gelöscht.
        }
      }
    }
    return summe;
  }

  /// Erzeugt die Fassung (oder wartet auf die schon laufende). Wer so
  /// wartet, hält sie in der Reihe: Sie verfällt nicht und zählt nicht zu
  /// [hoechstensJeBibliothek].
  Future<File?> erzeuge(
    Directory zwischenspeicher,
    String id,
    File original, {
    bool klein = false,
  }) => _einreihen(zwischenspeicher, id, original, gefragt: null, klein: klein);

  Future<File?> _einreihen(
    Directory speicher,
    String id,
    File original, {
    required DateTime? gefragt,
    bool gast = false,
    bool klein = false,
  }) {
    final pfad = ziel(speicher, id, klein: klein).path;
    final schon = _laufend[pfad];
    if (schon != null) {
      if (gefragt == null) _wartend[pfad]?.gefragt = null;
      return schon;
    }
    final auftrag = _Auftrag(
      speicher,
      original,
      pfad,
      gefragt: gefragt,
      gast: gast,
      klein: klein,
    );
    _wartend[pfad] = auftrag;
    _laufend[pfad] = auftrag.fertig.future;
    _weiter();
    return auftrag.fertig.future;
  }

  /// Hält die angefragten Umwandlungen von [speicher] unter
  /// [hoechstensJeBibliothek]: Es gehen die, nach denen am längsten niemand
  /// gefragt hat.
  void _machePlatz(Directory speicher) {
    final eigene = [
      for (final w in _wartend.values)
        if (!w.gast && w.gefragt != null && w.speicher.path == speicher.path) w,
    ]..sort((a, b) => a.gefragt!.compareTo(b.gefragt!));
    for (var i = 0; i <= eigene.length - hoechstensJeBibliothek; i++) {
      _wartend.remove(eigene[i].pfad);
      _beende(eigene[i], null);
    }
  }

  /// Startet die nächste Umwandlung, wenn keine läuft. Was seit
  /// [verwerfenNach] niemand abgefragt hat, verfällt dabei – ohne als
  /// gescheitert zu gelten: Fragt später jemand, kommt sie neu in die Reihe.
  void _weiter() {
    if (_wandelt) return;
    while (_wartend.isNotEmpty) {
      final auftrag = _wartend.remove(_wartend.keys.first)!;
      final gefragt = auftrag.gefragt;
      if (gefragt != null && _uhr().difference(gefragt) > verwerfenNach) {
        _beende(auftrag, null);
        continue;
      }
      _wandelt = true;
      unawaited(_fuehreAus(auftrag));
      return;
    }
  }

  Future<void> _fuehreAus(_Auftrag auftrag) async {
    File? fertig;
    try {
      fertig = await _wandle(
        File(auftrag.pfad),
        auftrag.original,
        klein: auftrag.klein,
      );
    } catch (_) {
      // Etwa kein ffmpeg: nicht bei jedem Abruf neu versuchen.
      gescheitert.add(auftrag.pfad);
    } finally {
      _wandelt = false;
      _beende(auftrag, fertig);
      _weiter();
    }
  }

  void _beende(_Auftrag auftrag, File? fertig) {
    _laufend.remove(auftrag.pfad);
    if (auftrag.gast) _fuerGaeste.remove(auftrag.pfad);
    auftrag.fertig.complete(fertig);
  }

  Future<bool> _aktuell(File datei, File original) async =>
      await datei.exists() &&
      !(await datei.lastModified()).isBefore(await original.lastModified());

  /// Zeit und Grösse von [f]; `null`, wenn es die Datei nicht gibt.
  static Future<(DateTime, int)?> _stand(File f) async {
    final s = await f.stat();
    return s.type == FileSystemEntityType.notFound
        ? null
        : (s.modified, s.size);
  }

  Future<File?> _wandle(File datei, File original, {bool klein = false}) async {
    if (await _aktuell(datei, original)) return datei;
    await datei.parent.create(recursive: true);
    final teil = File('${datei.path}.teil');
    // Wie die Quelle vorher aussah (#767): Der Zwischenspeicher ist nach
    // der Kennung der Aufnahme benannt, und [_aktuell] vergleicht nur Zeiten.
    final quelle = await _stand(original);
    final (:hdr, :sekunden) = await _pruefe(original);
    // Erst auf die lange Seite begrenzen, dann – bei HDR – über lineares
    // Licht auf BT.709 abbilden; ohne das wäre ein HLG-Video vom iPhone
    // in 8 Bit blass und flau.
    final kante = klein ? 1280 : 1920;
    final groesse =
        "scale='if(gt(iw,ih),min($kante,iw),-2)':'if(gt(iw,ih),-2,min($kante,ih))'";
    final filter = hdr
        ? '$groesse,zscale=t=linear:npl=100,format=gbrpf32le,'
              'zscale=p=bt709,tonemap=hable:desat=0,'
              'zscale=t=bt709:m=bt709:r=tv,format=yuv420p'
        : '$groesse,format=yuv420p';
    final r = await DesktopImageTools.laufeBegrenzt(
      ffmpeg,
      grenze: fristFuer(sekunden),
      [
        '-nostdin', '-y', '-loglevel', 'error', //
        '-i', original.path,
        '-map', '0:v:0', '-map', '0:a:0?',
        // Ohne Metadaten: Der Ort steckt beim iPhone im Kopf des Videos, und
        // die Fassung geht auch über geteilte Links hinaus.
        '-map_metadata', '-1',
        '-vf', filter,
        '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '23',
        // Höchstens 8 Mbit/s: Die Fassung muss auch über den Upload daheim
        // oder ein Mobilnetz anlaufen. Ohne Grenze kam ein 4K-Video vom
        // iPhone mit Laub und Wasser auf 24 Mbit/s (#393).
        // Die kleine Stufe (#726) mit 2 Mbit/s für Mobilfunk.
        '-maxrate', klein ? '2M' : '8M', '-bufsize', klein ? '4M' : '16M',
        '-c:a', 'aac', '-b:a', klein ? '96k' : '128k',
        '-movflags', '+faststart',
        '-f', 'mp4', teil.path,
      ],
    );
    // `null`: nach der Frist beendet (#643).
    if (r == null || r.exitCode != 0) {
      gescheitert.add(datei.path);
      if (await teil.exists()) await teil.delete();
      return null;
    }
    // Inzwischen getauscht (#767): Eine Zeitlupe kommt Sekunden nach ihrem
    // Clip, und speichereBearbeitung legt sie über ihn, während ffmpeg noch
    // den Clip liest. Das Ergebnis war jünger als die neue Datei und galt
    // danach als aktuell – im Browser ohne HEVC und im Datensparmodus lief
    // die Zeitlupe in Echtzeit. Kein Fehlschlag: Die nächste Frage wandelt
    // die neue Datei.
    if (await _stand(original) != quelle) {
      if (await teil.exists()) await teil.delete();
      return null;
    }
    await teil.rename(datei.path);
    await begrenzeZwischenspeicher(datei.parent, grenze, behalten: datei);
    return datei;
  }

  /// Ob das Video in HLG oder PQ vorliegt und wie lange es läuft (für
  /// [fristFuer]). ffprobe hat die Frist einer Auskunft (#643, wie #596).
  Future<({bool hdr, double? sekunden})> _pruefe(File original) async {
    try {
      final r = await DesktopImageTools.laufeBegrenzt(
        ffprobe,
        grenze: DesktopImageTools.auskunftsgrenze,
        [
          '-v', 'error', '-select_streams', 'v:0', //
          '-show_entries', 'stream=color_transfer:format=duration',
          '-of', 'json', original.path,
        ],
      );
      if (r == null || r.exitCode != 0) return (hdr: false, sekunden: null);
      final j = jsonDecode('${r.stdout}') as Map;
      final streams = j['streams'] as List?;
      final transfer = streams == null || streams.isEmpty
          ? null
          : (streams.first as Map)['color_transfer'];
      final dauer = (j['format'] as Map?)?['duration'];
      return (
        hdr: transfer == 'arib-std-b67' || transfer == 'smpte2084',
        sekunden: dauer == null ? null : double.tryParse('$dauer'),
      );
    } catch (_) {
      return (hdr: false, sekunden: null);
    }
  }
}

/// Eine Umwandlung in der Reihe von [Videofassungen].
class _Auftrag {
  _Auftrag(
    this.speicher,
    this.original,
    this.pfad, {
    required this.gefragt,
    required this.gast,
    required this.klein,
  });

  final Directory speicher;
  final File original;

  /// Wo die Fassung entsteht ([Videofassungen.ziel]).
  final String pfad;

  /// Über einen geteilten Link angestossen
  /// ([Videofassungen.hoechstensFuerGaeste]).
  final bool gast;

  /// Die kleine Stufe ([Videofassungen.kleinZusatz]).
  final bool klein;

  /// Wann zuletzt jemand nach der Fassung gefragt hat – `null`, wenn ein
  /// Aufrufer selbst auf sie wartet ([Videofassungen.erzeuge]): Dann
  /// verfällt sie nicht.
  DateTime? gefragt;

  final fertig = Completer<File?>();
}
