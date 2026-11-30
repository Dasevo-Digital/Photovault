/// Wo die Kamera scharfgestellt hat (#511, angeregt von digiKam 8.8).
///
/// Gelesen wird beim Einblenden aus der Originaldatei, nicht beim Import:
/// So gilt es sofort für alle vorhandenen Fotos, braucht keine Spalte und
/// keinen Abgleich. Die Angaben stehen in den Herstellerdaten (MakerNotes),
/// die `package:exif` für die meisten Marken nicht oder nur teilweise
/// entschlüsselt – deshalb ein eigener, kleiner TIFF-Leser:
///
/// | Quelle | Angabe |
/// |---|---|
/// | Fujifilm | `FocusPixel` (0x1023), Bildpunkte im vollen Bild |
/// | OM System, Olympus | `CameraSettings` (0x2020) → `AFPointSelected` (0x0305), Anteile |
/// | Canon | `AFInfo2` (0x0026) bzw. `AFInfo3` (0x003c): Felder um die Bildmitte, die scharfen per Bitmaske |
/// | Sony | `FocusLocation` (0x2027): Breite, Höhe, x, y |
/// | Panasonic | `AFPointPosition` (0x004d), `AFAreaSize` (0x00de), Anteile |
/// | alle | EXIF `SubjectLocation` (0xa214), `SubjectArea` (0x9214) |
///
/// Nikon verschlüsselt seine AF-Angaben je nach Modell und fehlt deshalb.
/// Alle Herstellerangaben beziehen sich auf das Bild, wie der Sensor es
/// liefert; gedreht wird hier auf die Lage, in der das Foto erscheint
/// (EXIF `Orientation`).
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:exif/exif.dart' as exif;

/// Ein scharfgestellter Bereich als Anteile des aufrecht gezeigten Bildes.
class Fokusbereich {
  const Fokusbereich(this.links, this.oben, this.breite, this.hoehe);

  final double links;
  final double oben;
  final double breite;
  final double hoehe;

  @override
  String toString() =>
      'Fokusbereich(${links.toStringAsFixed(3)}, ${oben.toStringAsFixed(3)}, '
      '${breite.toStringAsFixed(3)}, ${hoehe.toStringAsFixed(3)})';
}

/// Woher die Angabe stammt – für die Anzeige („Fujifilm“, „EXIF“ …).
class Fokusangabe {
  const Fokusangabe(this.bereiche, this.quelle);

  final List<Fokusbereich> bereiche;
  final String quelle;
}

/// Liest die Fokusangabe aus [datei] oder `null`, wenn die Datei keine
/// enthält oder das Format nicht passt. Gelesen werden höchstens die
/// ersten 8 MB; die Angaben stehen bei allen untersuchten Formaten vorne.
Future<Fokusangabe?> liesFokuspunkt(File datei) async {
  RandomAccessFile? zugriff;
  try {
    zugriff = await datei.open();
    final laenge = math.min(await zugriff.length(), 8 << 20);
    final bytes = await zugriff.read(laenge);
    return fokuspunktAusBytes(bytes) ?? await _ausHeic(bytes);
  } on FileSystemException {
    return null;
  } finally {
    await zugriff?.close();
  }
}

/// Wie [liesFokuspunkt], für Bytes im Speicher. Wirft nie: Eine kaputte
/// Datei ist keine Fokusangabe.
Fokusangabe? fokuspunktAusBytes(Uint8List b) {
  try {
    final tiff = _findeTiff(b, 0);
    if (tiff == null) return null;
    return _auswerten(tiff);
  } on RangeError {
    return null;
  } on FormatException {
    return null;
  }
}

