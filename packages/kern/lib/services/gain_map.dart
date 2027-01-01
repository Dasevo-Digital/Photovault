/// Ob ein Foto eine Gain Map trägt (#669) – ohne es zu dekodieren.
///
/// **Was eine Gain Map ist.** Neuere Telefone speichern ein HDR-Foto als
/// gewöhnliches SDR-Bild und legen eine zweite, kleine Graustufenebene
/// daneben: Um wie viel jede Stelle auf einem HDR-Bildschirm heller werden
/// darf. Wer die Ebene nicht kennt, zeigt das SDR-Bild wie bisher; wer sie
/// kennt, rechnet das helle Bild daraus. Drei Fassungen gibt es:
///
/// - **Apple „Adaptive HDR“ (iOS 14 bis 17):** in HEIC eine Hilfsebene mit
///   der Art `urn:com:apple:photo:2020:aux:hdrgainmap`; in einem JPEG (etwa
///   aus den in Fotos bearbeiteten Bildern, #704) ein zweites Bild hinter
///   dem ersten (MPF), dessen XMP dieselbe Art nennt.
/// - **Google „Ultra HDR“ (Android 14):** ein JPEG mit zweitem Bild (MPF)
///   und XMP im Namensraum `http://ns.adobe.com/hdr-gain-map/1.0/`.
/// - **ISO 21496-1 (iOS 18, Android 15, Chrome):** im JPEG ein APP2-Block
///   `urn:iso:std:iso:ts:21496:-1` im ersten und im zweiten Bild, in HEIC
///   und AVIF ein Eintrag der Art `tmap` (dazu die Marke `tmap` im `ftyp`).
///
/// **Nur der Kopf.** Gelesen werden die Blöcke vor den Bilddaten und – im
/// JPEG – die ersten Kilobyte jedes zweiten Bildes, das MPF nennt. Bei einer
/// 48-MP-Aufnahme sind das wenige Kilobyte, nicht die ganze Datei.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../berechne.dart';
import '../db/database.dart';
import 'asset_format.dart' show bildendung;
import 'isobmff.dart';
import 'storage_paths.dart';

/// Woran die Fassungen zu erkennen sind, als ASCII-Folgen.
const _appleArt = 'urn:com:apple:photo:2020:aux:hdrgainmap';
const _appleNamensraum = 'http://ns.apple.com/HDRGainMap/1.0/';
const _ultraHdrNamensraum = 'http://ns.adobe.com/hdr-gain-map/1.0/';
const _isoKennung = 'urn:iso:std:iso:ts:21496:-1';

/// So viel wird von einem zweiten Bild im JPEG gelesen: genug für seinen
/// Kopf samt XMP.
const _zweitbildKopf = 64 * 1024;

/// So gross darf der `meta`-Kasten eines HEIC höchstens sein. Ein iPhone
/// mit 48 MP schreibt rund 10 KB (Kacheln, Hilfsebenen, Verweise).
const _metaGrenze = 4 * 1024 * 1024;

/// Ob [datei] eine Gain Map trägt. `false` auch, wenn sie fehlt oder sich
/// nicht lesen lässt.
Future<bool> hatGainMap(File datei) async {
  RandomAccessFile? griff;
  try {
    griff = await datei.open();
    final laenge = await griff.length();
    if (laenge < 12) return false;
    final anfang = Uint8List.fromList(await griff.read(12));
    if (anfang[0] == 0xFF && anfang[1] == 0xD8) {
      return await _jpegMitGainMap(_DateiLeser(griff, laenge));
    }
    if (String.fromCharCodes(anfang.sublist(4, 8)) == 'ftyp') {
      await griff.close();
      griff = null;
      return await _heifMitGainMap(datei);
    }
    return false;
  } on FileSystemException {
    return false;
  } finally {
    await griff?.close();
  }
}

/// [hatGainMap] für ein JPEG, das schon im Speicher liegt – etwa die
/// Bearbeitung vom Telefon (#704), ehe sie die Datei einer Aufnahme wird.
Future<bool> jpegHatGainMap(Uint8List bytes) async =>
    bytes.length > 4 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    await _jpegMitGainMap(_SpeicherLeser(bytes));

