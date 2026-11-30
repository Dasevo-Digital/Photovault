import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/fokuspunkt.dart';
import 'package:photo_vault/widgets/fokusrahmen.dart';

/// Der Fokuspunkt aus den Herstellerdaten (#511). Die Dateien entstehen
/// hier Byte für Byte – echte Kameradateien gehören nicht ins Repository,
/// und so lässt sich jede Marke, Drehung und Byte-Reihenfolge prüfen.
void main() {
  test('Fujifilm: FocusPixel in Bildpunkten', () {
    final mn = _fujiMakerNote(3000, 1000);
    final f = fokuspunktAusBytes(
      _jpeg(hersteller: 'FUJIFILM', makerNote: (_) => mn),
    );
    expect(f!.quelle, 'Fujifilm');
    _mitte(f.bereiche.single, 0.5, 0.25);
    // Ein Punkt bekommt 6 % der kurzen Seite.
    expect(f.bereiche.single.hoehe, closeTo(0.06, 1e-9));
    expect(f.bereiche.single.breite, closeTo(0.04, 1e-9));
  });

  test('hochkant (Orientation 6): gedreht in die gezeigte Lage', () {
    final mn = _fujiMakerNote(3000, 1000);
    final f = fokuspunktAusBytes(
      _jpeg(hersteller: 'FUJIFILM', lage: 6, makerNote: (_) => mn),
    );
    // (x, y) im Sensorbild wird (1 − y, x) im gezeigten Bild.
    _mitte(f!.bereiche.single, 0.75, 0.5);
    expect(f.bereiche.single.breite, closeTo(0.06, 1e-9));
  });

  test('OM System: AFPointSelected in Anteilen, Unter-IFD CameraSettings', () {
    final f = fokuspunktAusBytes(
      _jpeg(
        hersteller: 'OM Digital Solutions',
        makerNote: (_) => _omMakerNote(),
      ),
    );
    expect(f!.quelle, 'OM System');
    _mitte(f.bereiche.single, 0.3, 0.4);
  });

  test('Canon: AFInfo2, nur die scharfen Felder, y zeigt nach oben', () {
    final f = fokuspunktAusBytes(
      _jpeg(
        hersteller: 'Canon',
        modell: 'Canon EOS R6',
        makerNote: (ort) => _canonMakerNote(ort),
      ),
    );
    expect(f!.quelle, 'Canon');
    final b = f.bereiche.single;
    _mitte(b, 0.6, 0.4);
    expect(b.breite, closeTo(300 / 6000, 1e-9));
  });

  test('Sony: FocusLocation mit eigener Bildgrösse, Motorola-Reihenfolge', () {
    final f = fokuspunktAusBytes(
      _jpeg(
        hersteller: 'SONY',
        endian: Endian.big,
        makerNote: (ort) => _sonyMakerNote(ort, Endian.big),
      ),
    );
    expect(f!.quelle, 'Sony');
    _mitte(f.bereiche.single, 0.25, 0.75);
  });

  test('Panasonic: Punkt und Feldgrösse in Anteilen', () {
    final f = fokuspunktAusBytes(
      _jpeg(
        hersteller: 'Panasonic',
        makerNote: (ort) => _panasonicMakerNote(ort),
      ),
    );
    expect(f!.quelle, 'Panasonic');
    final b = f.bereiche.single;
    _mitte(b, 0.7, 0.2);
    expect(b.breite, closeTo(0.1, 1e-9));
  });

  test('ohne MakerNote: EXIF SubjectArea als Rechteck (iPhone)', () {
    final f = fokuspunktAusBytes(
      _jpeg(hersteller: 'Apple', subjektBereich: [4500, 1000, 1200, 800]),
    );
    expect(f!.quelle, 'EXIF');
    final b = f.bereiche.single;
    _mitte(b, 0.75, 0.25);
    expect(b.breite, closeTo(0.2, 1e-9));
    expect(b.hoehe, closeTo(0.2, 1e-9));
  });

  test('aus einer Datei, und eine fehlende Datei ist keine Ausnahme', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_fokus');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final datei = File('${ordner.path}/DSCF0001.JPG')
      ..writeAsBytesSync(
        _jpeg(
          hersteller: 'FUJIFILM',
          makerNote: (_) => _fujiMakerNote(1500, 2000),
        ),
      );
    final f = await liesFokuspunkt(datei);
    _mitte(f!.bereiche.single, 0.25, 0.5);
    expect(await liesFokuspunkt(File('${ordner.path}/fehlt.jpg')), isNull);
  });

  testWidgets('der Rahmen liegt auf dem Foto, nicht auf dem Fenster', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 600,
            height: 400,
            child: Stack(
              children: [
                Fokusrahmen(
                  bereich: Fokusbereich(0.5, 0.25, 0.1, 0.2),
                  flaeche: Size(600, 400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final r = tester.getRect(find.byType(Fokusrahmen));
    final stapel = tester.getRect(find.byType(Stack));
    expect(r.left - stapel.left, 300);
    expect(r.top - stapel.top, 100);
    expect(r.width, 60);
    expect(r.height, 80);
  });

  test('nichts Brauchbares: null statt einer Ausnahme', () {
    expect(fokuspunktAusBytes(_jpeg(hersteller: 'Apple')), isNull);
    expect(
      fokuspunktAusBytes(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1, 0, 2])),
      isNull,
    );
    expect(fokuspunktAusBytes(Uint8List(64)), isNull);
    final kaputt = _jpeg(
      hersteller: 'FUJIFILM',
      makerNote: (_) => _fujiMakerNote(1, 1),
    );
    expect(fokuspunktAusBytes(Uint8List.sublistView(kaputt, 0, 60)), isNull);
  });
}

