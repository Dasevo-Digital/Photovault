/// **DV-Bänder Bild für Bild lesen und verlustfrei schneiden (#762).**
///
/// MiniDV, Digital8 und DVCAM legen in jedem Bild Datum und Uhrzeit der
/// Aufnahme ab – nicht als Kopf der Datei, sondern in den Hilfsdaten jedes
/// einzelnen Bildes (VAUX- und Subcode-Pakete 0x62/0x63, IEC 61834). Ein
/// Band, das über FireWire eingespielt wurde, trägt sie unverändert: Wo die
/// Kamera angehalten und später wieder aufgenommen hat, springt die Zeit.
/// Genau daran zerfällt ein Band in seine Aufnahmen, und jede bekommt ihr
/// eigenes Datum.
///
/// **Ohne ffmpeg, in reinem Dart.** ffprobe meldet die Zeit nur für das
/// erste Bild, und unter macOS darf die App ohnehin kein fremdes Programm
/// starten (siehe `flugvideo.dart`). Ein DV-Bild hat eine feste Gestalt:
/// 10 (NTSC) oder 12 (PAL) Folgen zu 150 Blöcken à 80 Bytes, jede Folge
/// beginnt mit einem Kopf-, zwei Subcode- und drei VAUX-Blöcken. Gesucht
/// wird diese Gestalt, nicht ein Container – so gilt dasselbe für rohe
/// `.dv`-Dateien, für DV in AVI (Typ 1 und 2) und in QuickTime.
///
/// **Geschnitten wird an Bildgrenzen und ohne neu zu kodieren:** Jedes DV-
/// Bild steht für sich (keine Bezüge auf Nachbarbilder) und trägt seinen
/// Ton in sich. Eine Szene sind deshalb genau die Bytes ihrer Bilder,
/// hintereinander als rohe DV-Datei – Bild und Ton bitgleich zum Band.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Bytes je DIF-Block.
const dvBlock = 80;

/// Bytes je DIF-Folge (150 Blöcke).
const dvFolge = 150 * dvBlock;

/// Was am Anfang einer Folge gelesen wird: Kopf, zwei Subcode- und drei
/// VAUX-Blöcke.
const _kopfbereich = 6 * dvBlock;

/// So weit wird hinter dem erwarteten Platz nach dem nächsten Bild
/// gesucht. In AVI liegt dazwischen der Ton (einige KB), in QuickTime ein
/// ganzer Tonblock (bis etwa eine Sekunde, gut 200 KB).
const _suchweite = 8 * 1024 * 1024;

/// So weit wird am Anfang nach dem ersten Bild gesucht – hinter dem Kopf
/// eines Containers, der bei drei Stunden Band einige MB haben kann.
const _ersteSuchweite = 64 * 1024 * 1024;

/// Bildgrösse eines DV-Bildes (DV25): PAL 144000, NTSC 120000 Bytes.
int dvBildgroesse(bool pal) => (pal ? 12 : 10) * dvFolge;

/// Bilder je Sekunde: PAL 25, NTSC 29,97.
double dvBildrate(bool pal) => pal ? 25 : 30000 / 1001;

/// Ob in [b] ab [o] ein DV-Bild beginnt: der Kopfblock der ersten Folge
/// (Kanal 0), gefolgt von zwei Subcode- und drei VAUX-Blöcken mit den
/// richtigen Nummern. Geprüft wird die Blockart (SCT), Folge und
/// Blocknummer – die freien Bits (Arb) setzt jedes Gerät anders.
///
/// Sechs Blockköpfe in fester Folge kommen in Ton- oder Bilddaten
/// praktisch nicht zufällig vor; ein einzelnes `1F 07 00` schon.
bool istDvBildanfang(Uint8List b, int o) {
  if (o < 0 || o + _kopfbereich > b.length) return false;
  // Kopf: SCT 0, Folge 0, Kanal 0, Block 0; Byte 3 trägt das DSF-Bit und
  // sonst nur feste Einsen.
  if (b[o] & 0xE0 != 0x00 ||
      b[o + 1] & 0xF8 != 0x00 ||
      b[o + 2] != 0x00 ||
      b[o + 3] & 0x7F != 0x3F) {
    return false;
  }
  const arten = [1, 1, 2, 2, 2];
  const nummern = [0, 1, 0, 1, 2];
  for (var k = 0; k < 5; k++) {
    final s = o + (k + 1) * dvBlock;
    if (b[s] >> 5 != arten[k] ||
        b[s + 1] & 0xF8 != 0x00 ||
        b[s + 2] != nummern[k]) {
      return false;
    }
  }
  return true;
}