/// Lesen an beliebiger Stelle – aus einer Datei oder dem Speicher.
abstract class _Leser {
  int get laenge;
  Future<Uint8List> lies(int von, int anzahl);
}

class _DateiLeser implements _Leser {
  _DateiLeser(this._griff, this.laenge);
  final RandomAccessFile _griff;
  @override
  final int laenge;

  @override
  Future<Uint8List> lies(int von, int anzahl) async {
    await _griff.setPosition(von);
    return Uint8List.fromList(await _griff.read(anzahl));
  }
}

class _SpeicherLeser implements _Leser {
  _SpeicherLeser(this._b);
  final Uint8List _b;
  @override
  int get laenge => _b.length;

  @override
  Future<Uint8List> lies(int von, int anzahl) async {
    if (von >= _b.length) return Uint8List(0);
    final bis = von + anzahl > _b.length ? _b.length : von + anzahl;
    return Uint8List.sublistView(_b, von, bis);
  }
}

/// Ein APP-Block im Kopf eines JPEG: Art (0xE1 …) und Inhalt ohne Länge.
typedef _Block = ({int art, int inhaltVon, Uint8List inhalt});

/// Die APP1- und APP2-Blöcke vor den Bilddaten, ab [von].
///
/// Liest Block für Block und überspringt alles andere, bis `SOS` oder ein
/// unstimmiger Kopf kommt. Höchstens 64 Blöcke – mehr hat kein Kopf, den
/// eine Kamera oder ein Telefon schreibt.
Future<List<_Block>> _kopfbloecke(_Leser l, int von) async {
  final bloecke = <_Block>[];
  var p = von + 2; // hinter SOI
  for (var n = 0; n < 64 && p + 4 <= l.laenge; n++) {
    final kopf = await l.lies(p, 4);
    if (kopf.length < 4 || kopf[0] != 0xFF) break;
    final marke = kopf[1];
    // Füllbytes vor einer Marke.
    if (marke == 0xFF) {
      p++;
      continue;
    }
    if (marke == 0xDA || marke == 0xD9) break;
    final groesse = kopf[2] << 8 | kopf[3];
    if (groesse < 2) break;
    if (marke == 0xE1 || marke == 0xE2) {
      final inhalt = await l.lies(p + 4, groesse - 2);
      if (inhalt.length < groesse - 2) break;
      bloecke.add((art: marke, inhaltVon: p + 4, inhalt: inhalt));
    }
    p += 2 + groesse;
  }
  return bloecke;
}