/// HEIC (iPhone): Den Container liest `package:exif`; gebraucht wird nur
/// `SubjectArea` – iPhones schreiben dort, wohin sie scharfgestellt haben.
Future<Fokusangabe?> _ausHeic(Uint8List b) async {
  if (b.length < 12 || String.fromCharCodes(b.sublist(4, 8)) != 'ftyp') {
    return null;
  }
  try {
    final tags = await exif.readExifFromBytes(b, details: false);
    List<int> zahlen(String name) => [
      for (final v in tags[name]?.values.toList() ?? const <Object?>[])
        if (v is int) v,
    ];
    final bereich = zahlen('EXIF SubjectArea');
    final breite = zahlen('EXIF ExifImageWidth');
    final hoehe = zahlen('EXIF ExifImageLength');
    if (bereich.length < 2 || breite.isEmpty || hoehe.isEmpty) return null;
    final (w, h) = (breite.first, hoehe.first);
    if (w <= 0 || h <= 0) return null;
    final x = bereich[0] / w, y = bereich[1] / h;
    final r = switch (bereich.length) {
      3 => _Rechteck.umMitte(x, y, bereich[2] / w, bereich[2] / h),
      4 => _Rechteck.umMitte(x, y, bereich[2] / w, bereich[3] / h),
      _ => _Rechteck.umMitte(x, y, 0, 0),
    };
    if (r == null) return null;
    final lage = zahlen('Image Orientation');
    return Fokusangabe([
      _gedreht(r.mitMindestgroesse(h / w), lage.isEmpty ? 1 : lage.first),
    ], 'EXIF');
  } catch (_) {
    return null;
  }
}

// ---------------------------------------------------------------------------
// Container
// ---------------------------------------------------------------------------

/// Der TIFF-Kopf, in dem die EXIF-Angaben stehen: im JPEG im APP1-Block,
/// in TIFF-artigen RAW-Formaten am Anfang, im RAF im eingebetteten JPEG.
_Tiff? _findeTiff(Uint8List b, int start) {
  if (b.length < start + 16) return null;
  // JPEG
  if (b[start] == 0xFF && b[start + 1] == 0xD8) {
    var o = start + 2;
    while (o + 4 <= b.length) {
      if (b[o] != 0xFF) return null;
      final marke = b[o + 1];
      if (marke == 0xD9 || marke == 0xDA) return null;
      final laenge = b[o + 2] << 8 | b[o + 3];
      if (marke == 0xE1 &&
          o + 10 <= b.length &&
          String.fromCharCodes(b.sublist(o + 4, o + 8)) == 'Exif') {
        return _Tiff.kopf(b, o + 10);
      }
      o += 2 + laenge;
    }
    return null;
  }
  // RAF: „FUJIFILMCCD-RAW“, Versatz des eingebetteten JPEG bei 84.
  if (String.fromCharCodes(b.sublist(start, start + 15)) == 'FUJIFILMCCD-RAW') {
    final versatz = ByteData.sublistView(b).getUint32(start + 84);
    return _findeTiff(b, start + versatz);
  }
  // TIFF und TIFF-artige RAW-Formate (CR2, NEF, ARW, DNG, ORF, RW2 …).
  final a = b[start], c = b[start + 1];
  if ((a == 0x49 && c == 0x49) || (a == 0x4D && c == 0x4D)) {
    return _Tiff.kopf(b, start);
  }
  return null;
}

class _Eintrag {
  const _Eintrag(this.typ, this.anzahl, this.ort);
  final int typ;
  final int anzahl;

  /// Wo der Wert steht, absolut in den Bytes.
  final int ort;
}

/// Ein TIFF-Block: Bytes, Bezugspunkt für Versätze, Byte-Reihenfolge.
class _Tiff {
  _Tiff(this.b, this.basis, this.endian) : d = ByteData.sublistView(b);

  static _Tiff? kopf(Uint8List b, int basis) {
    if (basis + 8 > b.length) return null;
    final endian = b[basis] == 0x49 ? Endian.little : Endian.big;
    return _Tiff(b, basis, endian);
  }

  final Uint8List b;
  final ByteData d;
  final int basis;
  final Endian endian;

  int u16(int o) => d.getUint16(o, endian);
  int s16(int o) => d.getInt16(o, endian);
  int u32(int o) => d.getUint32(o, endian);
  int s32(int o) => d.getInt32(o, endian);

  int get ersteIfd => basis + u32(basis + 4);

  static const _groesse = {
    1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, //
    12: 8, 13: 4,
  };

  /// Die Einträge einer IFD an der absoluten Stelle [ort]. [versatzBasis]
  /// ist der Bezugspunkt für Werte, die nicht in den Eintrag passen – bei
  /// manchen MakerNotes der Anfang der MakerNote statt des TIFF-Kopfs.
  Map<int, _Eintrag> ifd(int ort, {int? versatzBasis}) {
    final bezug = versatzBasis ?? basis;
    final anzahl = u16(ort);
    if (anzahl > 1000) throw const FormatException('ifd');
    final ergebnis = <int, _Eintrag>{};
    for (var i = 0; i < anzahl; i++) {
      final e = ort + 2 + i * 12;
      final typ = u16(e + 2);
      final n = u32(e + 4);
      final groesse = (_groesse[typ] ?? 1) * n;
      final wert = groesse <= 4 ? e + 8 : bezug + u32(e + 8);
      ergebnis[u16(e)] = _Eintrag(typ, n, wert);
    }
    return ergebnis;
  }