/// Eine zweistellige BCD-Zahl aus [byte]; [zehner] maskiert die Bits der
/// Zehnerstelle (die übrigen sind Kennbits). `null` bei „unbekannt“
/// (Einerstelle über 9, meist 0xF).
int? _bcd(int byte, int zehner) {
  final einer = byte & 0x0F;
  if (einer > 9) return null;
  final z = (byte >> 4) & zehner;
  if (z > 9) return null;
  return z * 10 + einer;
}

/// Datum und Uhrzeit der Aufnahme aus den Paketen einer Folge – als
/// Sekunden seit 1970 für die **Wanduhrzeit der Kamera**, als wäre sie UTC
/// (die Kamera kennt keine Zone). `null`, wenn eins von beiden fehlt.
///
/// [b] ab [o] sind die ersten sechs Blöcke einer Folge. Gesucht wird in
/// den VAUX-Blöcken (15 Pakete zu 5 Bytes je Block) und im Subcode (6
/// Pakete je Block, hinter 3 Bytes Kennung), jeweils das erste gültige.
int? dvAufnahmezeit(Uint8List b, int o) {
  if (o < 0 || o + _kopfbereich > b.length) return null;
  ({int j, int m, int t})? datum;
  ({int h, int min, int s})? zeit;
  void pruefe(int p) {
    switch (b[p]) {
      case 0x62 when datum == null:
        final t = _bcd(b[p + 2], 0x03);
        final m = _bcd(b[p + 3], 0x01);
        final j = _bcd(b[p + 4], 0x0F);
        if (t == null || m == null || j == null) return;
        if (t < 1 || t > 31 || m < 1 || m > 12) return;
        datum = (j: j < 70 ? 2000 + j : 1900 + j, m: m, t: t);
      case 0x63 when zeit == null:
        final s = _bcd(b[p + 2], 0x07);
        final min = _bcd(b[p + 3], 0x07);
        final h = _bcd(b[p + 4], 0x03);
        if (s == null || min == null || h == null) return;
        if (s > 59 || min > 59 || h > 23) return;
        zeit = (h: h, min: min, s: s);
    }
  }

  for (var k = 3; k < 6; k++) {
    for (var i = 0; i < 15; i++) {
      pruefe(o + k * dvBlock + 3 + i * 5);
    }
  }
  for (var k = 1; k < 3; k++) {
    for (var i = 0; i < 6; i++) {
      pruefe(o + k * dvBlock + 6 + i * 8);
    }
  }
  final d = datum, z = zeit;
  if (d == null || z == null) return null;
  final w = DateTime.utc(d.j, d.m, d.t, z.h, z.min, z.s);
  // 31. Februar und Ähnliches: DateTime rechnet es in den März um.
  if (w.month != d.m || w.day != d.t) return null;
  return w.millisecondsSinceEpoch ~/ 1000;
}

/// Ein ganzes DV-Band: wo jedes Bild liegt und wann es aufgenommen wurde.
class DvBand {
  DvBand({required this.pal, required this.versaetze, required this.zeiten})
    : assert(versaetze.length == zeiten.length);

  /// PAL (625/50) oder NTSC (525/60).
  final bool pal;

  /// Wo jedes Bild in der Datei beginnt.
  final Int64List versaetze;

