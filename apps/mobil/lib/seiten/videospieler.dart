import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kern/db/database.dart';
import 'package:video_player/video_player.dart';

import '../lokal/geraetefoto.dart';
import '../sitzung.dart';

/// Ab welcher Datenrate ein Original über das Netz als schwer gilt.
///
/// Ein iPhone filmt 4K mit HDR und rund 50 Mbit/s – mehr, als der Upload
/// eines Anschlusses daheim oder ein Mobilnetz verlässlich liefert. Kommt
/// es langsamer, als es abspielt, fängt der Spieler nicht an: Bis 0.19.4
/// blieb die Seite dann schwarz (#393).
const schwerAbBitProSekunde = 20 * 1000 * 1000;

/// Ob das Original von [a] über das Netz zu schwer ist, um verlässlich
/// anzulaufen ([schwerAbBitProSekunde]). Ohne Dauer oder Grösse nicht.
bool istSchweresVideo(AssetData a) {
  final dauer = a.durationSeconds;
  if (dauer == null || dauer <= 0 || a.fileSizeBytes <= 0) return false;
  return a.fileSizeBytes * 8 / dauer > schwerAbBitProSekunde;
}

/// Ob sich über Mobilfunk die kleine Fassung des Servers lohnt (#726):
/// nicht für ein Original, das ohnehin klein ist – etwa das Video eines Live
/// Photos mit ein paar MB. Man wartete sonst auf eine Umwandlung, die kaum
/// etwas spart. Ohne Dauer oder Grösse ja.
bool lohntKleineFassung(AssetData a) {
  if (a.fileSizeBytes > 0 && a.fileSizeBytes <= kleinGenugBytes) return false;
  final dauer = a.durationSeconds;
  if (dauer == null || dauer <= 0 || a.fileSizeBytes <= 0) return true;
  return a.fileSizeBytes * 8 / dauer > kleinBitProSekunde;
}

/// Bis zu dieser Grösse spielt auch „sparsam“ das Original.
const kleinGenugBytes = 5 * 1000 * 1000;

/// Bis zu dieser Datenrate ist das Original nicht grösser als die kleine
/// Fassung des Servers (2 Mbit/s Bild, 96 kbit/s Ton, etwas Spielraum).
const kleinBitProSekunde = 3 * 1000 * 1000;

/// Ob [c] die leichte Fassung des Servers spielt (`abspielbar`: H.264 bis
/// 1080p, HDR auf SDR abgebildet, Index am Anfang) und nicht das Original.
bool spieltLeichteFassung(VideoPlayerController c) =>
    c.dataSourceType == DataSourceType.network &&
    Uri.parse(c.dataSource).path.endsWith('/abspielbar');

/// Ob [c] das Video mit dem Token der App vom Server holt. Ein Apple TV,
/// dem iOS das Video per AirPlay gibt, holt es selbst – ohne das Token, und
/// der Server sagte ihm 401 (#542). Ein Video vom Telefon selbst schickt
/// iOS dagegen mit.
bool brauchtFernsehadresse(VideoPlayerController c) =>
    c.dataSourceType == DataSourceType.network && c.httpHeaders.isNotEmpty;

/// Eine Adresse ohne Token für [art] (`wiedergabe` oder `abspielbar`) des
/// Videos [id] – vier Stunden gültig, nur für dieses Video (#542). `null`,
/// wenn es keine gibt: ohne Server, oder ein älterer Server kennt sie nicht.
Future<Uri?> fernsehadresse(Sitzung sitzung, String id, String art) async {
  final verbindung = sitzung.abgleich?.verbindung;
  if (verbindung == null) return null;
  try {
    final j = await verbindung.schicke(
      'api/v1/aufnahmen/${Uri.encodeComponent(id)}/fernsehadresse',
      {'art': art},
      zeitlimit: const Duration(seconds: 15),
    );
    final adresse = j['adresse'];
    return adresse is String ? verbindung.adresse(adresse) : null;
  } on Object {
    return null;
  }
}

/// Ob ein Video steht, ohne dass jemand angehalten hat (#393, #395).
///
/// Gemessen am Fortschritt der Position, nicht an
/// [VideoPlayerValue.isPlaying]: Das ist unter Android auch beim Puffern
/// falsch, und ein Video, das erst lief und dann stockt, fiele sonst nie
/// auf. Bis 0.19.5 griff der Wächter des Betrachters deshalb nur unter
/// iOS und nur, wenn das Original gar nicht anlief.
class Stillstand {
  Stillstand({this.grenze = const Duration(seconds: 6)});