  String text(_Eintrag e) {
    final ende = math.min(e.ort + e.anzahl, b.length);
    final roh = b.sublist(e.ort, ende);
    final null_ = roh.indexOf(0);
    return String.fromCharCodes(null_ < 0 ? roh : roh.sublist(0, null_)).trim();
  }

  /// Ganzzahlen (BYTE, SHORT, LONG und die vorzeichenbehafteten).
  List<int> zahlen(_Eintrag e) => [
    for (var i = 0; i < e.anzahl; i++)
      switch (e.typ) {
        1 || 7 => b[e.ort + i],
        3 => u16(e.ort + i * 2),
        8 => s16(e.ort + i * 2),
        4 || 13 => u32(e.ort + i * 4),
        9 => s32(e.ort + i * 4),
        _ => throw const FormatException('typ'),
      },
  ];

  /// RATIONAL und SRATIONAL als Kommazahl.
  List<double> brueche(_Eintrag e) => [
    for (var i = 0; i < e.anzahl; i++)
      () {
        final o = e.ort + i * 8;
        final z = e.typ == 10 ? s32(o) : u32(o);
        final n = e.typ == 10 ? s32(o + 4) : u32(o + 4);
        return n == 0 ? double.nan : z / n;
      }(),
  ];
}

// ---------------------------------------------------------------------------
// Auswertung
// ---------------------------------------------------------------------------

Fokusangabe? _auswerten(_Tiff t) {
  final ifd0 = t.ifd(t.ersteIfd);
  final hersteller = ifd0[0x010F] == null ? '' : t.text(ifd0[0x010F]!);
  final modell = ifd0[0x0110] == null ? '' : t.text(ifd0[0x0110]!);
  final lage = ifd0[0x0112] == null ? 1 : t.zahlen(ifd0[0x0112]!).first;
  final exifZeiger = ifd0[0x8769];
  if (exifZeiger == null) return null;
  final exif = t.ifd(t.basis + t.zahlen(exifZeiger).first);
  final breite = exif[0xA002] == null ? null : t.zahlen(exif[0xA002]!).first;
  final hoehe = exif[0xA003] == null ? null : t.zahlen(exif[0xA003]!).first;

  final mn = exif[0x927C];
  final marke = hersteller.toLowerCase();
  List<_Rechteck>? roh;
  String? quelle;
  if (mn != null) {
    try {
      if (marke.startsWith('fujifilm')) {
        roh = _fujifilm(t, mn.ort, breite, hoehe);
        quelle = 'Fujifilm';
      } else if (marke.startsWith('olympus') ||
          marke.startsWith('om digital')) {
        roh = _olympus(t, mn.ort);
        quelle = 'OM System';
      } else if (marke.startsWith('canon')) {
        roh = _canon(t, mn.ort, powershot: modell.contains('PowerShot'));
        quelle = 'Canon';
      } else if (marke.startsWith('sony')) {
        roh = _sony(t, mn.ort);
        quelle = 'Sony';
      } else if (marke.startsWith('panasonic')) {
        roh = _panasonic(t, mn.ort);
        quelle = 'Panasonic';
      }
    } on RangeError {
      roh = null;
    } on FormatException {
      roh = null;
    }
  }
  if (roh == null || roh.isEmpty) {
    roh = _subjekt(t, exif, breite, hoehe);
    quelle = 'EXIF';
  }
  if (roh == null || roh.isEmpty) return null;
  final seiten = breite != null && hoehe != null && breite > 0 && hoehe > 0
      ? hoehe / breite
      : 2 / 3;
  return Fokusangabe([
    for (final r in roh) _gedreht(r.mitMindestgroesse(seiten), lage),
  ], quelle!);
}

/// Ein Rechteck in Anteilen des Sensorbildes; Breite und Höhe 0 heisst
/// „nur ein Punkt“.
class _Rechteck {
  const _Rechteck(this.l, this.o, this.b, this.h);
  final double l, o, b, h;