  /// Aufnahmezeit jedes Bildes (siehe [dvAufnahmezeit]), `-1` ohne.
  final Int64List zeiten;

  int get bilder => versaetze.length;
  int get bildgroesse => dvBildgroesse(pal);
  double get bildrate => dvBildrate(pal);
  double get dauer => bilder / bildrate;

  /// Ob überhaupt ein Bild eine Aufnahmezeit trägt. Digitalisierte
  /// Analogbänder (über einen DV-Wandler) tragen meist keine.
  bool get hatZeiten => zeiten.any((z) => z >= 0);

  /// Das Bild, das bei [sekunde] gezeigt wird.
  int bildBei(double sekunde) =>
      (sekunde * bildrate).round().clamp(0, math.max(0, bilder - 1));

  /// Die Aufnahmezeit des ersten Bildes ab [bild], das eine trägt – höchstens
  /// [suchweite] Bilder weit. Als Ortszeit, wie die Kamera sie zeigte.
  DateTime? zeitAb(int bild, {int suchweite = 250}) {
    final bis = math.min(bilder, bild + suchweite);
    for (var i = math.max(0, bild); i < bis; i++) {
      final z = zeiten[i];
      if (z >= 0) {
        final u = DateTime.fromMillisecondsSinceEpoch(z * 1000, isUtc: true);
        return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
      }
    }
    return null;
  }

  /// Wo eine neue Aufnahme beginnt – die Bildnummern, an denen die Zeit
  /// springt (siehe [dvZeitsprunge]).
  List<int> szenengrenzen() => dvZeitsprunge(zeiten, bildrate);
}

/// Die Bilder, an denen eine neue Aufnahme beginnt.
///
/// In einer Aufnahme läuft die Zeit im Takt der Bilder mit: Zwischen zwei
/// Bildern vergeht höchstens so viel, wie sie auseinanderliegen, plus eine
/// Sekunde Rundung (die Uhr zählt ganze Sekunden). Läuft sie rückwärts oder
/// springt sie weiter, beginnt eine neue Aufnahme – aber nur, wenn die
/// folgenden Bilder die neue Zeit bestätigen. Ein einzelnes Bild mit
/// verrauschter Zeit (Bandfehler) bleibt so ein Ausreisser und keine
/// eigene Szene. Bilder ohne Zeit zählen nicht.
///
/// Szenen unter [mindestbilder] Bildern verschwinden in der vorigen.
List<int> dvZeitsprunge(
  Int64List zeiten,
  double bildrate, {
  int bestaetigung = 3,
  int mindestbilder = 6,
}) {
  bool passt(int vonBild, int vonZeit, int bild, int zeit) {
    final d = zeit - vonZeit;
    return d >= 0 && d <= (bild - vonBild) / bildrate + 1.5;
  }

  final grenzen = <int>[];
  int? letzteZeit;
  var letztesBild = -1;
  for (var i = 0; i < zeiten.length; i++) {
    final t = zeiten[i];
    if (t < 0) continue;
    if (letzteZeit == null || passt(letztesBild, letzteZeit, i, t)) {
      letzteZeit = t;
      letztesBild = i;
      continue;
    }
    // Ein Sprung – bestätigt ihn, was folgt?
    var bestaetigt = 0, widerlegt = false;
    for (var k = i + 1; k < zeiten.length && bestaetigt < bestaetigung; k++) {
      final u = zeiten[k];
      if (u < 0) continue;
      if (passt(i, t, k, u)) {
        bestaetigt++;
      } else {
        widerlegt = true;
        break;
      }
    }
    if (widerlegt) continue;
    if (grenzen.isEmpty || i - grenzen.last >= mindestbilder) {
      if (i >= mindestbilder || grenzen.isNotEmpty) grenzen.add(i);
    }
    letzteZeit = t;
    letztesBild = i;
  }
  // Die letzte Szene zu kurz: in die vorige.
  while (grenzen.isNotEmpty && zeiten.length - grenzen.last < mindestbilder) {
    grenzen.removeLast();
  }
  return grenzen;
}