  /// So lange darf die Position stehen. Im eigenen Netz läuft ein Video
  /// nach einem Bruchteil davon an.
  final Duration grenze;

  Duration? _zuletzt;
  DateTime? _seit;
  var _warAngehalten = false;

  /// Der Stand von [v] um [jetzt]: `true`, wenn die Position seit [grenze]
  /// nicht vorankam. Angehalten oder am Ende steht nichts.
  bool steht(
    VideoPlayerValue v, {
    required bool angehalten,
    required DateTime jetzt,
  }) {
    final ende = v.duration > Duration.zero && v.position >= v.duration;
    final seit = _seit;
    // Nach dem Weiterspielen beginnt die Frist neu.
    final neu = angehalten || _warAngehalten;
    _warAngehalten = angehalten;
    if (neu || ende || seit == null || v.position != _zuletzt) {
      _zuletzt = v.position;
      _seit = jetzt;
      return false;
    }
    return jetzt.difference(seit) >= grenze;
  }
}

/// Ein fertig geladener Spieler für das Video [a] – wie im Browser: was der
/// Betrachter abspielt (gekürzt, sonst das Original), von hier, wenn es
/// hier liegt (geholt oder, unverändert gesichert, in der Mediathek des
/// Telefons), sonst vom Server mit Teilabruf.
///
/// Statt des Originals die leichte Fassung des Servers (`abspielbar`):
/// - **wenn das Telefon das Original nicht spielt** – HEVC auf älteren
///   Android-Geräten. Sie entsteht beim ersten Mal; [wandelt] meldet, dass
///   gewartet wird, und solange [abgebrochen] nicht `true` sagt, fragt der
///   Spieler jede Sekunde nach.
/// - **bei einem schweren Original** ([istSchweresVideo]), sobald sie
///   bereitliegt. Liegt sie noch nicht bereit, stösst schon die Frage ihre
///   Umwandlung an; läuft das Original dann nicht an, holt der Betrachter
///   sie mit [leicht] (#393).
/// - **mit [leicht]** gleich und nur sie.
///
/// Über Mobilfunk nach der Einstellung (#726, [Sitzung.videosJetzt]):
/// „sparsam“ holt statt alledem die kleine Fassung des Servers
/// (`abspielbar?stufe=klein`, rund 720p mit 2 Mbit/s) – ein älterer Server
/// kennt sie nicht und schickt die leichte. Entsteht auch sie nicht, geht
/// es weiter wie ohne Sparen. „original“ nimmt auch ein schweres Original
/// zuerst. Was schon auf dem Telefon liegt, kostet nichts und geht immer
/// vor.
///
/// Mit [fuerFernseher] (AirPlay, #542) holt der Spieler, was vom Server
/// kommt, über eine [fernsehadresse] statt mit dem Token der App – immer
/// in der gewohnten Grösse.
Future<VideoPlayerController> videospieler(
  Sitzung sitzung,
  AssetData a, {
  VoidCallback? wandelt,
  bool Function()? abgebrochen,
  bool leicht = false,
  bool fuerFernseher = false,
}) async {
  final rel = a.trimmedRelativePath ?? a.relativePath;
  final hier = sitzung.paths.absolute(rel);
  if (!leicht && await hier.exists()) {
    final c = VideoPlayerController.file(File(hier.path));
    if (await _bereit(c)) return c;
  }
  if (!leicht) {
    if (await _vomTelefon(sitzung, a) case final c?) return c;
  }
  final abgleich = sitzung.abgleich;
  final v = sitzung.verbindung;
  if (abgleich == null || v == null) throw StateError('ohne Server');
  final kopf = {'authorization': 'Bearer ${v.token}'};
  final pfad = 'api/v1/aufnahmen/${Uri.encodeComponent(a.id)}/abspielbar';

  Future<VideoPlayerController> vomServer(String art, Uri mitToken) async {
    if (fuerFernseher) {
      if (await fernsehadresse(sitzung, a.id, art) case final ohne?) {
        return VideoPlayerController.networkUrl(ohne);
      }
    }
    return VideoPlayerController.networkUrl(mitToken, httpHeaders: kopf);
  }

  // 200: liegt bereit, 202: entsteht gerade, sonst geht es nicht. Dazu, ob
  // der Server die kleine Stufe bestätigt hat (siehe [bestaetigtKlein]).
  Future<({int status, bool klein})?> nachfrage({bool klein = false}) async {
    try {
      // Kurz: Die Frage steht vor dem Original, und ohne Antwort sähe man
      // sonst bis zu fünf Minuten nur den Kreis (#395).
      final r = await abgleich.verbindung.anfrage(
        'GET',
        '$pfad?${klein ? 'stufe=klein&' : ''}pruefen=1',
        zeitlimit: const Duration(seconds: 15),
      );
      return (status: r.statusCode, klein: bestaetigtKlein(r.body));
    } on Object {
      return null;
    }
  }

  Future<int?> frage() async => (await nachfrage())?.status;

  Future<VideoPlayerController?> leichteFassung({bool klein = false}) async {
    final c = await vomServer(
      'abspielbar',
      abgleich.verbindung.adresse(
        pfad,
        klein ? const {'stufe': 'klein'} : null,
      ),
    );
    return await _bereit(c) ? c : null;
  }

  final weise = fuerFernseher
      ? VideosMobil.normal
      : await sitzung.videosJetzt();
  if (weise == VideosMobil.sparsam && lohntKleineFassung(a)) {
    // Liegt sie schon bereit, ohne Hinweis aufs Umwandeln.
    var gemeldet = false;
    for (var i = 0; i < 900; i++) {
      if (abgebrochen?.call() ?? false) throw StateError('abgebrochen');
      final antwort = await nachfrage(klein: true);
      // Ein Server vor dieser Fassung übergeht die Stufe und wandelt die
      // gewohnte Fassung um; auf die warten hiesse bis zu 15 Minuten für
      // eine grosse Datei. Dann sofort weiter wie bei „Normal“.
      if (antwort == null || !antwort.klein) break;
      final status = antwort.status;
      if (status == 200) {
        if (await leichteFassung(klein: true) case final c?) return c;
        break;
      }
      if (status != 202) break;
      if (!gemeldet) wandelt?.call();
      gemeldet = true;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  if (!leicht) {
    if (weise != VideosMobil.original &&
        istSchweresVideo(a) &&
        await frage() == 200) {
      if (await leichteFassung() case final c?) return c;
    }
    final direkt = await vomServer(
      'wiedergabe',
      abgleich.verbindung.adresse(
        'api/v1/dateien/${rel.split('/').map(Uri.encodeComponent).join('/')}',
      ),
    );
    if (await _bereit(direkt)) return direkt;
  }

  wandelt?.call();
  for (var i = 0; i < 900; i++) {
    if (abgebrochen?.call() ?? false) throw StateError('abgebrochen');
    final status = await frage();
    if (status == 200) {
      if (await leichteFassung() case final c?) return c;
      break;
    }
    if (status != 202) break;
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  throw StateError('nicht abspielbar');
}

/// Ob die Antwort [body] des Servers auf `abspielbar?stufe=klein` die
/// kleine Stufe bestätigt (#726). Ein älterer Server kennt sie nicht,
/// antwortet für die gewohnte Fassung und sagt das nicht dazu.
@visibleForTesting
bool bestaetigtKlein(String body) {
  try {
    final j = jsonDecode(body);
    return j is Map && j['stufe'] == 'klein';
  } on FormatException {
    return false;
  }
}

/// Das Video aus der Mediathek des Telefons, wenn es dort unverändert
/// liegt (siehe [Geraetefotos.videoQuelle]).
Future<VideoPlayerController?> _vomTelefon(Sitzung sitzung, AssetData a) async {
  final d = sitzung.sicherung;
  if (d == null || a.type != 'VIDEO') return null;
  final quelle = await Geraetefotos(d).videoQuelle(a);
  if (quelle == null) return null;
  final c = quelle.scheme == 'content'
      ? VideoPlayerController.contentUri(quelle)
      : VideoPlayerController.file(File.fromUri(quelle));
  return await _bereit(c) ? c : null;
}

/// Lädt [c]; ein Video ohne Bild (Breite 0) zählt wie ein Fehler – so
/// zeigt sich ein Format, das das Gerät nicht dekodiert.
Future<bool> _bereit(VideoPlayerController c) async {
  try {
    await c.initialize();
    if (c.value.size.width > 0) return true;
  } catch (_) {
    // Nicht abspielbar – der nächste Weg.
  }
  await c.dispose();
  return false;
}