  static _Rechteck? umMitte(double x, double y, double b, double h) {
    if (!(x >= 0 && x <= 1 && y >= 0 && y <= 1)) return null;
    return _Rechteck(x - b / 2, y - h / 2, b, h);
  }

  /// Ein Punkt bekommt einen kleinen Kasten, sonst sähe man ihn nicht:
  /// 6 % der kurzen Seite. [seiten] ist Höhe durch Breite.
  _Rechteck mitMindestgroesse(double seiten) {
    final kante = 0.06;
    final mb = seiten < 1 ? kante * seiten : kante;
    final mh = seiten < 1 ? kante : kante / seiten;
    final nb = math.max(b, mb), nh = math.max(h, mh);
    final cx = l + b / 2, cy = o + h / 2;
    return _Rechteck(cx - nb / 2, cy - nh / 2, nb, nh);
  }
}

/// Vom Sensorbild in die gezeigte Lage (EXIF-Orientierung 1–8).
Fokusbereich _gedreht(_Rechteck r, int lage) {
  final (l, o, b, h) = (r.l, r.o, r.b, r.h);
  final (nl, no, nb, nh) = switch (lage) {
    2 => (1 - l - b, o, b, h),
    3 => (1 - l - b, 1 - o - h, b, h),
    4 => (l, 1 - o - h, b, h),
    5 => (o, l, h, b),
    6 => (1 - o - h, l, h, b),
    7 => (1 - o - h, 1 - l - b, h, b),
    8 => (o, 1 - l - b, h, b),
    _ => (l, o, b, h),
  };
  return Fokusbereich(nl, no, nb, nh);
}

List<_Rechteck>? _subjekt(
  _Tiff t,
  Map<int, _Eintrag> exif,
  int? breite,
  int? hoehe,
) {
  if (breite == null || hoehe == null || breite <= 0 || hoehe <= 0) {
    return null;
  }
  final ort = exif[0xA214];
  if (ort != null && ort.anzahl >= 2) {
    final z = t.zahlen(ort);
    final r = _Rechteck.umMitte(z[0] / breite, z[1] / hoehe, 0, 0);
    return r == null ? null : [r];
  }
  final bereich = exif[0x9214];
  if (bereich == null || bereich.anzahl < 2) return null;
  final z = t.zahlen(bereich);
  final x = z[0] / breite, y = z[1] / hoehe;
  final r = switch (z.length) {
    // Kreis: Mittelpunkt und Durchmesser.
    3 => _Rechteck.umMitte(x, y, z[2] / breite, z[2] / hoehe),
    // Rechteck: Mittelpunkt, Breite, Höhe.
    4 => _Rechteck.umMitte(x, y, z[2] / breite, z[3] / hoehe),
    _ => _Rechteck.umMitte(x, y, 0, 0),
  };
  return r == null ? null : [r];
}

List<_Rechteck>? _fujifilm(_Tiff t, int mn, int? breite, int? hoehe) {
  if (String.fromCharCodes(t.b.sublist(mn, mn + 8)) != 'FUJIFILM') return null;
  // Immer Intel-Reihenfolge, Versätze ab Anfang der MakerNote.
  final f = _Tiff(t.b, mn, Endian.little);
  final ifd = f.ifd(mn + f.u32(mn + 8), versatzBasis: mn);
  final pixel = ifd[0x1023];
  if (pixel == null || breite == null || hoehe == null) return null;
  final z = f.zahlen(pixel);
  if (z.length < 2 || (z[0] == 0 && z[1] == 0)) return null;
  final r = _Rechteck.umMitte(z[0] / breite, z[1] / hoehe, 0, 0);
  return r == null ? null : [r];
}