/// Ein Auftrag für [leseDvStueck] – reist in ein eigenes Isolat.
typedef DvLeseauftrag = ({String pfad, int ab, int hoechstens, bool? pal});

/// Was [leseDvStueck] gefunden hat.
class DvStueck {
  const DvStueck({
    required this.versaetze,
    required this.zeiten,
    required this.weiter,
    required this.fertig,
    required this.laenge,
    this.pal,
    this.mehrkanal = false,
  });

  final Int64List versaetze;
  final Int64List zeiten;

  /// Wo das nächste Stück weitersucht.
  final int weiter;
  final bool fertig;

  /// Grösse der Datei, für den Fortschritt.
  final int laenge;
  final bool? pal;

  /// DVCPRO50/HD: mehrere Kanäle je Bild – hier nicht unterstützt.
  final bool mehrkanal;
}

/// Liest ab [DvLeseauftrag.ab] höchstens [DvLeseauftrag.hoechstens] Bilder
/// – synchron, für ein eigenes Isolat (siehe `berechne`). Die Datei wird
/// dabei nur gelesen, nie geschrieben.
DvStueck leseDvStueck(DvLeseauftrag a) {
  final datei = File(a.pfad).openSync();
  try {
    final laenge = datei.lengthSync();
    final versaetze = <int>[];
    final zeiten = <int>[];
    var pal = a.pal;
    var pos = a.ab;
    final kopf = Uint8List(_kopfbereich);
    var fertig = false;
    while (versaetze.length < a.hoechstens) {
      final o = _findeBild(
        datei,
        pos,
        laenge,
        a.ab == 0 && versaetze.isEmpty ? _ersteSuchweite : _suchweite,
      );
      if (o == null) {
        fertig = true;
        break;
      }
      _lies(datei, o, kopf);
      if (pal == null) {
        pal = kopf[3] & 0x80 != 0;
        // Ein zweiter Kanal gleich hinter dem ersten (DVCPRO50/HD): Das
        // Bild wäre doppelt so lang, und ein Schnitt nähme nur die Hälfte.
        final zweiter = Uint8List(4);
        if (o + dvBildgroesse(pal) + 4 <= laenge) {
          _lies(datei, o + dvBildgroesse(pal), zweiter);
          if (zweiter[0] & 0xE0 == 0 &&
              zweiter[1] & 0x08 != 0 &&
              zweiter[2] == 0) {
            return DvStueck(
              versaetze: Int64List(0),
              zeiten: Int64List(0),
              weiter: laenge,
              fertig: true,
              laenge: laenge,
              pal: pal,
              mehrkanal: true,
            );
          }
        }
      }
      final groesse = dvBildgroesse(pal);
      if (o + groesse > laenge) {
        fertig = true;
        break;
      }
      var zeit = dvAufnahmezeit(kopf, 0);
      if (zeit == null) {
        // Manche Geräte schreiben die Zeit nur in jede zweite Folge.
        _lies(datei, o + dvFolge, kopf);
        zeit = dvAufnahmezeit(kopf, 0);
      }
      versaetze.add(o);
      zeiten.add(zeit ?? -1);
      pos = o + groesse;
    }
    if (pos >= laenge) fertig = true;
    return DvStueck(
      versaetze: Int64List.fromList(versaetze),
      zeiten: Int64List.fromList(zeiten),
      weiter: pos,
      fertig: fertig,
      laenge: laenge,
      pal: pal,
    );
  } finally {
    datei.closeSync();
  }
}

void _lies(RandomAccessFile datei, int pos, Uint8List ziel) {
  datei.setPositionSync(pos);
  final n = datei.readIntoSync(ziel);
  if (n < ziel.length) ziel.fillRange(n, ziel.length, 0);
}

