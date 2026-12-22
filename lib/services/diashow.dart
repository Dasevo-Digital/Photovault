/// Die Diashow als Video am Rechner – Takt und Bilder liegen im Paket
/// `gelaende`, das auch das Telefon benutzt (#281); hier nur der Weg in die
/// Datei, derselbe wie beim Überflug ([schreibeFlugvideo]).
library;

import 'dart:io';

import 'package:gelaende/diashow.dart';

import 'flugvideo.dart';

export 'package:gelaende/diashow.dart';

/// Schreibt [dateien] als Diashow nach [ziel] (siehe [Diashowbilder]).
Future<Videoergebnis> schreibeDiashow({
  required File ziel,
  required List<File> dateien,
  required String titel,
  String? untertitel,
  String? schrift,
  void Function(double anteil)? fortschritt,
  bool Function()? abbruch,
  int breite = diashowBreite,
  int hoehe = diashowHoehe,
  int bilderJeSekunde = videoBilderJeSekunde,
  String? ffmpeg,
  bool? nativ,
}) => schreibeDiashowbilder(
  ziel: ziel,
  bilder: Diashowbilder(
    dateien: dateien,
    titel: titel,
    untertitel: untertitel,
    schrift: schrift,
    breite: breite,
    hoehe: hoehe,
  ),
  fortschritt: fortschritt,
  abbruch: abbruch,
  bilderJeSekunde: bilderJeSekunde,
  ffmpeg: ffmpeg,
  nativ: nativ,
);

/// Schreibt [bilder] nach [ziel] – eine gewöhnliche Diashow oder den
/// Jahresfilm mit Kapiteln ([Diashowbilder.jahresfilm], #685). Breite und
/// Höhe kommen aus [bilder]; danach ist [bilder] freigegeben.
Future<Videoergebnis> schreibeDiashowbilder({
  required File ziel,
  required Diashowbilder bilder,
  void Function(double anteil)? fortschritt,
  bool Function()? abbruch,
  int bilderJeSekunde = videoBilderJeSekunde,
  String? ffmpeg,
  bool? nativ,
}) async {
  try {
    return await schreibeFlugvideo(
      ziel: ziel,
      breite: bilder.breite,
      hoehe: bilder.hoehe,
      dauer: bilder.dauer,
      bilderJeSekunde: bilderJeSekunde,
      fortschritt: fortschritt,
      abbruch: abbruch,
      ffmpeg: ffmpeg,
      nativ: nativ,
      vorBild: bilder.vorBild,
      maleBild: bilder.maleBild,
    );
  } finally {
    bilder.freigeben();
  }
}