void _mitte(Fokusbereich b, double x, double y) {
  expect(b.links + b.breite / 2, closeTo(x, 1e-9), reason: 'x');
  expect(b.oben + b.hoehe / 2, closeTo(y, 1e-9), reason: 'y');
}

// ---------------------------------------------------------------------------
// Ein kleiner TIFF-Schreiber für die Prüfdateien
// ---------------------------------------------------------------------------

class _E {
  _E(this.tag, this.typ, this.anzahl, this.wert);
  final int tag, typ, anzahl;
  final Uint8List wert;
}

Uint8List _u16(List<int> v, Endian e) {
  final d = ByteData(v.length * 2);
  for (var i = 0; i < v.length; i++) {
    d.setUint16(i * 2, v[i] & 0xFFFF, e);
  }
  return d.buffer.asUint8List();
}

Uint8List _u32(List<int> v, Endian e) {
  final d = ByteData(v.length * 4);
  for (var i = 0; i < v.length; i++) {
    d.setUint32(i * 4, v[i], e);
  }
  return d.buffer.asUint8List();
}

Uint8List _bruch(List<(int, int)> v, Endian e, {bool vorzeichen = false}) {
  final d = ByteData(v.length * 8);
  for (var i = 0; i < v.length; i++) {
    if (vorzeichen) {
      d.setInt32(i * 8, v[i].$1, e);
      d.setInt32(i * 8 + 4, v[i].$2, e);
    } else {
      d.setUint32(i * 8, v[i].$1, e);
      d.setUint32(i * 8 + 4, v[i].$2, e);
    }
  }
  return d.buffer.asUint8List();
}

_E _text(int tag, String s) {
  final b = Uint8List.fromList([...s.codeUnits, 0]);
  return _E(tag, 2, b.length, b);
}

/// Länge einer IFD samt Datenbereich.
int _laenge(List<_E> ee) {
  var n = 2 + ee.length * 12 + 4;
  for (final e in ee) {
    if (e.wert.length > 4) n += e.wert.length + (e.wert.length & 1);
  }
  return n;
}

/// Wo der ausgelagerte Wert von [ee][i] landet, relativ zum Bezugspunkt.
int _datenOrt(List<_E> ee, int ort, int index) {
  var o = ort + 2 + ee.length * 12 + 4;
  for (var i = 0; i < index; i++) {
    final w = ee[i].wert;
    if (w.length > 4) o += w.length + (w.length & 1);
  }
  return o;
}

/// Eine IFD an [ort] (relativ zum Bezugspunkt der Versätze).
Uint8List _ifd(List<_E> ee, int ort, Endian e) {
  final kopf = BytesBuilder();
  final daten = BytesBuilder();
  kopf.add(_u16([ee.length], e));
  var datenOrt = ort + 2 + ee.length * 12 + 4;
  for (final x in ee) {
    kopf.add(_u16([x.tag, x.typ], e));
    kopf.add(_u32([x.anzahl], e));
    if (x.wert.length <= 4) {
      kopf.add([...x.wert, ...List.filled(4 - x.wert.length, 0)]);
    } else {
      kopf.add(_u32([datenOrt], e));
      daten.add(x.wert);
      if (x.wert.length.isOdd) daten.addByte(0);
      datenOrt += x.wert.length + (x.wert.length & 1);
    }
  }
  kopf.add(_u32([0], e));
  return Uint8List.fromList([...kopf.toBytes(), ...daten.toBytes()]);
}

