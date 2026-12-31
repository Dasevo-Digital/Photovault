import 'dart:typed_data';

import 'package:photo_vault/services/dv_band.dart';

// Selbst gebaute DV-Bilder für die Prüfstände der Videobänder (#762).

int bcd(int n) => (n ~/ 10) << 4 | n % 10;

/// Ein DV25-Bild: Kopf, Subcode und VAUX jeder Folge mit den richtigen
/// Kennungen, der Rest mit [fuellung]. [zeit] kommt als Pakete 0x62/0x63
/// in die VAUX-Blöcke (oder mit [nurSubcode] nur in den Subcode).
Uint8List dvBild({
  bool pal = true,
  DateTime? zeit,
  int fuellung = 0x55,
  bool nurSubcode = false,
  bool nurZweiteFolge = false,
}) {
  final folgen = pal ? 12 : 10;
  final b = Uint8List(folgen * dvFolge)..fillRange(0, folgen * dvFolge, 0xFF);
  for (var f = 0; f < folgen; f++) {
    final o = f * dvFolge;
    void kennung(int block, int art, int nummer) {
      final s = o + block * dvBlock;
      b[s] = art << 5 | 0x16;
      b[s + 1] = f << 4 | 0x07;
      b[s + 2] = nummer;
    }

    b[o] = 0x1F;
    b[o + 1] = f << 4 | 0x07;
    b[o + 2] = 0;
    b[o + 3] = pal ? 0xBF : 0x3F;
    kennung(1, 1, 0);
    kennung(2, 1, 1);
    kennung(3, 2, 0);
    kennung(4, 2, 1);
    kennung(5, 2, 2);
    for (var k = 6; k < 150; k++) {
      final s = o + k * dvBlock;
      kennung(k, k % 16 == 6 ? 3 : 4, k);
      b.fillRange(s + 3, s + dvBlock, fuellung);
    }
    final mitZeit = zeit != null && (!nurZweiteFolge || f == 1);
    if (!mitZeit) continue;
    final datum = [
      0x62,
      0xFF,
      0xC0 | bcd(zeit.day),
      0xE0 | bcd(zeit.month),
      bcd(zeit.year % 100),
    ];
    final uhr = [
      0x63,
      0xFF,
      0x80 | bcd(zeit.second),
      0x80 | bcd(zeit.minute),
      0xC0 | bcd(zeit.hour),
    ];
    if (nurSubcode) {
      b.setAll(o + 1 * dvBlock + 6 + 3 * 8, datum);
      b.setAll(o + 2 * dvBlock + 6 + 4 * 8, uhr);
    } else {
      b.setAll(o + 3 * dvBlock + 3 + 7 * 5, datum);
      b.setAll(o + 3 * dvBlock + 3 + 8 * 5, uhr);
    }
  }
  return b;
}

/// Ein Band aus Aufnahmen, je (Beginn, Bilder): Die Zeit läuft im Takt
/// der Bilder mit, wie in einer Kamera.
Uint8List dvBand(List<(DateTime?, int)> aufnahmen, {bool pal = true}) {
  final rate = dvBildrate(pal);
  final teile = <Uint8List>[];
  var fuellung = 0x10;
  for (final (beginn, bilder) in aufnahmen) {
    fuellung += 0x10;
    for (var i = 0; i < bilder; i++) {
      final zeit = beginn?.add(
        Duration(milliseconds: (i / rate * 1000).floor()),
      );
      teile.add(dvBild(pal: pal, zeit: zeit, fuellung: fuellung));
    }
  }
  final b = BytesBuilder(copy: false);
  teile.forEach(b.add);
  return b.takeBytes();
}

/// Die Aufnahmezeit, wie [dvAufnahmezeit] sie liefert.
int dvSekunden(DateTime t) =>
    DateTime.utc(
      t.year,
      t.month,
      t.day,
      t.hour,
      t.minute,
      t.second,
    ).millisecondsSinceEpoch ~/
    1000;