List<_Rechteck>? _olympus(_Tiff t, int mn) {
  final kopf = String.fromCharCodes(t.b.sublist(mn, mn + 9));
  final int ifdOrt;
  if (kopf.startsWith('OLYMPUS')) {
    ifdOrt = mn + 12;
  } else if (kopf.startsWith('OM SYSTEM')) {
    ifdOrt = mn + 16;
  } else {
    // Die alte Form („OLYMP“) hat kein CameraSettings mit AF-Punkt.
    return null;
  }
  final ordnung = t.b[ifdOrt - 4] == 0x49 ? Endian.little : Endian.big;
  final o = _Tiff(t.b, mn, ordnung);
  final ifd = o.ifd(ifdOrt, versatzBasis: mn);
  final einstellungen = ifd[0x2020];
  if (einstellungen == null) return null;
  // Ein Zeiger auf eine Unter-IFD, Versatz ab Anfang der MakerNote.
  final unter = o.ifd(mn + o.u32(einstellungen.ort), versatzBasis: mn);
  final punkt = unter[0x0305];
  if (punkt == null || punkt.anzahl < 4) return null;
  final w = o.brueche(punkt);
  final (x1, y1, x2, y2) = (w[0], w[1], w[2], w[3]);
  if ([x1, y1, x2, y2].any((v) => v.isNaN || v < 0 || v > 1)) return null;
  if (x1 == 0 && y1 == 0 && x2 == 0 && y2 == 0) return null;
  final r = _Rechteck.umMitte(
    (x1 + x2) / 2,
    (y1 + y2) / 2,
    (x2 - x1).abs(),
    (y2 - y1).abs(),
  );
  return r == null ? null : [r];
}

List<_Rechteck>? _canon(_Tiff t, int mn, {required bool powershot}) {
  final ifd = t.ifd(mn);
  final info = ifd[0x0026] ?? ifd[0x003c];
  if (info == null || info.typ != 3) return null;
  final w = t.zahlen(info);
  if (w.length < 8) return null;
  final n = w[2];
  final bildB = w[6], bildH = w[7];
  if (n <= 0 || bildB <= 0 || bildH <= 0) return null;
  final masken = (n + 15) ~/ 16;
  if (w.length < 8 + 4 * n + masken) return null;
  int vz(int v) => v >= 0x8000 ? v - 0x10000 : v;
  final breiten = w.sublist(8, 8 + n);
  final hoehen = w.sublist(8 + n, 8 + 2 * n);
  final xs = [for (final v in w.sublist(8 + 2 * n, 8 + 3 * n)) vz(v)];
  final ys = [for (final v in w.sublist(8 + 3 * n, 8 + 4 * n)) vz(v)];
  final scharf = w.sublist(8 + 4 * n, 8 + 4 * n + masken);
  final ergebnis = <_Rechteck>[];
  for (var i = 0; i < n; i++) {
    if (scharf[i ~/ 16] & (1 << (i % 16)) == 0) continue;
    // Von der Bildmitte aus; bei den EOS zeigt y nach oben.
    final x = 0.5 + xs[i] / bildB;
    final y = powershot ? 0.5 + ys[i] / bildH : 0.5 - ys[i] / bildH;
    final r = _Rechteck.umMitte(x, y, breiten[i] / bildB, hoehen[i] / bildH);
    if (r != null) ergebnis.add(r);
  }
  return ergebnis;
}

List<_Rechteck>? _sony(_Tiff t, int mn) {
  final mitKopf = String.fromCharCodes(t.b.sublist(mn, mn + 4)) == 'SONY';
  final ifd = t.ifd(mitKopf ? mn + 12 : mn);
  for (final tag in const [0x2027, 0x204a]) {
    final e = ifd[tag];
    if (e == null || e.anzahl < 4) continue;
    final z = t.zahlen(e);
    final (b, h, x, y) = (z[0], z[1], z[2], z[3]);
    if (b <= 0 || h <= 0 || (x == 0 && y == 0)) continue;
    final r = _Rechteck.umMitte(x / b, y / h, 0, 0);
    if (r != null) return [r];
  }
  return null;
}

List<_Rechteck>? _panasonic(_Tiff t, int mn) {
  if (!String.fromCharCodes(t.b.sublist(mn, mn + 9)).startsWith('Panasonic')) {
    return null;
  }
  final ifd = t.ifd(mn + 12);
  final punkt = ifd[0x004d];
  if (punkt == null || punkt.anzahl < 2) return null;
  final p = t.brueche(punkt);
  final groesse = ifd[0x00de];
  final g = groesse == null || groesse.anzahl < 2
      ? const [0.0, 0.0]
      : t.brueche(groesse);
  final b = g[0].isNaN || g[0] > 1 ? 0.0 : g[0];
  final h = g[1].isNaN || g[1] > 1 ? 0.0 : g[1];
  final r = _Rechteck.umMitte(p[0], p[1], b, h);
  return r == null ? null : [r];
}