/// Ein JPEG mit EXIF: IFD0 (Hersteller, Modell, Lage, Zeiger) und
/// Exif-IFD (Masse 6000 × 4000, optional SubjectArea und MakerNote). Die
/// MakerNote wird mit ihrer Stelle (relativ zum TIFF-Kopf) gebaut, weil
/// manche Marken Versätze ab dem TIFF-Kopf rechnen.
Uint8List _jpeg({
  required String hersteller,
  String modell = 'Modell',
  int lage = 1,
  Endian endian = Endian.little,
  Uint8List Function(int ort)? makerNote,
  List<int>? subjektBereich,
}) {
  final e = endian;
  List<_E> ifd0(int exifOrt) => [
    _text(0x010F, hersteller),
    _text(0x0110, modell),
    _E(0x0112, 3, 1, _u16([lage], e)),
    _E(0x8769, 4, 1, _u32([exifOrt], e)),
  ];
  final exifOrt = 8 + _laenge(ifd0(0));
  List<_E> exif(Uint8List? mn) => [
    _E(0xA002, 4, 1, _u32([6000], e)),
    _E(0xA003, 4, 1, _u32([4000], e)),
    if (subjektBereich != null)
      _E(0x9214, 3, subjektBereich.length, _u16(subjektBereich, e)),
    if (mn != null) _E(0x927C, 7, mn.length, mn),
  ];
  Uint8List? mn;
  if (makerNote != null) {
    // Erst mit Platzhalter die Stelle bestimmen, dann die echte bauen.
    final probe = makerNote(0);
    final liste = exif(probe);
    final ort = _datenOrt(liste, exifOrt, liste.length - 1);
    mn = makerNote(ort);
  }
  final tiff = BytesBuilder()
    ..add(e == Endian.little ? [0x49, 0x49, 42, 0] : [0x4D, 0x4D, 0, 42])
    ..add(_u32([8], e))
    ..add(_ifd(ifd0(exifOrt), 8, e))
    ..add(_ifd(exif(mn), exifOrt, e));
  final t = tiff.toBytes();
  final app1 = [...'Exif'.codeUnits, 0, 0, ...t];
  final laenge = app1.length + 2;
  return Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE1,
    laenge >> 8,
    laenge & 0xFF,
    ...app1,
    0xFF,
    0xD9,
  ]);
}

/// Fujifilm: „FUJIFILM“, Versatz 12, Intel, Versätze ab MakerNote-Anfang.
Uint8List _fujiMakerNote(int x, int y) {
  const e = Endian.little;
  final ifd = _ifd(
    [
      _E(0x1023, 3, 2, _u16([x, y], e)),
    ],
    12,
    e,
  );
  return Uint8List.fromList([
    ...'FUJIFILM'.codeUnits,
    ..._u32([12], e),
    ...ifd,
  ]);
}

/// OM System: 16 Bytes Kopf, Unter-IFD CameraSettings, AFPointSelected.
Uint8List _omMakerNote() {
  const e = Endian.little;
  const kopf = 16;
  List<_E> haupt(int unterOrt) => [
    _E(0x2020, 13, 1, _u32([unterOrt], e)),
  ];
  final unterOrt = kopf + _laenge(haupt(0));
  final unter = _ifd(
    [
      _E(
        0x0305,
        10,
        5,
        _bruch(
          [(30, 100), (40, 100), (30, 100), (40, 100), (0, 1)],
          e,
          vorzeichen: true,
        ),
      ),
    ],
    unterOrt,
    e,
  );
  return Uint8List.fromList([
    ...'OM SYSTEM'.codeUnits,
    0,
    0,
    0,
    0x49,
    0x49,
    4,
    0,
    ..._ifd(haupt(unterOrt), kopf, e),
    ...unter,
  ]);
}

/// Canon: drei AF-Felder, nur das zweite scharf.
Uint8List _canonMakerNote(int ort) {
  const e = Endian.little;
  const n = 3;
  final w = <int>[
    0, 2, n, n, 6000, 4000, 6000, 4000, //
    300, 300, 300, // Breiten
    200, 200, 200, // Höhen
    -900, 600, 0, // x ab Mitte
    0, 400, -300, // y ab Mitte, nach oben
    0x0002, // scharf: Feld 1
  ];
  return _ifd([_E(0x0026, 3, w.length, _u16(w, e))], ort, e);
}

/// Sony: „SONY DSC“-Kopf, FocusLocation = Breite, Höhe, x, y.
Uint8List _sonyMakerNote(int ort, Endian e) {
  final ifd = _ifd(
    [
      _E(0x2027, 3, 4, _u16([6000, 4000, 1500, 3000], e)),
    ],
    ort + 12,
    e,
  );
  return Uint8List.fromList([...'SONY DSC '.codeUnits, 0, 0, 0, ...ifd]);
}

/// Panasonic: „Panasonic“-Kopf, Versätze ab TIFF-Kopf.
Uint8List _panasonicMakerNote(int ort) {
  const e = Endian.little;
  final ifd = _ifd(
    [
      _E(0x004d, 5, 2, _bruch([(70, 100), (20, 100)], e)),
      _E(0x00de, 5, 2, _bruch([(10, 100), (10, 100)], e)),
    ],
    ort + 12,
    e,
  );
  return Uint8List.fromList([...'Panasonic'.codeUnits, 0, 0, 0, ...ifd]);
}