/// Wo ab [ab] das nächste DV-Bild beginnt, oder `null` innerhalb von
/// [weite] Bytes.
int? _findeBild(RandomAccessFile datei, int ab, int laenge, int weite) {
  if (ab + _kopfbereich > laenge) return null;
  final erst = Uint8List(_kopfbereich);
  _lies(datei, ab, erst);
  if (istDvBildanfang(erst, 0)) return ab;
  const stueck = 64 * 1024;
  final puffer = Uint8List(stueck + _kopfbereich);
  final ende = math.min(laenge, ab + weite);
  for (var pos = ab; pos + _kopfbereich <= ende; pos += stueck) {
    datei.setPositionSync(pos);
    final n = datei.readIntoSync(puffer);
    final grenze = math.min(stueck, n - _kopfbereich + 1);
    for (var i = 0; i < grenze; i++) {
      // Vorab nur die drei Bytes, die fast nie zusammen stehen.
      if (puffer[i + 2] != 0 ||
          puffer[i + 1] & 0xF8 != 0 ||
          puffer[i] & 0xE0 != 0) {
        continue;
      }
      if (istDvBildanfang(puffer, i)) return pos + i;
    }
  }
  return null;
}

/// Ob [pfad] nach dem Anfang ein DV-Band sein kann: rohes DV, AVI oder
/// QuickTime. MP4, MPEG und Matroska tragen kein DV, das lohnte das Suchen.
bool kannDvSein(String pfad) {
  RandomAccessFile? datei;
  try {
    datei = File(pfad).openSync();
    final kopf = Uint8List(_kopfbereich);
    final n = datei.readIntoSync(kopf);
    if (n >= _kopfbereich && istDvBildanfang(kopf, 0)) return true;
    if (n < 12) return false;
    final marke = String.fromCharCodes(kopf.sublist(0, 4));
    if (marke == 'RIFF') {
      return String.fromCharCodes(kopf.sublist(8, 11)) == 'AVI';
    }
    final kasten = String.fromCharCodes(kopf.sublist(4, 8));
    if (kasten == 'ftyp') {
      return String.fromCharCodes(kopf.sublist(8, 10)) == 'qt';
    }
    return const {'moov', 'mdat', 'wide', 'free', 'skip'}.contains(kasten);
  } catch (_) {
    return false;
  } finally {
    datei?.closeSync();
  }
}

/// Ein Auftrag für [schreibeDvSzene] – reist in ein eigenes Isolat.
typedef DvSchnittauftrag = ({
  String quelle,
  String ziel,
  Int64List versaetze,
  int bildgroesse,
});

/// Schreibt die Bilder an [DvSchnittauftrag.versaetze] hintereinander nach
/// [DvSchnittauftrag.ziel] – eine rohe DV-Datei, Bild für Bild bitgleich
/// zum Band. Liegen die Bilder lückenlos (rohes DV), in grossen Stücken.
/// Gibt die Zahl der geschriebenen Bytes zurück.
int schreibeDvSzene(DvSchnittauftrag a) {
  final quelle = File(a.quelle).openSync();
  final ziel = File(a.ziel).openSync(mode: FileMode.writeOnly);
  try {
    final v = a.versaetze;
    final g = a.bildgroesse;
    var geschrieben = 0;
    const jeStueck = 56; // gut 8 MB bei PAL
    final puffer = Uint8List(g * jeStueck);
    var i = 0;
    while (i < v.length) {
      // So viele Bilder, wie lückenlos hintereinanderliegen.
      var n = 1;
      while (n < jeStueck && i + n < v.length && v[i + n] == v[i] + n * g) {
        n++;
      }
      final teil = Uint8List.sublistView(puffer, 0, n * g);
      quelle.setPositionSync(v[i]);
      if (quelle.readIntoSync(teil) != teil.length) {
        throw const FileSystemException('DV-Band endet mitten im Bild');
      }
      ziel.writeFromSync(teil);
      geschrieben += teil.length;
      i += n;
    }
    ziel.flushSync();
    return geschrieben;
  } finally {
    quelle.closeSync();
    ziel.closeSync();
  }
}