bool _beginntMit(Uint8List b, String text) {
  if (b.length < text.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (b[i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

/// Ob [b] die ASCII-Folge [text] enthält.
bool _enthaelt(Uint8List b, String text) {
  final t = ascii.encode(text);
  final erstes = t[0];
  outer:
  for (var i = 0; i + t.length <= b.length; i++) {
    if (b[i] != erstes) continue;
    for (var j = 1; j < t.length; j++) {
      if (b[i + j] != t[j]) continue outer;
    }
    return true;
  }
  return false;
}

/// Ob ein Block für sich schon eine Gain Map anzeigt.
bool _zeigtGainMap(_Block b) {
  if (b.art == 0xE2) return _beginntMit(b.inhalt, _isoKennung);
  // XMP (auch erweitertes): einer der Namensräume oder Apples Art.
  return _beginntMit(b.inhalt, 'http://ns.adobe.com/') &&
      (_enthaelt(b.inhalt, _ultraHdrNamensraum) ||
          _enthaelt(b.inhalt, _appleNamensraum) ||
          _enthaelt(b.inhalt, _appleArt));
}

Future<bool> _jpegMitGainMap(_Leser l) async {
  final bloecke = await _kopfbloecke(l, 0);
  if (bloecke.any(_zeigtGainMap)) return true;
  // Apple nennt die Gain Map nur im zweiten Bild; MPF sagt, wo es liegt.
  for (final b in bloecke) {
    if (b.art != 0xE2 || !_beginntMit(b.inhalt, 'MPF\u0000')) continue;
    for (final stelle in _mpfZweitbilder(b)) {
      if (stelle + 4 > l.laenge) continue;
      final zweit = await l.lies(stelle, 4);
      if (zweit.length < 2 || zweit[0] != 0xFF || zweit[1] != 0xD8) continue;
      final kopf = await _kopfbloecke(_Fenster(l, stelle, _zweitbildKopf), 0);
      if (kopf.any(_zeigtGainMap)) return true;
    }
  }
  return false;
}

/// Ein Ausschnitt eines [_Leser]s ab [_ab], höchstens [_laenge] lang.
class _Fenster implements _Leser {
  _Fenster(this._l, this._ab, int hoechstens)
    : laenge = _l.laenge - _ab < hoechstens ? _l.laenge - _ab : hoechstens;
  final _Leser _l;
  final int _ab;
  @override
  final int laenge;

  @override
  Future<Uint8List> lies(int von, int anzahl) {
    if (von >= laenge) return Future.value(Uint8List(0));
    return _l.lies(_ab + von, von + anzahl > laenge ? laenge - von : anzahl);
  }
}

/// Wo die weiteren Bilder eines MPF-Blocks anfangen, als Stellen in der
/// Datei.
///
/// Der Block ist ein kleines TIFF: Bytefolge, Versatz zum ersten
/// Verzeichnis, darin der Eintrag `0xB002` mit 16 Byte je Bild (Art,
/// Grösse, Versatz, zwei Verweise). Die Versätze zählen ab dem TIFF-Kopf,
/// also vier Byte hinter dem Anfang des Blockinhalts ("MPF\0").
List<int> _mpfZweitbilder(_Block b) {
  final i = b.inhalt;
  const tiff = 4;
  if (i.length < tiff + 8) return const [];
  final d = ByteData.sublistView(i);
  final Endian e;
  if (i[tiff] == 0x49 && i[tiff + 1] == 0x49) {
    e = Endian.little;
  } else if (i[tiff] == 0x4D && i[tiff + 1] == 0x4D) {
    e = Endian.big;
  } else {
    return const [];
  }
  final ifd = tiff + d.getUint32(tiff + 4, e);
  if (ifd + 2 > i.length) return const [];
  final anzahl = d.getUint16(ifd, e);
  for (var k = 0; k < anzahl; k++) {
    final eintrag = ifd + 2 + k * 12;
    if (eintrag + 12 > i.length) break;
    if (d.getUint16(eintrag, e) != 0xB002) continue;
    final laenge = d.getUint32(eintrag + 4, e);
    final ort = tiff + d.getUint32(eintrag + 8, e);
    final stellen = <int>[];
    for (var j = 0; j + 16 <= laenge && ort + j + 16 <= i.length; j += 16) {
      final versatz = d.getUint32(ort + j + 8, e);
      // 0 ist das erste Bild selbst.
      if (versatz != 0) stellen.add(b.inhaltVon + tiff + versatz);
    }
    return stellen;
  }
  return const [];
}

Future<bool> _heifMitGainMap(File datei) async {
  final ftyp = await kastenAusDatei(datei, 'ftyp', grenze: 4096);
  if (ftyp != null) {
    // Marken stehen ab Byte 8 (Hauptmarke) und ab 16 (verträgliche).
    for (var p = 8; p + 4 <= ftyp.length; p += 4) {
      if (p == 12) continue; // Nebenfassung
      if (String.fromCharCodes(ftyp.sublist(p, p + 4)) == 'tmap') return true;
    }
  }
  final meta = await kastenAusDatei(datei, 'meta', grenze: _metaGrenze);
  if (meta == null) return false;
  if (_enthaelt(meta, _appleArt)) return true;
  return _hatTmapEintrag(meta);
}

/// Ob `meta/iinf` einen Eintrag der Art `tmap` führt (ISO 21496-1).
bool _hatTmapEintrag(Uint8List meta) {
  final kaesten0 = kaesten(meta, 0, meta.length).toList();
  if (kaesten0.isEmpty) return false;
  final m = kaesten0.first;
  if (m.art != 'meta') return false;
  final d = ByteData.sublistView(meta);
  for (final k in kaesten(meta, kinderVon(meta, m), m.inhaltBis)) {
    if (k.art != 'iinf') continue;
    if (k.inhaltVon + 4 > k.inhaltBis) return false;
    final fassung = meta[k.inhaltVon];
    final ab = k.inhaltVon + 4 + (fassung == 0 ? 2 : 4);
    for (final e in kaesten(meta, ab, k.inhaltBis)) {
      if (e.art != 'infe' || e.inhaltVon + 4 > e.inhaltBis) continue;
      final v = meta[e.inhaltVon];
      if (v < 2) continue;
      // Fassung/Flaggen, Kennung (2 oder 4 Byte), Schutz (2), Art (4).
      final art = e.inhaltVon + 4 + (v == 2 ? 2 : 4) + 2;
      if (art + 4 > e.inhaltBis) continue;
      if (d.getUint32(art) == 0x746D6170) return true; // 'tmap'
    }
    return false;
  }
  return false;
}

/// Der einmalige Nachlauf, der für die Fotos von vor Schema 112 nachsieht,
/// ob sie eine Gain Map tragen.
const nachlaufGainMaps = 'nachlauf-gainmaps-1';

/// Endungen, deren Dateien eine Gain Map tragen können. Alles andere
/// bekommt ohne Blick in die Datei `false`.
const gainMapEndungen = {'.jpg', '.jpeg', '.heic', '.heif', '.hif', '.avif'};

/// Sieht bei allen Fotos nach, für die [AppDatabase] noch nicht weiss, ob
/// sie eine Gain Map tragen, und trägt es ein. Gibt zurück, wie viele eine
/// tragen.
///
/// Nur dort aufzurufen, wo die Originale liegen: am Server und an einem
/// Rechner ohne Server (wie [leseUrheberangabenNach]); die verbundenen
/// Geräte bekommen den Wert über den Abgleich. Gesperrte bleiben offen:
/// Ihr Original liegt verschlüsselt.
Future<int> leseGainMapsNach(
  AppDatabase db,
  StoragePaths paths, {
  bool Function()? abbrechen,
}) async {
  const stueck = 200;
  final kandidaten = await db.fotosOhneGainMapAngabe();
  var gefunden = 0;
  for (var i = 0; i < kandidaten.length; i += stueck) {
    if (abbrechen?.call() ?? false) break;
    final ids = <String>[];
    final pfade = <String?>[];
    for (final (id, relativ, format) in kandidaten.skip(i).take(stueck)) {
      ids.add(id);
      if (!kannGainMapTragen(relativ, format)) {
        pfade.add(null);
        continue;
      }
      try {
        final datei = await paths.bereit(relativ);
        // Fehlt die Datei (eine Referenz auf einem abgezogenen Laufwerk),
        // bleibt die Frage offen.
        pfade.add(await datei.exists() ? datei.path : '');
      } on Object {
        pfade.add('');
      }
    }
    final gelesen = await berechne(_leseAusDateien, pfade);
    final ja = <String>[], nein = <String>[];
    for (var j = 0; j < ids.length; j++) {
      switch (gelesen[j]) {
        case true:
          ja.add(ids[j]);
        case false:
          nein.add(ids[j]);
        case null:
          break;
      }
    }
    await db.setzeGainMap(ja, true);
    await db.setzeGainMap(nein, false);
    gefunden += ja.length;
  }
  return gefunden;
}

/// Ob ein Foto unter [relativ] nach seinem Format eine Gain Map tragen kann
/// (siehe [gainMapEndungen] und `bildendung`).
bool kannGainMapTragen(String relativ, String? dateiformat) =>
    gainMapEndungen.contains(bildendung(relativ, dateiformat));

/// `null` im Pfad: ohne Blick in die Datei `false`; leerer Pfad: offen
/// lassen (`null`).
Future<List<bool?>> _leseAusDateien(List<String?> pfade) async => [
  for (final pfad in pfade)
    pfad == null
        ? false
        : pfad.isEmpty
        ? null
        : await hatGainMap(File(pfad)),
];
